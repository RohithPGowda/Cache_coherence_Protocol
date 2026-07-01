import uvm_pkg::*;
`include "uvm_macros.svh"

// ============================================================
// SEQ 1: Read Miss — I→E
// Both cores read addresses they don't have yet.
// Neither peer has the line → no supply → data from DRAM.
// Expected log:
//   snoop_valid=1  (peer is asked "do you have this?")
//   supply_valid=0 (peer has I, cannot supply)
//   shared=0       (peer had nothing → requester gets Exclusive)
//   MOESI: I→E,  ACE: I_ACE→UC
// ============================================================
class seq_read_miss extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_read_miss)
    function new(string name = "seq_read_miss"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== READ MISS: I->E ===", UVM_LOW)

        // Core 1 reads addr 0x0 — cold miss, goes Exclusive
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h0;
        finish_item(tx);

        // Core 0 reads addr 0x4 — cold miss, goes Exclusive
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h4;
        finish_item(tx);
    endtask
endclass

// ============================================================
// SEQ 2: Write Miss — I→M
// Core issues BusRdX to get exclusive ownership for write.
// Peer is snooped with invalidate=1 (if peer had a copy it's evicted).
// Expected log:
//   snoop_valid=1,  snoop_inval=1
//   supply_valid=1  if peer had E/M/O (peer supplies then invalidates)
//   supply_valid=0  if peer had I     (data comes from DRAM)
//   shared=0        (requester is sole owner)
//   MOESI: I→M / S→I on peer,   ACE: I_ACE→UD / any→I_ACE on peer
// ============================================================
class seq_write_miss extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_write_miss)
    function new(string name = "seq_write_miss"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== WRITE MISS: I->M ===", UVM_LOW)

        // Core 0 writes addr 0x4 → BusRdX → M, any C1 copy invalidated
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h4;
        finish_item(tx);

        // Core 1 writes same addr → BusRdX → M, C0 M-line snooped+evicted
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h4;
        finish_item(tx);
    endtask
endclass

// ============================================================
// SEQ 3: MOESI Owned — M→O
// Core 0 first gets M on addr 0x8.
// Core 1 then does BusRd on same addr:
//   C0 transitions M→O (stays owner, supplies data)
//   C1 gets S (shared copy)
// ============================================================
class seq_moesi_owned extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_moesi_owned)
    function new(string name = "seq_moesi_owned"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== MOESI OWNED: M->O ===", UVM_LOW)

        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h8;
        finish_item(tx);

        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h8;
        finish_item(tx);
    endtask
endclass

// ============================================================
// SEQ 4: Upgrade — S→M via BusRdX
// Note: driver currently drives only busRd/busRdX onto DUT.
// ============================================================
class seq_upgrade extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_upgrade)
    function new(string name = "seq_upgrade"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== UPGRADE: S->M via BusRdX ===", UVM_LOW)

        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h0;
        finish_item(tx);

        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h0;
        finish_item(tx);

        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h0;
        finish_item(tx);
    endtask
endclass

// ============================================================
// SEQ 5: Shared Read — I→S
// ============================================================
class seq_shared_read extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_shared_read)
    function new(string name = "seq_shared_read"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== SHARED READ: I->S ===", UVM_LOW)

        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h4;
        finish_item(tx);

        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h4;
        finish_item(tx);
    endtask
endclass

// ============================================================
// SEQ 6: ACE Trigger — write_cnt > WRITE_HIGH
// ============================================================
class seq_ace_trigger extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_ace_trigger)
    function new(string name = "seq_ace_trigger"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== ACE TRIGGER: write_cnt > WRITE_HIGH ===", UVM_LOW)

        repeat(12) begin
            tx = bus_transaction::type_id::create("tx");
            start_item(tx);
            tx.core_id = 0;
            tx.busRd   = 0;
            tx.busRdX  = 1;
            tx.busUpgr = 0;
            tx.addr    = 32'h0;
            finish_item(tx);
        end
    endtask
endclass

// ============================================================
// SEQ 7: Stress Burst — 20 random transactions
// ============================================================
class seq_stress extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_stress)
    function new(string name = "seq_stress"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== STRESS: 20 random TX on 0x00-0x3C (read/write mix) ===", UVM_LOW)

        repeat(20) begin
            tx = bus_transaction::type_id::create("tx");
            start_item(tx);
            assert(tx.randomize() with {
                addr inside {
                    32'h00, 32'h04, 32'h08, 32'h0C,
                    32'h10, 32'h14, 32'h18, 32'h1C,
                    32'h20, 32'h24, 32'h28, 32'h2C,
                    32'h30, 32'h34, 32'h38, 32'h3C
                };
                busUpgr == 0;
                {busRd, busRdX} dist {2'b10 := 50, 2'b01 := 50};
            });
            finish_item(tx);
        end
    endtask
endclass

// ============================================================
// basic_sequence — backward compatibility shim
// ============================================================
class basic_sequence extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(basic_sequence)
    function new(string name = "basic_sequence"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        repeat(10) begin
            tx = bus_transaction::type_id::create("tx");
            start_item(tx);
            assert(tx.randomize() with {
                addr inside {32'h0, 32'h4, 32'h8};
                busUpgr == 0;
                (busRd + busRdX) == 1;
            });
            finish_item(tx);
        end
    endtask
endclass

// ============================================================
// NEW SEQ 8: Exclusive-to-Modified (E→M)
// A cold read gives Exclusive. A subsequent write on the same
// address from the same core exercises the E→M path.
// Peer is I throughout so no supply and shared=0.
// Expected:
//   BusRdX: snoop_valid=1, supply_valid=0, shared=0
//   MOESI C0: I→E → M   ACE C0: I_ACE→UC→UD
// ============================================================
class seq_exclusive_to_modified extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_exclusive_to_modified)
    function new(string name = "seq_exclusive_to_modified"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== EXCLUSIVE TO MODIFIED: E->M ===", UVM_LOW)

        // C0 cold read addr 0x10 → E
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h10;
        finish_item(tx);

        // C0 writes 0x10 → E→M via BusRdX, peer C1 is I so no supply
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h10;
        finish_item(tx);
    endtask
endclass

// ============================================================
// NEW SEQ 9: Owned-to-Modified via BusRdX (O→M)
// C0 gets M. C1 reads, causing C0: M→O, C1: I→S.
// C0 then issues BusRdX to reclaim M.
// Validates MOESI O state and upgrade-from-Owned path.
// Expected:
//   BusRdX: snoop_valid=1, snoop_inval=1, supply_valid=0
//   MOESI C0: O→M   C1: S→I
//   ACE   C0: SD→UD  C1: SC→I_ACE
// ============================================================
class seq_owned_upgrade extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_owned_upgrade)
    function new(string name = "seq_owned_upgrade"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== OWNED UPGRADE: O->M via BusRdX ===", UVM_LOW)

        // C0 gets M on 0x14
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h14;
        finish_item(tx);

        // C1 reads 0x14 → C0 supplies (M→O), C1: I→S
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h14;
        finish_item(tx);

        // C0 upgrades O→M using BusRdX; invalidates C1's S copy
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h14;
        finish_item(tx);
    endtask
endclass

// ============================================================
// NEW SEQ 10: Core-1 Symmetric Upgrade (S→M from C1)
// Validates the BusRdX path is symmetric for both cores.
// C0 reads first (E), C1 reads (both→S), C1 upgrades S→M.
// Expected:
//   BusRdX from C1: snoop_valid=1, snoop_inval=1
//   MOESI C1: S→M   C0: S→I
//   ACE   C1: SC→UD  C0: SC→I_ACE
// ============================================================
class seq_c1_upgrade extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_c1_upgrade)
    function new(string name = "seq_c1_upgrade"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== C1 UPGRADE: S->M via BusRdX (core 1) ===", UVM_LOW)

        // C0 reads 0x18 → E
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h18;
        finish_item(tx);

        // C1 reads 0x18 → C0: E→S, C1: I→S (shared)
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h18;
        finish_item(tx);

        // C1 upgrades S→M; C0's S copy invalidated
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h18;
        finish_item(tx);
    endtask
endclass

// ============================================================
// NEW SEQ 11: Write-after-Read Hazard (WAR)
// Both cores hold S. Then C1 issues BusRdX, invalidating C0's
// S copy before C0 can upgrade. Tests hazard detection when a
// peer steals M from a shared line.
// Expected:
//   C1 BusRdX: snoop_valid=1, snoop_inval=1, shared=0
//   MOESI C0: S→I   C1: S→M (steal)
//   ACE   C0: SC→I_ACE   C1: SC→UD
// ============================================================
class seq_war_hazard extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_war_hazard)
    function new(string name = "seq_war_hazard"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== WAR HAZARD: peer steals M from shared ===", UVM_LOW)

        // Both cores read 0x1C → S
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h1C;
        finish_item(tx);

        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h1C;
        finish_item(tx);

        // C1 writes → C0's S copy invalidated (C0: S→I)
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h1C;
        finish_item(tx);
    endtask
endclass

// ============================================================
// NEW SEQ 12: Ownership Ping-Pong (M alternation)
// Alternates BusRdX between C0 and C1 six times on the same
// address. Each write evicts the previous owner from M to I.
// Validates rapid state machine cycling and ensures violation
// count stays at zero through many M→I transitions.
// ============================================================
class seq_ping_pong extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_ping_pong)
    function new(string name = "seq_ping_pong"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== PING-PONG: alternating M ownership (6 rounds) ===", UVM_LOW)

        repeat(6) begin
            // C0 grabs M
            tx = bus_transaction::type_id::create("tx");
            start_item(tx);
            tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
            tx.addr = 32'h20;
            finish_item(tx);

            // C1 steals M → C0 evicted to I
            tx = bus_transaction::type_id::create("tx");
            start_item(tx);
            tx.core_id = 1; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
            tx.addr = 32'h20;
            finish_item(tx);
        end
    endtask
endclass

// ============================================================
// NEW SEQ 13: Multi-Address Interleave
// Drives read→shared→write across 6 independent addresses to
// verify that per-address associative state tables in the
// scoreboard are isolated (no cross-address state corruption).
// ============================================================
class seq_multi_addr extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_multi_addr)
    function new(string name = "seq_multi_addr"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        logic [31:0] addrs[6] = '{32'h24, 32'h28, 32'h2C, 32'h30, 32'h34, 32'h38};
        `uvm_info("SEQ", "=== MULTI-ADDR: 6 independent addresses ===", UVM_LOW)

        // Phase 1: C0 cold reads all addresses → E
        foreach (addrs[i]) begin
            tx = bus_transaction::type_id::create("tx");
            start_item(tx);
            tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
            tx.addr = addrs[i];
            finish_item(tx);
        end

        // Phase 2: C1 reads all → forces shared state (both S)
        foreach (addrs[i]) begin
            tx = bus_transaction::type_id::create("tx");
            start_item(tx);
            tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
            tx.addr = addrs[i];
            finish_item(tx);
        end

        // Phase 3: alternating writes — even=C0 writes, odd=C1 writes
        foreach (addrs[i]) begin
            tx = bus_transaction::type_id::create("tx");
            start_item(tx);
            tx.core_id = (i % 2 == 0) ? 0 : 1;
            tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
            tx.addr = addrs[i];
            finish_item(tx);
        end
    endtask
endclass

// ============================================================
// NEW SEQ 14: ACE Threshold Boundary
// Fires exactly 10 BusRdX (at WRITE_HIGH boundary, no switch),
// then one more to trigger ACE mode, then C1 reads the line to
// verify ACE state (SC if shared / UC if exclusive) post-switch.
// Expected:
//   TX 1-10:  MOESI M / ACE UD  (pre-switch)
//   TX 11:    ACE mode activated for this line
//   TX 12:    C1 BusRd → ACE SC (supply from C0) or UC
// ============================================================
class seq_ace_boundary extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_ace_boundary)
    function new(string name = "seq_ace_boundary"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== ACE BOUNDARY: WRITE_HIGH edge then read ===", UVM_LOW)

        // 10 writes → reach WRITE_HIGH without crossing
        repeat(10) begin
            tx = bus_transaction::type_id::create("tx");
            start_item(tx);
            tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
            tx.addr    = 32'h3C;
            finish_item(tx);
        end

        // 11th write crosses threshold → ACE mode activated
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr    = 32'h3C;
        finish_item(tx);

        // C1 reads post-switch → observe ACE SC or UC state
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr    = 32'h3C;
        finish_item(tx);
    endtask
endclass

// ============================================================
// NEW SEQ 15: BusRdX-Heavy Directed Stress
// 30 transactions biased toward BusRdX to stress write/upgrade
// paths. Verifies no false violations accumulate
// when upgrade traffic dominates on a small address set.
// ============================================================
class seq_upgrade_stress extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_upgrade_stress)
    function new(string name = "seq_upgrade_stress"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== UPGRADE STRESS: BusRdX-heavy 30 TX ===", UVM_LOW)

        repeat(30) begin
            tx = bus_transaction::type_id::create("tx");
            start_item(tx);
            assert(tx.randomize() with {
                addr inside {32'h0, 32'h4, 32'h8};
                {busRd, busRdX} dist {2'b10 := 35, 2'b01 := 65};
                busUpgr == 0;
            });
            finish_item(tx);
        end
    endtask
endclass

// ============================================================
// NEW SEQ 16: Wide Address Space Stress
// 40 random transactions across 16 word-aligned addresses
// (0x00–0x3C). Exercises the scoreboard's associative maps
// at scale and validates no cross-line state pollution.
// ============================================================
class seq_wide_stress extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_wide_stress)
    function new(string name = "seq_wide_stress"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== WIDE STRESS: 40 TX across 16 addresses ===", UVM_LOW)

        repeat(40) begin
            tx = bus_transaction::type_id::create("tx");
            start_item(tx);
            assert(tx.randomize() with {
                addr inside {
                    32'h00, 32'h04, 32'h08, 32'h0C,
                    32'h10, 32'h14, 32'h18, 32'h1C,
                    32'h20, 32'h24, 32'h28, 32'h2C,
                    32'h30, 32'h34, 32'h38, 32'h3C
                };
                busUpgr == 0;
                {busRd, busRdX} dist {2'b10 := 50, 2'b01 := 50};
            });
            finish_item(tx);
        end
    endtask
endclass

// ============================================================
// SEQ 19: E→S Transition
// Core gets Exclusive, peer reads it (peer gets S, owner gets S)
// Tests transition E→S via peer BusRd snoop
// ============================================================
class seq_exclusive_to_shared extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_exclusive_to_shared)
    function new(string name = "seq_exclusive_to_shared"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== E->S: Exclusive to Shared ===", UVM_LOW)

        // C0 reads cold → E
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h10;
        finish_item(tx);

        // C1 reads same → C0 supplies (E→S), C1 gets S
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h10;
        finish_item(tx);
    endtask
endclass

// ============================================================
// SEQ 20: E→I via Snoop
// Core has Exclusive, peer invalidates it via BusRdX
// Tests E→I transition
// ============================================================
class seq_exclusive_invalidate extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_exclusive_invalidate)
    function new(string name = "seq_exclusive_invalidate"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== E->I: Exclusive to Invalid ===", UVM_LOW)

        // C0 reads cold → E
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h14;
        finish_item(tx);

        // C1 writes same → BusRdX invalidates C0's E
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h14;
        finish_item(tx);
    endtask
endclass

// ============================================================
// SEQ 21: O→S Transition
// Owner has data, peer reads again (both stay shared)
// Tests O→S OR O→O transition
// ============================================================
class seq_owned_shared_read extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_owned_shared_read)
    function new(string name = "seq_owned_shared_read"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== O->S/O: Owned remains owner or becomes shared ===", UVM_LOW)

        // C0 writes cold → M
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h18;
        finish_item(tx);

        // C1 reads → C0 transitions M→O (owner), C1 gets S
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h18;
        finish_item(tx);

        // C1 reads again → C0 supplies (O stays O), C1 gets S
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h18;
        finish_item(tx);
    endtask
endclass

// ============================================================
// SEQ 22: O→I via Invalidation
// Owner gets invalidated by peer upgrade
// Tests O→I transition
// ============================================================
class seq_owned_invalidate extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_owned_invalidate)
    function new(string name = "seq_owned_invalidate"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== O->I: Owned to Invalid via upgrade ===", UVM_LOW)

        // C0 writes → M
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h1C;
        finish_item(tx);

        // C1 reads → C0 M→O
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h1C;
        finish_item(tx);

        // C1 write upgrade (BusRdX) → C0 O→I
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h1C;
        finish_item(tx);
    endtask
endclass

// ============================================================
// SEQ 23: M→S Transition
// Core has Modified, peer upgrades and invalidates
// Tests M→S when peer steals it
// ============================================================
class seq_modified_to_shared extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_modified_to_shared)
    function new(string name = "seq_modified_to_shared"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== M->S: Modified becomes Shared ===", UVM_LOW)

        // C0 reads → S
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h20;
        finish_item(tx);

        // C1 reads → C1 gets S too
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h20;
        finish_item(tx);

        // C0 writes to M
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h20;
        finish_item(tx);

        // C1 writes → ownership transfer
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h20;
        finish_item(tx);
    endtask
endclass

// ============================================================
// SEQ 24: ACE State Space Coverage
// Specifically targets UC, SC, SD, UD transitions
// ============================================================
class seq_ace_state_coverage extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_ace_state_coverage)
    function new(string name = "seq_ace_state_coverage"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== ACE STATE COVERAGE: UC/SC/SD/UD transitions ===", UVM_LOW)

        // Addr 0x64: UC state
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h24;
        tx.shared = 0; // Force UC
        finish_item(tx);

        // Addr 0x68: SC state via shared read
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h28;
        finish_item(tx);

        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h28;
        finish_item(tx);

        // Addr 0x6C: UD state
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h2C;
        finish_item(tx);

        // Addr 0x70: SD state (shared data)
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h30;
        finish_item(tx);

        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h30;
        finish_item(tx);
    endtask
endclass

// ============================================================
// SEQ 25: Cross-Protocol MOESI↔ACE Consistency
// Validates that MOESI states correctly map to ACE states
// ============================================================
class seq_cross_protocol extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_cross_protocol)
    function new(string name = "seq_cross_protocol"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== CROSS-PROTOCOL: MOESI↔ACE mapping ===", UVM_LOW)

        // M↔UD
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h34;
        finish_item(tx);

        // E↔UC
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h38;
        tx.shared = 0;
        finish_item(tx);

        // S↔SC
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h3C;
        finish_item(tx);

        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h3C;
        finish_item(tx);

        // O↔SD (Owner supplies to shared reader)
        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0;
        tx.addr = 32'h0C;
        finish_item(tx);

        tx = bus_transaction::type_id::create("tx");
        start_item(tx);
        tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0;
        tx.addr = 32'h0C;
        finish_item(tx);
    endtask
endclass

// ============================================================
// SEQ 26: Rapid State Cycling
// Exercises multiple transitions in quick succession
// Improves transition coverage
// ============================================================
class seq_rapid_state_cycling extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_rapid_state_cycling)
    function new(string name = "seq_rapid_state_cycling"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== RAPID STATE CYCLING: Fast transitions ===", UVM_LOW)

        repeat(30) begin
            tx = bus_transaction::type_id::create("tx");
            start_item(tx);
            assert(tx.randomize() with {
                addr inside {32'h00, 32'h10, 32'h20, 32'h30};
                {busRd, busRdX} dist {2'b10 := 45, 2'b01 := 55};
                busUpgr == 0;
                core_id inside {0, 1};
            });
            finish_item(tx);
        end
    endtask
endclass

// ============================================================
// SEQ 27: Transition Closure (Directed)
// Deterministic sequence to close hard transition bins for
// MOESI/ACE coverage using only busRd/busRdX stimulus.
// ============================================================
class seq_transition_closure extends uvm_sequence #(bus_transaction);
    `uvm_object_utils(seq_transition_closure)
    function new(string name = "seq_transition_closure"); super.new(name); endfunction

    virtual task body();
        bus_transaction tx;
        `uvm_info("SEQ", "=== TRANSITION CLOSURE: directed bin-hitting sequence ===", UVM_LOW)

        // A=0x00: I->E, E->S, S->M, S->I
        tx = bus_transaction::type_id::create("tx");
        start_item(tx); tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0; tx.addr = 32'h00; finish_item(tx);
        tx = bus_transaction::type_id::create("tx");
        start_item(tx); tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0; tx.addr = 32'h00; finish_item(tx);
        tx = bus_transaction::type_id::create("tx");
        start_item(tx); tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0; tx.addr = 32'h00; finish_item(tx);

        // B=0x04: I->E, E->M
        tx = bus_transaction::type_id::create("tx");
        start_item(tx); tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0; tx.addr = 32'h04; finish_item(tx);
        tx = bus_transaction::type_id::create("tx");
        start_item(tx); tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0; tx.addr = 32'h04; finish_item(tx);

        // C=0x10: I->E, E->I
        tx = bus_transaction::type_id::create("tx");
        start_item(tx); tx.core_id = 0; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0; tx.addr = 32'h10; finish_item(tx);
        tx = bus_transaction::type_id::create("tx");
        start_item(tx); tx.core_id = 1; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0; tx.addr = 32'h10; finish_item(tx);

        // D=0x20: I->M, M->O, O->I
        tx = bus_transaction::type_id::create("tx");
        start_item(tx); tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0; tx.addr = 32'h20; finish_item(tx);
        tx = bus_transaction::type_id::create("tx");
        start_item(tx); tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0; tx.addr = 32'h20; finish_item(tx);
        tx = bus_transaction::type_id::create("tx");
        start_item(tx); tx.core_id = 1; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0; tx.addr = 32'h20; finish_item(tx);

        // E=0x30: I->M, M->O, O->M
        tx = bus_transaction::type_id::create("tx");
        start_item(tx); tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0; tx.addr = 32'h30; finish_item(tx);
        tx = bus_transaction::type_id::create("tx");
        start_item(tx); tx.core_id = 1; tx.busRd = 1; tx.busRdX = 0; tx.busUpgr = 0; tx.addr = 32'h30; finish_item(tx);
        tx = bus_transaction::type_id::create("tx");
        start_item(tx); tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0; tx.addr = 32'h30; finish_item(tx);

        // F=0x3C: I->M, M->I
        tx = bus_transaction::type_id::create("tx");
        start_item(tx); tx.core_id = 0; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0; tx.addr = 32'h3C; finish_item(tx);
        tx = bus_transaction::type_id::create("tx");
        start_item(tx); tx.core_id = 1; tx.busRd = 0; tx.busRdX = 1; tx.busUpgr = 0; tx.addr = 32'h3C; finish_item(tx);
    endtask
endclass