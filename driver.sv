import uvm_pkg::*;
`include "uvm_macros.svh"

class bus_driver extends uvm_driver #(bus_transaction);

    `uvm_component_utils(bus_driver)

    virtual bus_if vif;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        if (!uvm_config_db#(virtual bus_if)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "No virtual interface found")
    endfunction

    // Intentionally passive — DUT is self-stimulated by the
    // embedded RISC-V program in IMEM. Driver just drains the
    // sequencer so it doesn't block.
   	/* 
   	virtual task run_phase(uvm_phase phase);
        forever begin
            seq_item_port.get_next_item(req);
            seq_item_port.item_done();
        end
    endtask
    */
    virtual task run_phase(uvm_phase phase);
        forever begin
            seq_item_port.get_next_item(req);

            vif.uvm_drive_en <= 1;
            vif.uvm_core_id  <= req.core_id;

            vif.uvm_mem_read  <= req.busRd;
            vif.uvm_mem_write <= req.busRdX;

            vif.uvm_addr  <= req.addr;
            vif.uvm_wdata <= req.uvm_wdata;

            @(posedge vif.clk);

            vif.uvm_drive_en <= 0;

            seq_item_port.item_done();
        end
    endtask
endclass