//------------------------------------------------------------------------------
// File: tb/svpp_compat/uvm_svpp_macros.svh
// Description: UVM 1.2 macro compatibility header for SV++ 1.12.0 Store builds
//              (where SVPP_ENABLE_CRAVE=OFF and SVPP_ENABLE_FC4SC=OFF prevent
//               unmodified Accellera uvm_pkg.sv from compiling).
//------------------------------------------------------------------------------
`ifndef UVM_SVPP_MACROS_SVH
`define UVM_SVPP_MACROS_SVH

`define uvm_object_utils(T) \
  typedef uvm_object_registry #(T, `"T`") type_id; \
  static function type_id get_type(); \
    return type_id::get(); \
  endfunction \
  virtual function string get_type_name(); \
    return `"T`"; \
  endfunction \
  virtual function uvm_object create(string name = ""); \
    T tmp = new(name); \
    return tmp; \
  endfunction

`define uvm_object_utils_begin(T) \
  `uvm_object_utils(T)

`define uvm_object_utils_end

`define uvm_field_int(ARG, FLAG)
`define uvm_field_enum(T, ARG, FLAG)
`define uvm_field_string(ARG, FLAG)
`define uvm_field_object(ARG, FLAG)

`define uvm_component_utils(T) \
  typedef uvm_component_registry #(T, `"T`") type_id; \
  static function type_id get_type(); \
    return type_id::get(); \
  endfunction \
  virtual function string get_type_name(); \
    return `"T`"; \
  endfunction

`define uvm_component_param_utils(T) \
  typedef uvm_component_registry #(T, `"T`") type_id; \
  static function type_id get_type(); \
    return type_id::get(); \
  endfunction \
  virtual function string get_type_name(); \
    return `"T`"; \
  endfunction

`define uvm_info(ID, MSG, VERBOSITY) \
  begin \
    if (VERBOSITY <= uvm_report_pkg_verbosity) begin \
      uvm_report_info(ID, MSG, VERBOSITY, `__FILE__, `__LINE__); \
    end \
  end

`define uvm_warning(ID, MSG) \
  begin \
    uvm_report_warning(ID, MSG, `__FILE__, `__LINE__); \
  end

`define uvm_error(ID, MSG) \
  begin \
    uvm_report_error(ID, MSG, `__FILE__, `__LINE__); \
  end

`define uvm_fatal(ID, MSG) \
  begin \
    uvm_report_fatal(ID, MSG, `__FILE__, `__LINE__); \
  end

`define uvm_analysis_imp_decl(SFX) \
  class uvm_analysis_imp``SFX #(type T = int, type IMP = int) extends uvm_analysis_subscriber_base #(T); \
    IMP m_imp; \
    function new(string name = "", IMP imp = null); \
      super.new(name); \
      m_imp = imp; \
    endfunction \
    virtual function void write(T t); \
      if (m_imp != null) m_imp.write``SFX(t); \
    endfunction \
  endclass

`endif
