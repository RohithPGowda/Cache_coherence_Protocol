// ============================================================
// Module 3: Instruction Decoder
// RISC-V Single-Cycle Core
// ============================================================
// Breaks the 32-bit instruction into named fields.
// RISC-V instruction formats:
//
//  R-type: [funct7|rs2|rs1|funct3|rd|opcode]
//  I-type: [imm[11:0]|rs1|funct3|rd|opcode]
//  S-type: [imm[11:5]|rs2|rs1|funct3|imm[4:0]|opcode]
//  B-type: [imm[12|10:5]|rs2|rs1|funct3|imm[4:1|11]|opcode]
//  U-type: [imm[31:12]|rd|opcode]
//  J-type: [imm[20|10:1|11|19:12]|rd|opcode]
// ============================================================

module decoder (
    input  wire [31:0] instr,      // Raw 32-bit instruction

    // Decoded fields
    output wire [6:0]  opcode,
    output wire [4:0]  rd,         // Destination register
    output wire [4:0]  rs1,        // Source register 1
    output wire [4:0]  rs2,        // Source register 2
    output wire [2:0]  funct3,
    output wire [6:0]  funct7,

    // Sign-extended immediates for each format
    output wire [31:0] imm_i,      // I-type immediate
    output wire [31:0] imm_s,      // S-type immediate
    output wire [31:0] imm_b,      // B-type immediate (branch offset)
    output wire [31:0] imm_u,      // U-type immediate
    output wire [31:0] imm_j       // J-type immediate (jump offset)
);

    // ---- Field extraction ----
    assign opcode = instr[6:0];
    assign rd     = instr[11:7];
    assign funct3 = instr[14:12];
    assign rs1    = instr[19:15];
    assign rs2    = instr[24:20];
    assign funct7 = instr[31:25];

    // ---- Immediate generation ----

    // I-type: bits [31:20], sign extended
    assign imm_i = {{20{instr[31]}}, instr[31:20]};

    // S-type: bits [31:25] and [11:7], sign extended
    assign imm_s = {{20{instr[31]}}, instr[31:25], instr[11:7]};

    // B-type: bits [31], [7], [30:25], [11:8], sign extended, LSB=0
    assign imm_b = {{19{instr[31]}}, instr[31], instr[7],
                    instr[30:25], instr[11:8], 1'b0};

    // U-type: bits [31:12], lower 12 bits = 0
    assign imm_u = {instr[31:12], 12'b0};

    // J-type: bits [31], [19:12], [20], [30:21], sign extended, LSB=0
    assign imm_j = {{11{instr[31]}}, instr[31], instr[19:12],
                    instr[20], instr[30:21], 1'b0};

endmodule
