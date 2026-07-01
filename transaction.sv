import uvm_pkg::*;
`include "uvm_macros.svh"

class bus_transaction extends uvm_sequence_item;

    // =========================================================
    // IDENTIFICATION
    // =========================================================
    rand bit        core_id;   // 0 = core0, 1 = core1

    // =========================================================
    // REQUEST PHASE (CORE → BUS)
    // =========================================================
    rand bit        busRd;
    rand bit        busRdX;
    rand bit        busUpgr;
    rand bit [31:0] addr;
  
  	//==========================================================
    rand bit        uvm_mem_read;
    rand bit        uvm_mem_write;
    rand bit [31:0] uvm_wdata;
  	//----------------------------------------------------------
  
    // =========================================================
    // SNOOP PHASE (BUS → OTHER CORE)
    // =========================================================
    bit             snoop_valid;
    bit             snoop_invalidate;
    bit [31:0]      snoop_addr;

    // =========================================================
    // SUPPLY PHASE (CACHE → BUS)
    // =========================================================
    bit             supply_valid;
    bit [31:0]      supply_data;
    bit [31:0]      supply_addr;

    // =========================================================
    // RESPONSE PHASE (BUS → CORE)
    // =========================================================
    bit [31:0]      bus_data;
    bit             bus_data_valid;
    bit             shared;

    // =========================================================
    // ARBITRATION / DEBUG
    // =========================================================
    bit             grant;
    bit             bus_busy;

    // =========================================================
    // CONSTRAINTS (IMPORTANT)
    // =========================================================

    // Only ONE request type at a time
    constraint valid_req {
        (busRd + busRdX + busUpgr) == 1;
    }

    // Address alignment (word aligned)
    constraint addr_align {
        addr[1:0] == 2'b00;
    }

    // =========================================================
    // UVM MACROS
    // =========================================================
    `uvm_object_utils_begin(bus_transaction)

        `uvm_field_int(core_id, UVM_ALL_ON)

        `uvm_field_int(busRd, UVM_ALL_ON)
        `uvm_field_int(busRdX, UVM_ALL_ON)
        `uvm_field_int(busUpgr, UVM_ALL_ON)
        `uvm_field_int(addr, UVM_ALL_ON)

        `uvm_field_int(snoop_valid, UVM_ALL_ON)
        `uvm_field_int(snoop_invalidate, UVM_ALL_ON)
        `uvm_field_int(snoop_addr, UVM_ALL_ON)

        `uvm_field_int(supply_valid, UVM_ALL_ON)
        `uvm_field_int(supply_data, UVM_ALL_ON)
        `uvm_field_int(supply_addr, UVM_ALL_ON)

        `uvm_field_int(bus_data, UVM_ALL_ON)
        `uvm_field_int(bus_data_valid, UVM_ALL_ON)
        `uvm_field_int(shared, UVM_ALL_ON)

        `uvm_field_int(grant, UVM_ALL_ON)
        `uvm_field_int(bus_busy, UVM_ALL_ON)

    `uvm_object_utils_end

    // =========================================================
    // CONSTRUCTOR
    // =========================================================
    function new(string name = "bus_transaction");
        super.new(name);
    endfunction

    // =========================================================
    // CUSTOM PRINT (VERY USEFUL FOR DEBUG)
    // =========================================================
    function string convert2string();

        return $sformatf(
          "\n[BUS TX]\n core=%0d addr=0x%08h\n REQ: Rd=%0d RdX=%0d Upgr=%0d\n SNOOP: request=%0d inval=%0d addr=0x%08h\n SUPPLY: valid=%0d data=0x%08h\n RESP: data=0x%08h valid=%0d shared=%0d\n grant=%0d busy=%0d\n",
            core_id, addr,
            busRd, busRdX, busUpgr,
            snoop_valid, snoop_invalidate, snoop_addr,
            supply_valid, supply_data,
            bus_data, bus_data_valid, shared,
            grant, bus_busy
        );

    endfunction

endclass