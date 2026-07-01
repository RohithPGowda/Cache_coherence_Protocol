`ifndef SHARED_BUS_V
`define SHARED_BUS_V

`timescale 1ns/1ps

module shared_bus (
    input clk,
    input rst,

    // ================= CORE 0 =================
    input        c0_busRd,
    input        c0_busRdX,
    input        c0_busUpgr,
    input [31:0] c0_addr,

    input        c0_supply_valid,
    input [31:0] c0_supply_data,
    output reg   c0_grant,

    output reg [31:0] c0_bus_data,
    output reg        c0_bus_data_valid,
    output reg        c0_shared,

    output reg        c0_snoop_valid,
    output reg        c0_snoop_invalidate,
    output reg [31:0] c0_snoop_addr,

    // ================= CORE 1 =================
    input        c1_busRd,
    input        c1_busRdX,
    input        c1_busUpgr,
    input [31:0] c1_addr,

    input        c1_supply_valid,
    input [31:0] c1_supply_data,
    output reg   c1_grant,

    output reg [31:0] c1_bus_data,
    output reg        c1_bus_data_valid,
    output reg        c1_shared,

    output reg        c1_snoop_valid,
    output reg        c1_snoop_invalidate,
    output reg [31:0] c1_snoop_addr,

    // ================= L2 =================
    output reg        l2_read,
    output reg [31:0] l2_addr,
    input      [31:0] l2_rdata,
    input             l2_ready,

    // ================= DEBUG =================
    output reg [31:0] bus_transaction_count,
    output reg        bus_busy
);

    // ================= ARBITRATION =================
    reg turn;

    // ================= SUPPLY PENDING =================
    // Tracks whether we are waiting for the peer cache to supply data
    // before we fall back to L2
    reg        supply_pending;
    reg        supply_for_core; // 0 = waiting to give data to c0, 1 = c1
    reg [31:0] pending_addr;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            turn                  <= 0;
            bus_transaction_count <= 0;
            bus_busy              <= 0;
            supply_pending        <= 0;
            supply_for_core       <= 0;
            pending_addr          <= 0;

            c0_grant              <= 0;
            c1_grant              <= 0;
            c0_bus_data_valid     <= 0;
            c1_bus_data_valid     <= 0;
            c0_snoop_valid        <= 0;
            c1_snoop_valid        <= 0;
            c0_shared             <= 0;
            c1_shared             <= 0;
            l2_read               <= 0;
        end else begin

            // ===== Default deasserts each cycle =====
            c0_bus_data_valid <= 0;
            c1_bus_data_valid <= 0;
            c0_snoop_valid    <= 0;
            c1_snoop_valid    <= 0;
            c0_grant          <= 0;
            c1_grant          <= 0;
            l2_read           <= 0;
            bus_busy          <= 0;

            // ================= SUPPLY RESOLUTION =================
            // If last cycle we snooped a peer and they're supplying, use their data
            // This takes priority over issuing new transactions
            if (supply_pending) begin
                bus_busy <= 1;

                if (supply_for_core == 0 && c1_supply_valid) begin
                    // C1 supplying to C0
                    c0_bus_data       <= c1_supply_data;
                    c0_bus_data_valid <= 1;
                    c0_shared         <= 1; // peer had it → it's shared now
                    supply_pending    <= 0;
                    bus_transaction_count <= bus_transaction_count + 1;

                end else if (supply_for_core == 1 && c0_supply_valid) begin
                    // C0 supplying to C1
                    c1_bus_data       <= c0_supply_data;
                    c1_bus_data_valid <= 1;
                    c1_shared         <= 1;
                    supply_pending    <= 0;
                    bus_transaction_count <= bus_transaction_count + 1;

                end else begin
                    // Peer didn't supply (miss in peer cache) — go to L2
                    l2_read  <= 1;
                    l2_addr  <= pending_addr;

                    if (l2_ready) begin
                        if (supply_for_core == 0) begin
                            c0_bus_data       <= l2_rdata;
                            c0_bus_data_valid <= 1;
                            c0_shared         <= 0;
                        end else begin
                            c1_bus_data       <= l2_rdata;
                            c1_bus_data_valid <= 1;
                            c1_shared         <= 0;
                        end
                        supply_pending <= 0;
                        bus_transaction_count <= bus_transaction_count + 1;
                    end
                end

            // ================= NEW TRANSACTIONS =================
            end else begin

                if (turn == 0) begin

                    // ----- C0: BusUpgr (S→M or SC→SD upgrade) -----
                    if (c0_busUpgr) begin
                        bus_busy           <= 1;
                        c0_grant           <= 1;
                        // Snoop C1 with invalidate; no data needed from L2
                        c1_snoop_valid     <= 1;
                        c1_snoop_addr      <= c0_addr;
                        c1_snoop_invalidate<= 1;
                        // Complete immediately for requesting core
                        c0_bus_data_valid  <= 1;
                        c0_shared          <= 0;
                        bus_transaction_count <= bus_transaction_count + 1;

                    // ----- C0: BusRd or BusRdX -----
                    end else if (c0_busRd || c0_busRdX) begin
                        bus_busy           <= 1;
                        c0_grant           <= 1;
                        // Snoop C1 first
                        c1_snoop_valid     <= 1;
                        c1_snoop_addr      <= c0_addr;
                        c1_snoop_invalidate<= c0_busRdX;
                        // Arm supply-pending; next cycle resolve from C1 or L2
                        supply_pending     <= 1;
                        supply_for_core    <= 0;
                        pending_addr       <= c0_addr;
                    end

                end else begin

                    // ----- C1: BusUpgr -----
                    if (c1_busUpgr) begin
                        bus_busy           <= 1;
                        c1_grant           <= 1;
                        c0_snoop_valid     <= 1;
                        c0_snoop_addr      <= c1_addr;
                        c0_snoop_invalidate<= 1;
                        c1_bus_data_valid  <= 1;
                        c1_shared          <= 0;
                        bus_transaction_count <= bus_transaction_count + 1;

                    // ----- C1: BusRd or BusRdX -----
                    end else if (c1_busRd || c1_busRdX) begin
                        bus_busy           <= 1;
                        c1_grant           <= 1;
                        c0_snoop_valid     <= 1;
                        c0_snoop_addr      <= c1_addr;
                        c0_snoop_invalidate<= c1_busRdX;
                        supply_pending     <= 1;
                        supply_for_core    <= 1;
                        pending_addr       <= c1_addr;
                    end

                end

                turn <= ~turn;
            end
        end
    end

endmodule

`endif