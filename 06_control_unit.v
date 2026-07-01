// ============================================================
// Module 6: Main Control Unit
// RISC-V Single-Cycle Core
// ============================================================
// Looks at the 7-bit opcode and generates all control signals
// that drive the datapath muxes, memory, and register file.
//
// RISC-V Opcodes (RV32I):
//   R-type  : 0110011
//   I-type  : 0010011 (arithmetic), 0000011 (load), 1100111 (JALR)
//   S-type  : 0100011
//   B-type  : 1100011
//   U-type  : 0110111 (LUI), 0010111 (AUIPC)
//   J-type  : 1101111 (JAL)
// ============================================================

module control_unit (
    input  wire [6:0] opcode,

    // Datapath control signals
    output reg        reg_write,   // Enable write to register file
    output reg        alu_src,     // 0=rs2, 1=immediate (ALU input B)
    output reg        mem_read,    // Enable data memory read
    output reg        mem_write,   // Enable data memory write
    output reg        mem_to_reg,  // 0=ALU result, 1=memory data → rd
    output reg        branch,      // Is this a branch instruction?
    output reg        jump,        // Is this a jump (JAL/JALR)?
    output reg [1:0]  alu_op       // Sent to ALU Control Unit
);

    // Opcode constants
    localparam R_TYPE  = 7'b0110011;
    localparam I_ARITH = 7'b0010011;
    localparam I_LOAD  = 7'b0000011;
    localparam I_JALR  = 7'b1100111;
    localparam S_TYPE  = 7'b0100011;
    localparam B_TYPE  = 7'b1100011;
    localparam U_LUI   = 7'b0110111;
    localparam U_AUIPC = 7'b0010111;
    localparam J_JAL   = 7'b1101111;

    always @(*) begin
        // Safe defaults — prevents latches
        reg_write  = 0;
        alu_src    = 0;
        mem_read   = 0;
        mem_write  = 0;
        mem_to_reg = 0;
        branch     = 0;
        jump       = 0;
        alu_op     = 2'b00;

        case (opcode)
            R_TYPE: begin
                reg_write  = 1;
                alu_src    = 0;    // Use rs2
                mem_to_reg = 0;    // ALU result to rd
                alu_op     = 2'b10;
            end

            I_ARITH: begin
                reg_write  = 1;
                alu_src    = 1;    // Use immediate
                mem_to_reg = 0;
                alu_op     = 2'b10;
            end

            I_LOAD: begin          // LW, LH, LB etc.
                reg_write  = 1;
                alu_src    = 1;    // Address = rs1 + imm
                mem_read   = 1;
                mem_to_reg = 1;    // Memory data → rd
                alu_op     = 2'b00; // ADD for address calc
            end

            S_TYPE: begin          // SW, SH, SB
                alu_src    = 1;    // Address = rs1 + imm_s
                mem_write  = 1;
                alu_op     = 2'b00;
            end

            B_TYPE: begin          // BEQ, BNE
                alu_src    = 0;    // Compare rs1, rs2
                branch     = 1;
                alu_op     = 2'b01; // SUB for comparison
            end

            J_JAL: begin
                reg_write  = 1;    // rd = PC+4 (return address)
                jump       = 1;
                mem_to_reg = 0;
            end

            I_JALR: begin
                reg_write  = 1;
                alu_src    = 1;
                jump       = 1;
                alu_op     = 2'b00;
            end

            U_LUI: begin
                reg_write  = 1;
                alu_src    = 1;    // imm_u → rd directly
                mem_to_reg = 0;
                alu_op     = 2'b00;
            end

            default: begin
                // NOP / unrecognised — all signals stay 0
            end
        endcase
    end

endmodule
