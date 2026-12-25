//------------------------------------------------------------------------------
// File: rtl/apb4_slave_dut.sv
// Description: Synthesizable AMBA APB4 (IHI 0024C) Subordinate DUT
//   Register Map (8 x 32-bit registers, byte-addressed 0x00 - 0x1C):
//     0x00 CTRL    (RW)    Reset 0x0000_0001
//                          [0]   enable
//                          [1]   irq_en
//                          [3:2] wait_cfg (0..3 extra wait states on valid accesses)
//     0x04 STATUS  (RO)    Reset 0xA55A_0001 ([15:8]=err_cnt, [7:0]=txn_cnt)
//                          Writes return PSLVERR=1
//     0x08 DATA0   (RW)    Reset 0x0000_0000 (supports PSTRB[3:0])
//     0x0C DATA1   (RW)    Reset 0x0000_0000 (supports PSTRB[3:0])
//     0x10 SCRATCH (RW)    Reset 0x1234_5678 (supports PSTRB[3:0])
//     0x14 SEC_KEY (PRIV)  Reset 0x0000_0000 (requires PPROT[0]==1; else PSLVERR=1)
//     0x18 CFG_A   (RW)    Reset 0x0000_0000 (supports PSTRB[3:0])
//     0x1C CFG_B   (RW)    Reset 0x0000_0000 (supports PSTRB[3:0])
//   Error Rules:
//     - Unaligned address (PADDR[1:0] != 2'b00) -> PSLVERR=1
//     - Out-of-range address (PADDR > 8'h1C)    -> PSLVERR=1
//     - Write to RO register (0x04)             -> PSLVERR=1
//     - Unprivileged access to SEC_KEY (0x14)   -> PSLVERR=1
//------------------------------------------------------------------------------
`timescale 1ns/1ps

module apb4_slave_dut #(
  parameter int ADDR_WIDTH = 8,
  parameter int DATA_WIDTH = 32
) (
  input  logic                    pclk,
  input  logic                    presetn,
  input  logic                    psel,
  input  logic                    penable,
  input  logic                    pwrite,
  input  logic [ADDR_WIDTH-1:0]   paddr,
  input  logic [DATA_WIDTH-1:0]   pwdata,
  input  logic [DATA_WIDTH/8-1:0] pstrb,
  input  logic [2:0]              pprot,
  output logic [DATA_WIDTH-1:0]   prdata,
  output logic                    pready,
  output logic                    pslverr
);

  localparam logic [ADDR_WIDTH-1:0] ADDR_CTRL    = 8'h00;
  localparam logic [ADDR_WIDTH-1:0] ADDR_STATUS  = 8'h04;
  localparam logic [ADDR_WIDTH-1:0] ADDR_DATA0   = 8'h08;
  localparam logic [ADDR_WIDTH-1:0] ADDR_DATA1   = 8'h0C;
  localparam logic [ADDR_WIDTH-1:0] ADDR_SCRATCH = 8'h10;
  localparam logic [ADDR_WIDTH-1:0] ADDR_SEC_KEY = 8'h14;
  localparam logic [ADDR_WIDTH-1:0] ADDR_CFG_A   = 8'h18;
  localparam logic [ADDR_WIDTH-1:0] ADDR_CFG_B   = 8'h1C;
  localparam logic [ADDR_WIDTH-1:0] ADDR_MAX     = 8'h1C;

  // Internal register bank
  logic [31:0] ctrl_reg;
  logic [31:0] data0_reg;
  logic [31:0] data1_reg;
  logic [31:0] scratch_reg;
  logic [31:0] sec_key_reg;
  logic [31:0] cfg_a_reg;
  logic [31:0] cfg_b_reg;
  logic [7:0]  txn_cnt;
  logic [7:0]  err_cnt;

  // Wait-state and response registers
  logic [1:0]  wait_cnt;
  logic        pready_q;
  logic        pslverr_q;
  logic [31:0] prdata_q;

  assign pready  = pready_q;
  assign pslverr = pslverr_q;
  assign prdata  = prdata_q;

  function automatic logic is_access_error(
    input logic [ADDR_WIDTH-1:0] addr,
    input logic                  wr,
    input logic [2:0]            prot
  );
    if (addr[1:0] != 2'b00) return 1'b1;
    if (addr > ADDR_MAX)    return 1'b1;
    if (addr == ADDR_STATUS && wr) return 1'b1;
    if (addr == ADDR_SEC_KEY && !prot[0]) return 1'b1;
    return 1'b0;
  endfunction : is_access_error

  function automatic logic [31:0] read_reg_value(
    input logic [ADDR_WIDTH-1:0] addr
  );
    case (addr)
      ADDR_CTRL:    return ctrl_reg;
      ADDR_STATUS:  return {16'hA55A, err_cnt, txn_cnt};
      ADDR_DATA0:   return data0_reg;
      ADDR_DATA1:   return data1_reg;
      ADDR_SCRATCH: return scratch_reg;
      ADDR_SEC_KEY: return sec_key_reg;
      ADDR_CFG_A:   return cfg_a_reg;
      ADDR_CFG_B:   return cfg_b_reg;
      default:      return 32'h0000_0000;
    endcase
  endfunction : read_reg_value

  function automatic logic [31:0] apply_pstrb(
    input logic [31:0] cur_val,
    input logic [31:0] wr_val,
    input logic [3:0]  strb
  );
    logic [31:0] res;
    res = cur_val;
    if (strb[0]) res[7:0]   = wr_val[7:0];
    if (strb[1]) res[15:8]  = wr_val[15:8];
    if (strb[2]) res[23:16] = wr_val[23:16];
    if (strb[3]) res[31:24] = wr_val[31:24];
    return res;
  endfunction : apply_pstrb

  always_ff @(posedge pclk or negedge presetn) begin
    if (!presetn) begin
      ctrl_reg    <= 32'h0000_0001;
      data0_reg   <= 32'h0000_0000;
      data1_reg   <= 32'h0000_0000;
      scratch_reg <= 32'h1234_5678;
      sec_key_reg <= 32'h0000_0000;
      cfg_a_reg   <= 32'h0000_0000;
      cfg_b_reg   <= 32'h0000_0000;
      txn_cnt     <= 8'h00;
      err_cnt     <= 8'h00;
      wait_cnt    <= 2'd0;
      pready_q    <= 1'b0;
      pslverr_q   <= 1'b0;
      prdata_q    <= 32'h0000_0000;
    end else begin
      // SETUP phase: calculate wait states and prepare response if 0-wait
      if (psel && !penable) begin
        automatic logic err_now;
        automatic logic [1:0] next_wait;
        err_now = is_access_error(paddr, pwrite, pprot);
        next_wait = (!err_now && paddr != ADDR_CTRL) ? ctrl_reg[3:2] : 2'd0;
        wait_cnt <= next_wait;
        if (next_wait == 2'd0) begin
          pready_q  <= 1'b1;
          pslverr_q <= err_now;
          prdata_q  <= (!pwrite && !err_now) ? read_reg_value(paddr) : 32'h0000_0000;
        end else begin
          pready_q  <= 1'b0;
          pslverr_q <= 1'b0;
          prdata_q  <= 32'h0000_0000;
        end
      end
      // ACCESS phase with wait states remaining
      else if (psel && penable && !pready_q) begin
        if (wait_cnt <= 2'd1) begin
          automatic logic err_now;
          err_now = is_access_error(paddr, pwrite, pprot);
          wait_cnt  <= 2'd0;
          pready_q  <= 1'b1;
          pslverr_q <= err_now;
          prdata_q  <= (!pwrite && !err_now) ? read_reg_value(paddr) : 32'h0000_0000;
        end else begin
          wait_cnt <= wait_cnt - 2'd1;
        end
      end
      // ACCESS phase completing this clock edge
      else if (psel && penable && pready_q) begin
        automatic logic err_now;
        err_now = is_access_error(paddr, pwrite, pprot);
        txn_cnt <= txn_cnt + 8'd1;
        if (err_now) begin
          err_cnt <= err_cnt + 8'd1;
        end else if (pwrite) begin
          case (paddr)
            ADDR_CTRL:    ctrl_reg    <= apply_pstrb(ctrl_reg,    pwdata, pstrb);
            ADDR_DATA0:   data0_reg   <= apply_pstrb(data0_reg,   pwdata, pstrb);
            ADDR_DATA1:   data1_reg   <= apply_pstrb(data1_reg,   pwdata, pstrb);
            ADDR_SCRATCH: scratch_reg <= apply_pstrb(scratch_reg, pwdata, pstrb);
            ADDR_SEC_KEY: sec_key_reg <= apply_pstrb(sec_key_reg, pwdata, pstrb);
            ADDR_CFG_A:   cfg_a_reg   <= apply_pstrb(cfg_a_reg,   pwdata, pstrb);
            ADDR_CFG_B:   cfg_b_reg   <= apply_pstrb(cfg_b_reg,   pwdata, pstrb);
            default: ;
          endcase
        end
        pready_q  <= 1'b0;
        pslverr_q <= 1'b0;
        prdata_q  <= 32'h0000_0000;
      end
      // IDLE phase
      else begin
        wait_cnt  <= 2'd0;
        pready_q  <= 1'b0;
        pslverr_q <= 1'b0;
        prdata_q  <= 32'h0000_0000;
      end
    end
  end

endmodule
