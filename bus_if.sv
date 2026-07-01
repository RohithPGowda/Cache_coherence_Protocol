interface bus_if(input logic clk);

    // =========================================================
    // ================= CORE 0 → BUS ===========================
    // =========================================================
    logic        c0_busRd;
    logic        c0_busRdX;
    logic        c0_busUpgr;
    logic [31:0] c0_addr;

    logic        c0_supply_valid;
    logic [31:0] c0_supply_data;
    logic [31:0] c0_supply_addr;

    // =========================================================
    // ================= CORE 1 → BUS ===========================
    // =========================================================
    logic        c1_busRd;
    logic        c1_busRdX;
    logic        c1_busUpgr;
    logic [31:0] c1_addr;

    logic        c1_supply_valid;
    logic [31:0] c1_supply_data;
    logic [31:0] c1_supply_addr;
  
  // Add to bus_if.sv [12]
// =========================================================
// ================= DRAM ===================================
// =========================================================
logic        dram_req;
logic        dram_we;
logic [31:0] dram_addr;
logic [31:0] dram_rdata;
logic        dram_ready;

    // =========================================================
    // ================= BUS → CORE 0 ===========================
    // =========================================================
    logic [31:0] c0_bus_data;
    logic        c0_bus_data_valid;
    logic        c0_shared;

    logic        c0_snoop_valid;
    logic        c0_snoop_invalidate;
    logic [31:0] c0_snoop_addr;

    logic        c0_grant;

    // =========================================================
    // ================= BUS → CORE 1 ===========================
    // =========================================================
    logic [31:0] c1_bus_data;
    logic        c1_bus_data_valid;
    logic        c1_shared;

    logic        c1_snoop_valid;
    logic        c1_snoop_invalidate;
    logic [31:0] c1_snoop_addr;

    logic        c1_grant;

    // =========================================================
    // ================= BUS ↔ L2 ===============================
    // =========================================================
    logic        l2_read;
    logic [31:0] l2_addr;

    logic [31:0] l2_bus_data;
    logic        l2_bus_data_valid;

    // =========================================================
    // ================= DEBUG (OPTIONAL BUT USEFUL) ============
    // =========================================================
    logic [31:0] bus_transaction_count;
    logic        bus_busy;

  	// ================= UVM CONTROL =================
    logic        uvm_drive_en;
    logic        uvm_core_id;
    logic        uvm_mem_read;
    logic        uvm_mem_write;
    logic [31:0] uvm_addr;
    logic [31:0] uvm_wdata;
endinterface