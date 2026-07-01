`ifndef DESIGN_SV
`define DESIGN_SV

`timescale 1ns/1ps

`include "01_pc.v"
`include "02_imem.v"
`include "03_decoder.v"
`include "04_regfile.v"
`include "05_alu.v"
`include "06_control_unit.v"
`include "07_l1_cache.v"
`include "08_risc_core_top.v"
`include "shared_bus.v"
`include "11_l2_stub.v"
`include "12_dram_model.v"
`include "moesi_fsm.sv"
`include "ace_fsm.sv"
`include "phantom_classifier.v"

// ============================================================
// TOP: riscv_2core_top
// ← module keyword MUST come after all includes
// ============================================================
module riscv_2core_top (
    input  wire clk,
    input  wire rst,

  	//UVM Control
    input        uvm_drive_en,
    input        uvm_core_id,
    input        uvm_mem_read,
    input        uvm_mem_write,
    input [31:0] uvm_addr,
    input [31:0] uvm_wdata,
  
    output wire [31:0] bus_transaction_count,
    output wire        bus_busy
);

    wire c0_uvm_en = uvm_drive_en && (uvm_core_id == 0);
  	wire c1_uvm_en = uvm_drive_en && (uvm_core_id == 1);
// ============================================================
// CORE 0 SIGNALS
// ============================================================
wire        c0_busRd,  c0_busRdX,  c0_busUpgr;
wire [31:0] c0_addr;
wire        c0_supply_valid;
wire [31:0] c0_supply_data;
wire [31:0] c0_supply_addr;
wire [31:0] c0_bus_data;
wire        c0_bus_data_valid;
wire        c0_shared;
wire        c0_snoop_valid;
wire        c0_snoop_invalidate;
wire [31:0] c0_snoop_addr;
wire        c0_grant;

// ============================================================
// CORE 1 SIGNALS
// ============================================================
wire        c1_busRd,  c1_busRdX,  c1_busUpgr;
wire [31:0] c1_addr;
wire        c1_supply_valid;
wire [31:0] c1_supply_data;
wire [31:0] c1_supply_addr;
wire [31:0] c1_bus_data;
wire        c1_bus_data_valid;
wire        c1_shared;
wire        c1_snoop_valid;
wire        c1_snoop_invalidate;
wire [31:0] c1_snoop_addr;
wire        c1_grant;

// ============================================================
// L2 / BUS SIGNALS
// ============================================================
wire        l2_read;
wire [31:0] l2_addr;
wire [31:0] l2_bus_data;
wire        l2_bus_data_valid;
wire        l2_ready;

// ============================================================
// DRAM SIGNALS  ← NEW
// ============================================================
wire        dram_req;
wire        dram_we;
wire [31:0] dram_addr;
wire [31:0] dram_wdata;
wire [31:0] dram_rdata;
wire        dram_ready;

// ============================================================
// CORE 0 INSTANTIATION
// ============================================================
riscv_core core0 (
    .clk(clk),
    .rst(rst),

    .busRd(c0_busRd),
    .busRdX(c0_busRdX),
    .busUpgr(c0_busUpgr),
    .addr(c0_addr),

    .supply_valid(c0_supply_valid),
    .supply_data(c0_supply_data),
    .supply_addr(c0_supply_addr),

    .bus_data(c0_bus_data),
    .bus_data_valid(c0_bus_data_valid),
    .shared(c0_shared),

    .snoop_valid(c0_snoop_valid),
    .snoop_invalidate(c0_snoop_invalidate),
    .snoop_addr(c0_snoop_addr),

  	//----
    .uvm_drive_en (c0_uvm_en),
    .uvm_mem_read (uvm_mem_read),
    .uvm_mem_write(uvm_mem_write),
    .uvm_addr     (uvm_addr),
    .uvm_wdata    (uvm_wdata),
  	//----
    .cache_ready_out()
);

// ============================================================
// CORE 1 INSTANTIATION
// ============================================================
riscv_core core1 (
    .clk(clk),
    .rst(rst),

    .busRd(c1_busRd),
    .busRdX(c1_busRdX),
    .busUpgr(c1_busUpgr),
    .addr(c1_addr),

    .supply_valid(c1_supply_valid),
    .supply_data(c1_supply_data),
    .supply_addr(c1_supply_addr),

    .bus_data(c1_bus_data),
    .bus_data_valid(c1_bus_data_valid),
    .shared(c1_shared),

    .snoop_valid(c1_snoop_valid),
    .snoop_invalidate(c1_snoop_invalidate),
    .snoop_addr(c1_snoop_addr),
	
  	//-----
  	.uvm_drive_en (c1_uvm_en),
    .uvm_mem_read (uvm_mem_read),
    .uvm_mem_write(uvm_mem_write),
    .uvm_addr     (uvm_addr),
    .uvm_wdata    (uvm_wdata),
  	//-----
  
    .cache_ready_out()
);

// ============================================================
// SHARED BUS INSTANTIATION [23]
// ============================================================
shared_bus bus (
    .clk(clk),
    .rst(rst),

    // Core 0
    .c0_busRd(c0_busRd),
    .c0_busRdX(c0_busRdX),
    .c0_busUpgr(c0_busUpgr),
    .c0_addr(c0_addr),
    .c0_supply_valid(c0_supply_valid),
    .c0_supply_data(c0_supply_data),
    .c0_grant(c0_grant),
    .c0_bus_data(c0_bus_data),
    .c0_bus_data_valid(c0_bus_data_valid),
    .c0_shared(c0_shared),
    .c0_snoop_valid(c0_snoop_valid),
    .c0_snoop_invalidate(c0_snoop_invalidate),
    .c0_snoop_addr(c0_snoop_addr),

    // Core 1
    .c1_busRd(c1_busRd),
    .c1_busRdX(c1_busRdX),
    .c1_busUpgr(c1_busUpgr),
    .c1_addr(c1_addr),
    .c1_supply_valid(c1_supply_valid),
    .c1_supply_data(c1_supply_data),
    .c1_grant(c1_grant),
    .c1_bus_data(c1_bus_data),
    .c1_bus_data_valid(c1_bus_data_valid),
    .c1_shared(c1_shared),
    .c1_snoop_valid(c1_snoop_valid),
    .c1_snoop_invalidate(c1_snoop_invalidate),
    .c1_snoop_addr(c1_snoop_addr),

    // L2
    .l2_read(l2_read),
    .l2_addr(l2_addr),
    .l2_rdata(l2_bus_data),
    .l2_ready(l2_ready),

    // Debug
    .bus_transaction_count(bus_transaction_count),
    .bus_busy(bus_busy)
);

// ============================================================
// L2 STUB INSTANTIATION [9]
// ============================================================
l2_stub l2 (
    .clk(clk),
    .rst(rst),

    .busRd(l2_read),
    .busRdX(1'b0),          // still simplified [14]
    .addr(l2_addr),

    .supply_valid(1'b0),    // writeback path still TODO [14]
    .supply_data(32'b0),

    .bus_data(l2_bus_data),
    .bus_data_valid(l2_bus_data_valid),
    .ready(l2_ready),

    // DRAM connections ← NEW
    .dram_req(dram_req),
    .dram_we(dram_we),
    .dram_addr(dram_addr),
    .dram_wdata(dram_wdata),
    .dram_rdata(dram_rdata),
    .dram_ready(dram_ready)
);

// ============================================================
// DRAM MODEL INSTANTIATION ← NEW [12]
// ============================================================
dram_model dram (
    .clk(clk),
    .rst(rst),

    .dram_req(dram_req),
    .dram_we(dram_we),
    .dram_addr(dram_addr),
    .dram_wdata(dram_wdata),
    .dram_rdata(dram_rdata),
    .dram_ready(dram_ready)
);

endmodule   // ← THIS must be the LAST line
`endif