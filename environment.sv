import uvm_pkg::*;
`include "uvm_macros.svh"

class bus_env extends uvm_env;

    `uvm_component_utils(bus_env)

    bus_agent      agent;
    bus_scoreboard sb;
    bus_coverage   cov;   // functional coverage collector

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        agent = bus_agent::type_id::create("agent", this);
        sb    = bus_scoreboard::type_id::create("sb",  this);
        cov   = bus_coverage::type_id::create("cov",  this);
    endfunction

    function void connect_phase(uvm_phase phase);
        // Scoreboard receives every transaction
        agent.mon.ap.connect(sb.imp);
        // Coverage collector taps the same stream
        agent.mon.ap.connect(cov.analysis_export);
    endfunction

endclass