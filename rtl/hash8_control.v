//=============================================================================
// File        : hash8_control.v
// Project     : 8-bit Gate-Level Hash Engine (hash8)
// Board       : Digilent Basys 3 (xc7a35tcpg236-1)
//
// Description : Six-state Moore FSM that sequences one complete hash run.
//
//                 Code  State        Active outputs        Transition
//                 3'd0  S_IDLE       --                    i_start -> S_INIT
//                 3'd5  S_INIT       o_init,     o_busy    -> S_LOAD
//                 3'd1  S_LOAD       o_load,     o_busy    -> S_COMPRESS
//                 3'd2  S_COMPRESS   o_compress, o_busy    round==31 -> S_FINALISE
//                 3'd3  S_FINALISE   o_finalise, o_busy    -> S_DONE
//                 3'd4  S_DONE       o_valid               i_start -> S_INIT
//
//               Why S_INIT exists
//               -----------------
//               Without a dedicated re-initialisation state, h0..h7 would
//               accumulate on top of the previous run's finalised values and
//               the same input would hash differently on every button press.
//               S_INIT reloads h0..h7 from the fixed constants before every
//               run, which is what makes the engine deterministic.  The
//               testbench proves this: vector 6 re-hashes vector 3's input
//               without an intervening reset and must produce an identical
//               digest.
//
//               A full run takes 35 clocks: 1 (INIT) + 1 (LOAD) +
//               32 (COMPRESS) + 1 (FINALISE), after which S_DONE is entered
//               and o_valid goes high -- 350 ns at 100 MHz.
//
//               Note on operators: o_round is an ordinary control-path
//               counter and uses a behavioural increment.  It is not part of
//               the hash datapath; every arithmetic and logic operation that
//               contributes to the digest lives in hash8_alu and
//               hash8_schedule and is built from gate primitives only.
//=============================================================================

`timescale 1ns / 1ps
`default_nettype none

(* KEEP_HIERARCHY = "yes" *)
module hash8_control (
    input  wire       clk,
    input  wire       rst_n,        // Asynchronous, active low
    input  wire       i_start,      // Single-cycle start pulse

    output wire       o_init,       // Reload h0..h7 from constants
    output wire       o_load,       // Copy h0..h7 into A..H, load schedule
    output wire       o_compress,   // Run one compression round this clock
    output wire       o_finalise,   // Accumulate A..H into h0..h7
    output wire       o_valid,      // Digest is ready and stable
    output wire       o_busy,       // Engine is running
    output wire [4:0] o_round       // Current round index, 0..31
);

    //-------------------------------------------------------------------------
    // State encoding (matches the report's Table 2 exactly)
    //-------------------------------------------------------------------------
    localparam [2:0] S_IDLE     = 3'd0;
    localparam [2:0] S_LOAD     = 3'd1;
    localparam [2:0] S_COMPRESS = 3'd2;
    localparam [2:0] S_FINALISE = 3'd3;
    localparam [2:0] S_DONE     = 3'd4;
    localparam [2:0] S_INIT     = 3'd5;

    localparam [4:0] LAST_ROUND = 5'd31;

    reg [2:0] state_q, state_d;
    reg [4:0] round_q;

    //-------------------------------------------------------------------------
    // State register
    //-------------------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) state_q <= S_IDLE;
        else        state_q <= state_d;
    end

    //-------------------------------------------------------------------------
    // Next-state logic
    //-------------------------------------------------------------------------
    always @(*) begin
        state_d = state_q;

        case (state_q)
            S_IDLE: begin
                if (i_start) state_d = S_INIT;
            end

            S_INIT: begin
                state_d = S_LOAD;
            end

            S_LOAD: begin
                state_d = S_COMPRESS;
            end

            S_COMPRESS: begin
                if (round_q == LAST_ROUND) state_d = S_FINALISE;
            end

            S_FINALISE: begin
                state_d = S_DONE;
            end

            S_DONE: begin
                // A new start pulse restarts immediately; no reset needed.
                if (i_start) state_d = S_INIT;
            end

            default: state_d = S_IDLE;
        endcase
    end

    //-------------------------------------------------------------------------
    // Round counter
    //
    // Held at zero in every state except S_COMPRESS, so the first compression
    // clock always presents round 0 to the ALU and the K ROM.  Thirty-two
    // compression clocks run in total (round_q = 0..31).
    //-------------------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)                    round_q <= 5'd0;
        else if (state_q != S_COMPRESS) round_q <= 5'd0;
        else                            round_q <= round_q + 1'b1;
    end

    //-------------------------------------------------------------------------
    // Moore outputs -- functions of the current state only
    //-------------------------------------------------------------------------
    assign o_init     = (state_q == S_INIT);
    assign o_load     = (state_q == S_LOAD);
    assign o_compress = (state_q == S_COMPRESS);
    assign o_finalise = (state_q == S_FINALISE);
    assign o_valid    = (state_q == S_DONE);

    assign o_busy     = (state_q == S_INIT)     ||
                        (state_q == S_LOAD)     ||
                        (state_q == S_COMPRESS) ||
                        (state_q == S_FINALISE);

    assign o_round    = round_q;

endmodule

`default_nettype wire
