import uvm_pkg::*;
`include "uvm_macros.svh"

module tb_top;

    logic clk;
    logic rst;

    bus_if vif(clk);

    //---
    riscv_2core_top dut (
      .clk(clk),
      .rst(rst),

      .uvm_drive_en(vif.uvm_drive_en),
      .uvm_core_id(vif.uvm_core_id),
      .uvm_mem_read(vif.uvm_mem_read),
      .uvm_mem_write(vif.uvm_mem_write),
      .uvm_addr(vif.uvm_addr),
      .uvm_wdata(vif.uvm_wdata),

      .bus_transaction_count(vif.bus_transaction_count),
      .bus_busy(vif.bus_busy)
  	);
    //---
   /* riscv_2core_top dut (
        .clk(clk),
        .rst(rst),
        .bus_transaction_count(vif.bus_transaction_count),
        .bus_busy(vif.bus_busy)
    );
*/
    // CORE 0
    assign vif.c0_busRd           = dut.c0_busRd;
    assign vif.c0_busRdX          = dut.c0_busRdX;
    assign vif.c0_busUpgr         = dut.c0_busUpgr;
    assign vif.c0_addr            = dut.c0_addr;
    assign vif.c0_supply_valid    = dut.c0_supply_valid;
    assign vif.c0_supply_data     = dut.c0_supply_data;
    assign vif.c0_supply_addr     = dut.c0_supply_addr;
    assign vif.c0_bus_data        = dut.c0_bus_data;
    assign vif.c0_bus_data_valid  = dut.c0_bus_data_valid;
    assign vif.c0_shared          = dut.c0_shared;
    assign vif.c0_snoop_valid     = dut.c0_snoop_valid;
    assign vif.c0_snoop_invalidate= dut.c0_snoop_invalidate;
    assign vif.c0_snoop_addr      = dut.c0_snoop_addr;
    assign vif.c0_grant           = dut.c0_grant;

    // CORE 1
    assign vif.c1_busRd           = dut.c1_busRd;
    assign vif.c1_busRdX          = dut.c1_busRdX;
    assign vif.c1_busUpgr         = dut.c1_busUpgr;
    assign vif.c1_addr            = dut.c1_addr;
    assign vif.c1_supply_valid    = dut.c1_supply_valid;
    assign vif.c1_supply_data     = dut.c1_supply_data;
    assign vif.c1_supply_addr     = dut.c1_supply_addr;
    assign vif.c1_bus_data        = dut.c1_bus_data;
    assign vif.c1_bus_data_valid  = dut.c1_bus_data_valid;
    assign vif.c1_shared          = dut.c1_shared;
    assign vif.c1_snoop_valid     = dut.c1_snoop_valid;
    assign vif.c1_snoop_invalidate= dut.c1_snoop_invalidate;
    assign vif.c1_snoop_addr      = dut.c1_snoop_addr;
    assign vif.c1_grant           = dut.c1_grant;

    // L2
    assign vif.l2_read           = dut.l2_read;
    assign vif.l2_addr           = dut.l2_addr;
    assign vif.l2_bus_data       = dut.l2_bus_data;
    assign vif.l2_bus_data_valid = dut.l2_bus_data_valid;

  
  
  assign vif.dram_req   = dut.dram_req;
assign vif.dram_we    = dut.dram_we;
assign vif.dram_addr  = dut.dram_addr;
assign vif.dram_rdata = dut.dram_rdata;
assign vif.dram_ready = dut.dram_ready;
  
  
    // Clock
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // Reset
    initial begin
        rst = 1;
        #20;
        rst = 0;
    end

    // UVM start
    initial begin
        uvm_config_db#(virtual bus_if)::set(null, "*", "vif", vif);
        run_test("base_test");
    end

    // Waves
    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, tb_top);
    end

endmodule