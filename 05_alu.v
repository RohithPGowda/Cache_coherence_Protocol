// ============================================================
// Module 5A: ALU Control
// RISC-V Single-Cycle Core
// ============================================================
// Generates 4-bit ALU operation code from:
//   - alu_op  (2-bit, from main Control Unit)
//   - funct3  (3-bit, from instruction)
//   - funct7  (7-bit, from instruction, bit 5 used for SUB)
//
// alu_op encoding:
//   00 → ADD always (used for LW, SW, AUIPC)
//   01 → SUB always (used for BEQ, BNE comparison)
//   10 → use funct3/funct7 to decide (R-type, I-type)
// ============================================================

module alu_control (
    input  wire [1:0] alu_op,
    input  wire [2:0] funct3,
    input  wire [6:0] funct7,
    output reg  [3:0] alu_ctrl   // Operation sent to ALU
);

    // ALU operation encodings
    localparam ALU_ADD  = 4'b0000;
    localparam ALU_SUB  = 4'b0001;
    localparam ALU_AND  = 4'b0010;
    localparam ALU_OR   = 4'b0011;
    localparam ALU_XOR  = 4'b0100;
    localparam ALU_SLT  = 4'b0101;  // Set Less Than (signed)
    localparam ALU_SLTU = 4'b0110;  // Set Less Than (unsigned)
    localparam ALU_SLL  = 4'b0111;  // Shift Left Logical
    localparam ALU_SRL  = 4'b1000;  // Shift Right Logical
    localparam ALU_SRA  = 4'b1001;  // Shift Right Arithmetic

    always @(*) begin
        case (alu_op)
            2'b00: alu_ctrl = ALU_ADD;   // Load/Store: always ADD
            2'b01: alu_ctrl = ALU_SUB;   // Branch: always SUB for comparison

            2'b10: begin                 // R-type or I-type: decode funct3/funct7
                case (funct3)
                    3'b000: alu_ctrl = (funct7[5]) ? ALU_SUB : ALU_ADD; // ADD or SUB
                    3'b001: alu_ctrl = ALU_SLL;
                    3'b010: alu_ctrl = ALU_SLT;
                    3'b011: alu_ctrl = ALU_SLTU;
                    3'b100: alu_ctrl = ALU_XOR;
                    3'b101: alu_ctrl = (funct7[5]) ? ALU_SRA : ALU_SRL;
                    3'b110: alu_ctrl = ALU_OR;
                    3'b111: alu_ctrl = ALU_AND;
                    default: alu_ctrl = ALU_ADD;
                endcase
            end

            default: alu_ctrl = ALU_ADD;
        endcase
    end

endmodule


// ============================================================
// Module 5B: ALU
// RISC-V Single-Cycle Core
// ============================================================
// Performs arithmetic and logical operations.
// Inputs: two 32-bit operands + 4-bit operation code
// Outputs: 32-bit result + zero flag (used for branches)
// ============================================================

module alu (
    input  wire [31:0] a,          // Operand A (rs1 or PC)
    input  wire [31:0] b,          // Operand B (rs2 or immediate)
    input  wire [3:0]  alu_ctrl,   // Operation from ALU Control
    output reg  [31:0] result,     // ALU result
    output wire        zero        // 1 if result == 0 (for BEQ)
);

    assign zero = (result == 32'b0);

    always @(*) begin
        case (alu_ctrl)
            4'b0000: result = a + b;                          // ADD
            4'b0001: result = a - b;                          // SUB
            4'b0010: result = a & b;                          // AND
            4'b0011: result = a | b;                          // OR
            4'b0100: result = a ^ b;                          // XOR
            4'b0101: result = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0;  // SLT
            4'b0110: result = (a < b) ? 32'd1 : 32'd0;       // SLTU
            4'b0111: result = a << b[4:0];                    // SLL
            4'b1000: result = a >> b[4:0];                    // SRL
            4'b1001: result = $signed(a) >>> b[4:0];          // SRA
            default: result = 32'b0;
        endcase
    end

endmodule
