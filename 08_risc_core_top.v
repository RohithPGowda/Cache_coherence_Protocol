`ifndef RISCV_CORE_TOP_V
`define RISCV_CORE_TOP_V
// ============================================================
// Module 8: Top-Level Single-Cycle RISC-V Core
// ============================================================
// Wires all modules together into a complete datapath.
//
// Datapath flow each cycle:
//  1. PC  → IMEM  → instruction
//  2. instruction → Decoder → fields
//  3. fields → Control Unit → control signals
//  4. fields → RegFile → rs1, rs2 values
//  5. rs1/rs2/imm → ALU → result
//  6. result → DMEM → read_data (if load)
//  7. result or read_data → RegFile write (if reg_write)
//  8. branch/jump logic → next PC
// ============================================================

`include "01_pc.v"
`include "02_imem.v"
`include "03_decoder.v"
`include "04_regfile.v"
`include "05_alu.v"
`include "06_control_unit.v"
`include "07_l1_cache.v"

module riscv_core (
    input wire clk,
    input wire rst,

    // ================= BUS INTERFACE =================
    output wire        busRd,
    output wire        busRdX,
    output wire        busUpgr,
    output wire [31:0] addr,

    output wire        supply_valid,
    output wire [31:0] supply_data,
    output wire [31:0] supply_addr,

    input  wire [31:0] bus_data,
    input  wire        bus_data_valid,
    input  wire        shared,

    // ================= SNOOP =================
    input  wire        snoop_valid,
    input  wire        snoop_invalidate,
    input  wire [31:0] snoop_addr,

    // ================= UVM OVERRIDE =================
    input  wire        uvm_drive_en,
    input  wire        uvm_mem_read,
    input  wire        uvm_mem_write,
    input  wire [31:0] uvm_addr,
    input  wire [31:0] uvm_wdata,
  
    // ================= DEBUG =================
    output wire        cache_ready_out
);

    // ================= PC =================
    wire [31:0] pc_out, next_pc, pc_plus4;
    wire pc_src;

    assign pc_plus4 = pc_out + 32'd4;

    // ================= INSTRUCTION =================
    wire [31:0] instr;

    // ================= DECODER =================
    wire [6:0]  opcode;
    wire [4:0]  rd, rs1, rs2;
    wire [2:0]  funct3;
    wire [6:0]  funct7;
    wire [31:0] imm_i, imm_s, imm_b, imm_u, imm_j;

    // ================= CONTROL =================
    wire reg_write, alu_src, mem_read, mem_write;
    wire mem_to_reg, branch, jump;
    wire [1:0] alu_op;

    // ================= REGFILE =================
    wire [31:0] read_data1, read_data2;
    wire [31:0] write_back_data;

    // ================= ALU =================
    wire [3:0] alu_ctrl;
    wire [31:0] alu_result;
    wire zero;

    wire [31:0] alu_b;

    // ================= MEMORY =================
    wire [31:0] mem_read_data;

    // ================= IMM SELECT =================
    wire [31:0] imm_sel;
    assign imm_sel = (opcode == 7'b0100011) ? imm_s :
                     (opcode == 7'b1101111) ? imm_j :
                     imm_i;

    assign alu_b = alu_src ? imm_sel : read_data2;

    // ================= BRANCH =================
    wire [31:0] branch_target = pc_out + imm_b;
    wire [31:0] jump_target   = (opcode == 7'b1100111) ?
                               (read_data1 + imm_i) & ~32'b1 :
                               pc_out + imm_j;

    wire branch_taken = branch & (
        (funct3 == 3'b000 &&  zero) ||
        (funct3 == 3'b001 && !zero)
    );

    assign pc_src  = branch_taken | jump;
    assign next_pc = jump ? jump_target : branch_target;

    // ================= WRITEBACK =================
    assign write_back_data = jump        ? pc_plus4 :
                             mem_to_reg  ? mem_read_data :
                             alu_result;

    // ================= ADDRESS TO BUS =================
    assign addr = alu_result;

    // =================================================
    // MODULES
    // =================================================

    pc u_pc (
        .clk(clk),
        .rst(rst),
        .pc_src(pc_src),
        .next_pc(next_pc),
        .cache_ready(cache_ready_out), // stall support
        .pc_out(pc_out)
    );

    imem u_imem (
        .pc(pc_out),
        .instr(instr)
    );

    decoder u_decoder (
        .instr(instr),
        .opcode(opcode),
        .rd(rd),
        .rs1(rs1),
        .rs2(rs2),
        .funct3(funct3),
        .funct7(funct7),
        .imm_i(imm_i),
        .imm_s(imm_s),
        .imm_b(imm_b),
        .imm_u(imm_u),
        .imm_j(imm_j)
    );

    control_unit u_ctrl (
        .opcode(opcode),
        .reg_write(reg_write),
        .alu_src(alu_src),
        .mem_read(mem_read),
        .mem_write(mem_write),
        .mem_to_reg(mem_to_reg),
        .branch(branch),
        .jump(jump),
        .alu_op(alu_op)
    );

    regfile u_regfile (
        .clk(clk),
        .reg_write(reg_write),
        .rs1(rs1),
        .rs2(rs2),
        .rd(rd),
        .write_data(write_back_data),
        .read_data1(read_data1),
        .read_data2(read_data2)
    );

    alu_control u_alu_ctrl (
        .alu_op(alu_op),
        .funct3(funct3),
        .funct7(funct7),
        .alu_ctrl(alu_ctrl)
    );

    alu u_alu (
        .a(read_data1),
        .b(alu_b),
        .alu_ctrl(alu_ctrl),
        .result(alu_result),
        .zero(zero)
    );
    // ================= UVM MUX =================
    wire        mem_read_mux;
    wire        mem_write_mux;
    wire [31:0] addr_mux;
    wire [31:0] wdata_mux;

    assign mem_read_mux  = uvm_drive_en ? uvm_mem_read  : mem_read;
    assign mem_write_mux = uvm_drive_en ? uvm_mem_write : mem_write;
    assign addr_mux      = uvm_drive_en ? uvm_addr      : alu_result;
    assign wdata_mux     = uvm_drive_en ? uvm_wdata     : read_data2;

    // ================= L1 CACHE =================
    l1_cache u_l1_cache (

        .clk(clk),
        .rst(rst),

        // core side (OVERRIDDEN)
        .mem_read(mem_read_mux),
        .mem_write(mem_write_mux),
        .addr(addr_mux),
        .write_data(wdata_mux),
        .read_data(mem_read_data),
        .cache_ready(cache_ready_out),

        // snoop
        .snoop_valid(snoop_valid),
        .snoop_invalidate(snoop_invalidate),
        .snoop_addr(snoop_addr),

        // bus request
        .busRd(busRd),
        .busRdX(busRdX),
        .busUpgr(busUpgr),

        // bus response
        .bus_data(bus_data),
        .bus_data_valid(bus_data_valid),
        .shared(shared),

        // supply
        .supply_valid(supply_valid),
        .supply_data(supply_data),
        .supply_addr(supply_addr)
    );
/*
    // ================= L1 CACHE =================
  l1_cache u_l1_cache (

        .clk(clk),
        .rst(rst),

        // core side
        .mem_read(mem_read),
        .mem_write(mem_write),
        .addr(alu_result),
        .write_data(read_data2),
        .read_data(mem_read_data),
        .cache_ready(cache_ready_out),

        // snoop
        .snoop_valid(snoop_valid),
        .snoop_invalidate(snoop_invalidate),
        .snoop_addr(snoop_addr),

        // bus request
        .busRd(busRd),
        .busRdX(busRdX),
        .busUpgr(busUpgr),

        // bus response
        .bus_data(bus_data),
        .bus_data_valid(bus_data_valid),
        .shared(shared),

        // supply
        .supply_valid(supply_valid),
        .supply_data(supply_data),
        .supply_addr(supply_addr)
    );
*/
endmodule
`endif