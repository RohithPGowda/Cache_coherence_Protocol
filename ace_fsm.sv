`timescale 1ns/1ps

module ace_fsm
(
    input  logic [2:0] curr_state,

    input  logic PrRd,
    input  logic PrWr,

    input  logic BusRd,
    input  logic BusRdX,
    input  logic BusUpd,

    input  logic shared,   // IMPORTANT

    output logic BusRd_o,
    output logic BusRdX_o,
    output logic BusUpd_o,

    output logic supply_valid,
    output logic invalidate,

    output logic [2:0] next_state
);

localparam I  = 3'd0;
localparam SC = 3'd1;
localparam SD = 3'd2;
localparam UC = 3'd3;
localparam UD = 3'd4;

always_comb begin

    next_state   = curr_state;

    BusRd_o      = 0;
    BusRdX_o     = 0;
    BusUpd_o     = 0;

    supply_valid = 0;
    invalidate   = 0;

    case(curr_state)

    // ================= I =================
    I: begin
        if (PrRd) begin
            BusRd_o = 1;
            next_state = (shared) ? SC : UC; // key fix
        end
        else if (PrWr) begin
            BusRdX_o = 1;
            next_state = UD;
        end
    end

    // ================= SC =================
    SC: begin
        if (PrWr) begin
            BusUpd_o = 1;   // upgrade
            next_state = SD;
        end
        else if (BusRdX) begin
            invalidate = 1;
            next_state = I;
        end
    end

    // ================= SD =================
    SD: begin
        if (PrWr) begin
            next_state = UD;
        end
        else if (BusRd) begin
            supply_valid = 1;   // dirty shared supplies
        end
        else if (BusRdX) begin
            invalidate = 1;
            next_state = I;
        end
    end

    // ================= UC =================
    UC: begin
        if (PrWr) begin
            next_state = UD;  // silent
        end
        else if (BusRd) begin
            supply_valid = 1;
            next_state = SC;
        end
        else if (BusRdX) begin
            invalidate = 1;
            next_state = I;
        end
    end

    // ================= UD =================
    UD: begin
        if (BusRd) begin
            supply_valid = 1;
            next_state = SD;
        end
        else if (BusRdX) begin
            invalidate = 1;
            next_state = I;
        end
    end

    endcase
end

endmodule