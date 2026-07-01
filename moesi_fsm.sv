`timescale 1ns/1ps

module moesi_fsm
(
    input  logic clk,
    input  logic rst,

    input  logic [2:0] curr_state,

    // Processor requests
    input  logic PrRd,
    input  logic PrWr,

    // Snoop inputs
    input  logic BusRd,
    input  logic BusRdX,
    input  logic BusUpgr,

    // Shared signal (IMPORTANT)
    input  logic shared,

    // Outputs to bus
    output logic BusRd_o,
    output logic BusRdX_o,
    output logic BusUpgr_o,

    // Outputs to datapath
    output logic supply_valid,
    output logic invalidate,

    output logic [2:0] next_state
);

localparam I = 3'd0;
localparam S = 3'd1;
localparam E = 3'd2;
localparam O = 3'd3;
localparam M = 3'd4;

always_comb begin

    // Default values
    next_state   = curr_state;

    BusRd_o      = 0;
    BusRdX_o     = 0;
    BusUpgr_o    = 0;

    supply_valid = 0;
    invalidate   = 0;

    case(curr_state)

    // ================= I =================
    I: begin
        if (PrRd) begin
            BusRd_o = 1;
            next_state = (shared) ? S : E;  // IMPORTANT
        end
        else if (PrWr) begin
            BusRdX_o = 1;
            next_state = M;
        end
    end

    // ================= S =================
    S: begin
        if (PrWr) begin
            BusUpgr_o = 1;   // upgrade instead of BusRdX
            next_state = M;
        end
        else if (BusRdX || BusUpgr) begin
            invalidate = 1;
            next_state = I;
        end
    end

    // ================= E =================
    E: begin
        if (PrWr) begin
            next_state = M;  // silent upgrade
        end
        else if (BusRd) begin
            supply_valid = 1;
            next_state = S;
        end
        else if (BusRdX) begin
            invalidate = 1;
            next_state = I;
        end
    end

    // ================= O =================
    O: begin
        if (PrWr) begin
            BusUpgr_o = 1;
            next_state = M;
        end
        else if (BusRd) begin
            supply_valid = 1; // owner supplies data
        end
        else if (BusRdX) begin
            invalidate = 1;
            next_state = I;
        end
    end

    // ================= M =================
    M: begin
        if (BusRd) begin
            supply_valid = 1;
            next_state = O;  // key MOESI feature
        end
        else if (BusRdX) begin
            invalidate = 1;
            next_state = I;
        end
    end

    endcase
end

endmodule