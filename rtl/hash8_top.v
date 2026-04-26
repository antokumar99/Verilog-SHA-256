//=============================================================================
// File        : hash8_top.v
// Project     : 8-bit Gate-Level Hash Engine (hash8)
// Board       : Digilent Basys 3 (xc7a35tcpg236-1)
//
// Description : Core hash engine.  Instantiates the FSM controller, the
//               message schedule, the round-constant ROM and the compression
//               ALU, and holds the two register banks:
//
//                   hv_q[0..7]         the hash state h0..h7
//                   a_q .. h_q         the working variables A..H
//
//               Sequencing (driven by hash8_control):
//
//                 o_init      hv_q <- fixed initial constants
//                 o_load      A..H <- hv_q ; message schedule loads the block
//                 o_compress  one round per clock:
//                                 A <- T1 + T2   (mod 256)
//                                 B <- A,  C <- B,  D <- C
//                                 E <- D + T1    (mod 256)
//                                 F <- E,  G <- F,  H <- G
//                             the schedule window advances on the same edge
//                 o_finalise  hv_q[k] <- hv_q[k] + {A..H}[k]  (mod 256)
//
//               The 64-bit digest is {h0,h1,h2,h3,h4,h5,h6,h7}, h0 in the
//               most significant byte.
//
//               This module is the simulation top level.  For synthesis the
//               top level is hash8_board_top, which wraps this core with the
//               Basys 3 I/O, debouncing and the seven-segment driver.
//=============================================================================

`timescale 1ns / 1ps
`default_nettype none

(* KEEP_HIERARCHY = "yes" *)
module hash8_top (
    input  wire        clk,
    input  wire        rst_n,       // Asynchronous, active low
    input  wire        i_start,     // Single-cycle start pulse
    input  wire [63:0] i_block,     // 64-bit message block
    output wire [63:0] o_hash,      // 64-bit digest {h0..h7}
    output wire        o_valid,     // Digest ready
    output wire        o_busy       // Engine running
);

    //-------------------------------------------------------------------------
    // Initial hash values h0..h7
    // (fractional parts of the square roots of the first eight primes,
    //  truncated to the most significant byte)
    //-------------------------------------------------------------------------
    localparam [7:0] H0_INIT = 8'h6A;
    localparam [7:0] H1_INIT = 8'hBB;
    localparam [7:0] H2_INIT = 8'h3C;
    localparam [7:0] H3_INIT = 8'hA5;
    localparam [7:0] H4_INIT = 8'h51;
    localparam [7:0] H5_INIT = 8'h9B;
    localparam [7:0] H6_INIT = 8'h05;
    localparam [7:0] H7_INIT = 8'h68;

    //-------------------------------------------------------------------------
    // Control signals from the FSM
    //-------------------------------------------------------------------------
    wire       init_w;
    wire       load_w;
    wire       compress_w;
    wire       finalise_w;
    wire [4:0] round_w;

    hash8_control u_control (
        .clk        (clk),
        .rst_n      (rst_n),
        .i_start    (i_start),
        .o_init     (init_w),
        .o_load     (load_w),
        .o_compress (compress_w),
        .o_finalise (finalise_w),
        .o_valid    (o_valid),
        .o_busy     (o_busy),
        .o_round    (round_w)
    );

    //-------------------------------------------------------------------------
    // Register banks
    //-------------------------------------------------------------------------
    reg [7:0] hv_q [0:7];                               // hash state h0..h7
    reg [7:0] a_q, b_q, c_q, d_q, e_q, f_q, g_q, h_q;   // working variables

    //-------------------------------------------------------------------------
    // Round constant ROM
    //-------------------------------------------------------------------------
    wire [7:0] k_w;

    hash8_constants u_constants (
        .i_round (round_w),
        .o_k     (k_w)
    );

    //-------------------------------------------------------------------------
    // Message schedule
    //
    // The window advances on exactly the same clock edges on which the
    // working variables update, so round i consumes W[i].
    //-------------------------------------------------------------------------
    wire [7:0] w_w;

    hash8_schedule u_schedule (
        .clk       (clk),
        .rst_n     (rst_n),
        .i_load    (load_w),
        .i_advance (compress_w),
        .i_block   (i_block),
        .o_w       (w_w)
    );

    //-------------------------------------------------------------------------
    // Compression ALU (combinational)
    //-------------------------------------------------------------------------
    wire [7:0] t1_w, t2_w;

    hash8_alu u_alu (
        .i_a  (a_q),
        .i_b  (b_q),
        .i_c  (c_q),
        .i_e  (e_q),
        .i_f  (f_q),
        .i_g  (g_q),
        .i_h  (h_q),
        .i_k  (k_w),
        .i_w  (w_w),
        .o_t1 (t1_w),
        .o_t2 (t2_w)
    );

    //-------------------------------------------------------------------------
    // Working-variable update adders
    //   A_next = T1 + T2  (mod 256)
    //   E_next = D  + T1  (mod 256)
    //-------------------------------------------------------------------------
    wire [8:0] a_sum_w, e_sum_w;
    wire [7:0] a_next_w, e_next_w;

    hash8_adder u_add_a (.i_a(t1_w), .i_b(t2_w), .i_cin(1'b0), .o_sum(a_sum_w));
    hash8_mod   u_mod_a (.i_x(a_sum_w), .o_y(a_next_w));

    hash8_adder u_add_e (.i_a(d_q),  .i_b(t1_w), .i_cin(1'b0), .o_sum(e_sum_w));
    hash8_mod   u_mod_e (.i_x(e_sum_w), .o_y(e_next_w));

    //-------------------------------------------------------------------------
    // Finalisation adders: hv_q[k] + {A..H}[k]  (mod 256), eight in parallel
    //-------------------------------------------------------------------------
    wire [7:0] var_w   [0:7];
    wire [8:0] fin_sum_w [0:7];
    wire [7:0] fin_w   [0:7];

    assign var_w[0] = a_q;
    assign var_w[1] = b_q;
    assign var_w[2] = c_q;
    assign var_w[3] = d_q;
    assign var_w[4] = e_q;
    assign var_w[5] = f_q;
    assign var_w[6] = g_q;
    assign var_w[7] = h_q;

    genvar fi;
    generate
        for (fi = 0; fi < 8; fi = fi + 1) begin : g_finalise
            hash8_adder u_add_fin (
                .i_a   (hv_q[fi]),
                .i_b   (var_w[fi]),
                .i_cin (1'b0),
                .o_sum (fin_sum_w[fi])
            );
            hash8_mod u_mod_fin (
                .i_x (fin_sum_w[fi]),
                .o_y (fin_w[fi])
            );
        end
    endgenerate

    //-------------------------------------------------------------------------
    // Hash state register
    //-------------------------------------------------------------------------
    integer hi;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hv_q[0] <= H0_INIT;
            hv_q[1] <= H1_INIT;
            hv_q[2] <= H2_INIT;
            hv_q[3] <= H3_INIT;
            hv_q[4] <= H4_INIT;
            hv_q[5] <= H5_INIT;
            hv_q[6] <= H6_INIT;
            hv_q[7] <= H7_INIT;
        end
        else if (init_w) begin
            // Re-initialise before every run: this is what makes the engine
            // deterministic across repeated starts without a reset.
            hv_q[0] <= H0_INIT;
            hv_q[1] <= H1_INIT;
            hv_q[2] <= H2_INIT;
            hv_q[3] <= H3_INIT;
            hv_q[4] <= H4_INIT;
            hv_q[5] <= H5_INIT;
            hv_q[6] <= H6_INIT;
            hv_q[7] <= H7_INIT;
        end
        else if (finalise_w) begin
            for (hi = 0; hi < 8; hi = hi + 1)
                hv_q[hi] <= fin_w[hi];
        end
    end

    //-------------------------------------------------------------------------
    // Working-variable register
    //-------------------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            a_q <= 8'h00; b_q <= 8'h00; c_q <= 8'h00; d_q <= 8'h00;
            e_q <= 8'h00; f_q <= 8'h00; g_q <= 8'h00; h_q <= 8'h00;
        end
        else if (load_w) begin
            a_q <= hv_q[0]; b_q <= hv_q[1]; c_q <= hv_q[2]; d_q <= hv_q[3];
            e_q <= hv_q[4]; f_q <= hv_q[5]; g_q <= hv_q[6]; h_q <= hv_q[7];
        end
        else if (compress_w) begin
            a_q <= a_next_w;
            b_q <= a_q;
            c_q <= b_q;
            d_q <= c_q;
            e_q <= e_next_w;
            f_q <= e_q;
            g_q <= f_q;
            h_q <= g_q;
        end
    end

    //-------------------------------------------------------------------------
    // Digest output: h0 in the most significant byte
    //-------------------------------------------------------------------------
    assign o_hash = {hv_q[0], hv_q[1], hv_q[2], hv_q[3],
                     hv_q[4], hv_q[5], hv_q[6], hv_q[7]};

endmodule

`default_nettype wire
