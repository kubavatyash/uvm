//------------------------------------------------------------------------------
// File: rtl/ahb4_slave_dut.sv
// Description: Synthesizable AMBA AHB Subordinate DUT
//              Implements pipelined AHB-Lite (IHI 0033A) / AMBA 5 AHB core
//              subset ("AHB4" convention alongside APB4/AXI4):
//                - 32-bit address bus, 32-bit data bus, 256B map (0x00 - 0xFF)
//                - Pipelined address & data phases with HREADY/HREADYOUT
//                - HTRANS: IDLE, BUSY, NONSEQ, SEQ
//                - HSIZE: BYTE (8b), HALFWORD (16b), WORD (32b) lane masking
//                - HBURST: SINGLE, INCR, WRAP4/8/16, INCR4/8/16
//                - HPROT[3:0]: [1] privileged/user access control
//                - HMASTLOCK accepted and tracked
//                - Programmable 0..3 wait states via CTRL[3:2]
//                - Write-to-read forwarding for zero-bubble RAW back-to-back
//                - True 2-cycle HRESP=ERROR response:
//                    Cycle 1: HREADYOUT=0, HRESP=1
//                    Cycle 2: HREADYOUT=1, HRESP=1
//   Address Map (0x00 - 0xFF):
//     0x00 CTRL    (RW)    Reset 0x0000_0001
//                          [0]   enable
//                          [1]   irq_en
//                          [3:2] wait_cfg (0..3 wait states on non-CTRL txns)
//     0x04 STATUS  (RO)    Reset 0xA55A_0000 ([15:8]=err_cnt, [7:0]=txn_cnt)
//                          Writes return 2-cycle HRESP=ERROR
//     0x08 DATA0   (RW)    Reset 0x0000_0000
//     0x0C DATA1   (RW)    Reset 0x0000_0000
//     0x10 SCRATCH (RW)    Reset 0x1234_5678
//     0x14 SEC_KEY (PRIV)  Reset 0x0000_0000 (requires HPROT[1]==1; else ERROR)
//     0x18 CFG_A   (RW)    Reset 0x0000_0000
//     0x1C CFG_B   (RW)    Reset 0x0000_0000
//     0x20 - 0xFF  SRAM    56 x 32-bit words (224B), Reset 0x0000_0000
//   Error Rules (2-cycle HRESP=ERROR):
//     - Unsupported HSIZE (> 3'b010, i.e., > 32-bit)
//     - Unaligned HALFWORD (HADDR[0] != 0) or WORD (HADDR[1:0] != 0)
//     - Out-of-range address (HADDR > 32'h0000_00FF)
//     - Write to RO STATUS register (0x04 - 0x07)
//     - Unprivileged access to SEC_KEY (0x14 - 0x17, HPROT[1] == 0)
//------------------------------------------------------------------------------
`timescale 1ns/1ps

module ahb4_slave_dut #(
  parameter int ADDR_WIDTH = 32,
  parameter int DATA_WIDTH = 32
) (
  input  logic                  hclk,
  input  logic                  hresetn,
  input  logic                  hsel,
  input  logic [ADDR_WIDTH-1:0] haddr,
  input  logic [1:0]            htrans,
  input  logic                  hwrite,
  input  logic [2:0]            hsize,
  input  logic [2:0]            hburst,
  input  logic [3:0]            hprot,
  input  logic                  hmastlock,
  input  logic [DATA_WIDTH-1:0] hwdata,
  input  logic                  hready,
  output logic [DATA_WIDTH-1:0] hrdata,
  output logic                  hreadyout,
  output logic                  hresp
);

  localparam logic [ADDR_WIDTH-1:0] ADDR_MAX = 32'h0000_00FF;

  // Word indices (addr[7:2])
  localparam logic [5:0] WIDX_CTRL    = 6'h00;
  localparam logic [5:0] WIDX_STATUS  = 6'h01;
  localparam logic [5:0] WIDX_DATA0   = 6'h02;
  localparam logic [5:0] WIDX_DATA1   = 6'h03;
  localparam logic [5:0] WIDX_SCRATCH = 6'h04;
  localparam logic [5:0] WIDX_SEC_KEY = 6'h05;
  localparam logic [5:0] WIDX_CFG_A   = 6'h06;
  localparam logic [5:0] WIDX_CFG_B   = 6'h07;

  // Active HTRANS encodings (IDLE=2'b00, BUSY=2'b01, NONSEQ=2'b10, SEQ=2'b11)
  localparam logic [1:0] HTRANS_NONSEQ = 2'b10;
  localparam logic [1:0] HTRANS_SEQ    = 2'b11;

  // HSIZE encodings
  localparam logic [2:0] HSIZE_BYTE = 3'b000;
  localparam logic [2:0] HSIZE_HALF = 3'b001;
  localparam logic [2:0] HSIZE_WORD = 3'b010;

  // Register bank (0x00 - 0x1C) and SRAM (0x20 - 0xFF, 56 words)
  logic [31:0] ctrl_reg;
  logic [31:0] data0_reg;
  logic [31:0] data1_reg;
  logic [31:0] scratch_reg;
  logic [31:0] sec_key_reg;
  logic [31:0] cfg_a_reg;
  logic [31:0] cfg_b_reg;
  logic [31:0] sram_mem[56];
  logic [7:0]  txn_cnt;
  logic [7:0]  err_cnt;

  // Pipelined data-phase capture registers
  logic                  dp_valid_q;
  logic [ADDR_WIDTH-1:0] dp_addr_q;
  logic                  dp_write_q;
  logic [2:0]            dp_size_q;
  logic [2:0]            dp_burst_q;
  logic [3:0]            dp_prot_q;
  logic                  dp_lock_q;
  logic                  dp_err_q;

  // Wait-state & 2-cycle ERROR response state
  logic [1:0]  wait_cnt_q;
  logic        err_cyc2_q;
  logic        hreadyout_q;
  logic        hresp_q;
  logic [31:0] hrdata_q;

  assign hreadyout = hreadyout_q;
  assign hresp     = hresp_q;
  assign hrdata    = hrdata_q;

  function automatic logic is_access_error(
    input logic [ADDR_WIDTH-1:0] addr,
    input logic                  wr,
    input logic [2:0]            size,
    input logic [3:0]            prot
  );
    if (size > HSIZE_WORD)                         return 1'b1;
    if (size == HSIZE_HALF && addr[0])             return 1'b1;
    if (size == HSIZE_WORD && addr[1:0] != 2'b00)  return 1'b1;
    if (addr > ADDR_MAX)                           return 1'b1;
    if (addr[7:2] == WIDX_STATUS && wr)            return 1'b1;
    if (addr[7:2] == WIDX_SEC_KEY && !prot[1])     return 1'b1;
    return 1'b0;
  endfunction : is_access_error

  function automatic logic [31:0] apply_ahb_write(
    input logic [31:0] cur_val,
    input logic [31:0] wr_val,
    input logic [1:0]  addr_lo,
    input logic [2:0]  size
  );
    logic [31:0] res;
    res = cur_val;
    case (size)
      HSIZE_BYTE: begin
        case (addr_lo)
          2'b00: res[7:0]   = wr_val[7:0];
          2'b01: res[15:8]  = wr_val[15:8];
          2'b10: res[23:16] = wr_val[23:16];
          2'b11: res[31:24] = wr_val[31:24];
          default: ;
        endcase
      end
      HSIZE_HALF: begin
        if (!addr_lo[1]) res[15:0]  = wr_val[15:0];
        else             res[31:16] = wr_val[31:16];
      end
      HSIZE_WORD: begin
        res = wr_val;
      end
      default: ;
    endcase
    return res;
  endfunction : apply_ahb_write

  function automatic logic [31:0] read_word_raw(
    input logic [5:0] widx,
    input logic [7:0] cur_err_cnt,
    input logic [7:0] cur_txn_cnt
  );
    case (widx)
      WIDX_CTRL:    return ctrl_reg;
      WIDX_STATUS:  return {16'hA55A, cur_err_cnt, cur_txn_cnt};
      WIDX_DATA0:   return data0_reg;
      WIDX_DATA1:   return data1_reg;
      WIDX_SCRATCH: return scratch_reg;
      WIDX_SEC_KEY: return sec_key_reg;
      WIDX_CFG_A:   return cfg_a_reg;
      WIDX_CFG_B:   return cfg_b_reg;
      default: begin
        if (widx >= 6'h08) return sram_mem[widx - 6'h08];
        return 32'h0000_0000;
      end
    endcase
  endfunction : read_word_raw

  // Read with write-to-read bypass for back-to-back RAW hazards and STATUS counters
  function automatic logic [31:0] read_word_fwd(
    input logic [ADDR_WIDTH-1:0] rd_addr,
    input logic                  wr_commit,
    input logic [ADDR_WIDTH-1:0] wr_addr,
    input logic [2:0]            wr_size,
    input logic [31:0]           wr_data,
    input logic [7:0]            next_err_cnt,
    input logic [7:0]            next_txn_cnt
  );
    logic [31:0] raw;
    raw = read_word_raw(rd_addr[7:2], next_err_cnt, next_txn_cnt);
    if (wr_commit && (rd_addr[7:2] == wr_addr[7:2]) && (rd_addr[7:2] != WIDX_STATUS)) begin
      return apply_ahb_write(raw, wr_data, wr_addr[1:0], wr_size);
    end
    return raw;
  endfunction : read_word_fwd

  always_ff @(posedge hclk or negedge hresetn) begin
    if (!hresetn) begin
      ctrl_reg    <= 32'h0000_0001;
      data0_reg   <= 32'h0000_0000;
      data1_reg   <= 32'h0000_0000;
      scratch_reg <= 32'h1234_5678;
      sec_key_reg <= 32'h0000_0000;
      cfg_a_reg   <= 32'h0000_0000;
      cfg_b_reg   <= 32'h0000_0000;
      for (int i = 0; i < 56; i++) begin
        sram_mem[i] <= 32'h0000_0000;
      end
      txn_cnt     <= 8'h00;
      err_cnt     <= 8'h00;
      dp_valid_q  <= 1'b0;
      dp_addr_q   <= '0;
      dp_write_q  <= 1'b0;
      dp_size_q   <= 3'd0;
      dp_burst_q  <= 3'd0;
      dp_prot_q   <= 4'd0;
      dp_lock_q   <= 1'b0;
      dp_err_q    <= 1'b0;
      wait_cnt_q  <= 2'd0;
      err_cyc2_q  <= 1'b0;
      hreadyout_q <= 1'b1;
      hresp_q     <= 1'b0;
      hrdata_q    <= 32'h0000_0000;
    end else begin
      // 1. Mid data-phase wait states or ERROR cycle 1 -> cycle 2 transition
      if (!hreadyout_q) begin
        if (dp_valid_q && dp_err_q && !err_cyc2_q) begin
          // Transition from ERROR cycle 1 (HREADYOUT=0, HRESP=1) to cycle 2 (HREADYOUT=1, HRESP=1)
          err_cyc2_q  <= 1'b1;
          hreadyout_q <= 1'b1;
          hresp_q     <= 1'b1;
          hrdata_q    <= 32'h0000_0000;
        end else if (wait_cnt_q <= 2'd1) begin
          // Final wait cycle complete: assert HREADYOUT=1 and present read data
          wait_cnt_q  <= 2'd0;
          hreadyout_q <= 1'b1;
          hresp_q     <= 1'b0;
          if (dp_valid_q && !dp_write_q && !dp_err_q) begin
            hrdata_q <= read_word_raw(dp_addr_q[7:2], err_cnt, txn_cnt);
          end else begin
            hrdata_q <= 32'h0000_0000;
          end
        end else begin
          wait_cnt_q <= wait_cnt_q - 2'd1;
        end
      end
      // 2. HREADY is high: retire completing data phase and accept next address phase
      else if (hready) begin
        automatic logic       wr_commit;
        automatic logic [7:0] next_txn_cnt;
        automatic logic [7:0] next_err_cnt;
        automatic logic [1:0] next_wait_cfg;
        automatic logic [31:0] next_ctrl;
        automatic logic       accept_new;
        automatic logic       new_err;
        automatic logic [1:0] new_waits;

        wr_commit     = dp_valid_q && !dp_err_q && dp_write_q;
        next_txn_cnt  = dp_valid_q ? (txn_cnt + 8'd1) : txn_cnt;
        next_err_cnt  = (dp_valid_q && dp_err_q) ? (err_cnt + 8'd1) : err_cnt;
        next_ctrl     = (wr_commit && dp_addr_q[7:2] == WIDX_CTRL)
                          ? apply_ahb_write(ctrl_reg, hwdata, dp_addr_q[1:0], dp_size_q)
                          : ctrl_reg;
        next_wait_cfg = next_ctrl[3:2];

        // Commit completing data phase
        if (dp_valid_q) begin
          txn_cnt <= next_txn_cnt;
          if (dp_err_q) begin
            err_cnt <= next_err_cnt;
          end else if (dp_write_q) begin
            case (dp_addr_q[7:2])
              WIDX_CTRL:    ctrl_reg    <= next_ctrl;
              WIDX_DATA0:   data0_reg   <= apply_ahb_write(data0_reg,   hwdata, dp_addr_q[1:0], dp_size_q);
              WIDX_DATA1:   data1_reg   <= apply_ahb_write(data1_reg,   hwdata, dp_addr_q[1:0], dp_size_q);
              WIDX_SCRATCH: scratch_reg <= apply_ahb_write(scratch_reg, hwdata, dp_addr_q[1:0], dp_size_q);
              WIDX_SEC_KEY: sec_key_reg <= apply_ahb_write(sec_key_reg, hwdata, dp_addr_q[1:0], dp_size_q);
              WIDX_CFG_A:   cfg_a_reg   <= apply_ahb_write(cfg_a_reg,   hwdata, dp_addr_q[1:0], dp_size_q);
              WIDX_CFG_B:   cfg_b_reg   <= apply_ahb_write(cfg_b_reg,   hwdata, dp_addr_q[1:0], dp_size_q);
              default: begin
                if (dp_addr_q[7:2] >= 6'h08) begin
                  automatic logic [5:0] sidx;
                  sidx = dp_addr_q[7:2] - 6'h08;
                  sram_mem[sidx] <= apply_ahb_write(sram_mem[sidx], hwdata, dp_addr_q[1:0], dp_size_q);
                end
              end
            endcase
          end
        end

        err_cyc2_q <= 1'b0;

        // Accept next pipelined address phase (NONSEQ or SEQ while HSEL=1)
        accept_new = hsel && (htrans == HTRANS_NONSEQ || htrans == HTRANS_SEQ);
        if (accept_new) begin
          new_err   = is_access_error(haddr, hwrite, hsize, hprot);
          new_waits = (!new_err && haddr[7:2] != WIDX_CTRL) ? next_wait_cfg : 2'd0;

          dp_valid_q <= 1'b1;
          dp_addr_q  <= haddr;
          dp_write_q <= hwrite;
          dp_size_q  <= hsize;
          dp_burst_q <= hburst;
          dp_prot_q  <= hprot;
          dp_lock_q  <= hmastlock;
          dp_err_q   <= new_err;

          if (new_err) begin
            // ERROR cycle 1: HREADYOUT=0, HRESP=1
            wait_cnt_q  <= 2'd0;
            hreadyout_q <= 1'b0;
            hresp_q     <= 1'b1;
            hrdata_q    <= 32'h0000_0000;
          end else if (new_waits == 2'd0) begin
            // 0-wait transfer: HREADYOUT=1, HRESP=0
            wait_cnt_q  <= 2'd0;
            hreadyout_q <= 1'b1;
            hresp_q     <= 1'b0;
            if (!hwrite) begin
              hrdata_q <= read_word_fwd(haddr, wr_commit, dp_addr_q, dp_size_q, hwdata,
                                        next_err_cnt, next_txn_cnt);
            end else begin
              hrdata_q <= 32'h0000_0000;
            end
          end else begin
            // Insert programmed wait states
            wait_cnt_q  <= new_waits;
            hreadyout_q <= 1'b0;
            hresp_q     <= 1'b0;
            hrdata_q    <= 32'h0000_0000;
          end
        end else begin
          // IDLE or BUSY cycle: no active data phase on next cycle
          dp_valid_q  <= 1'b0;
          dp_err_q    <= 1'b0;
          wait_cnt_q  <= 2'd0;
          hreadyout_q <= 1'b1;
          hresp_q     <= 1'b0;
          hrdata_q    <= 32'h0000_0000;
        end
      end
    end
  end

endmodule
