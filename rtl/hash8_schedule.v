//=============================================================================
// File        : hash8_schedule.v
// Project     : 8-bit Gate-Level Hash Engine (hash8)
// Board       : Digilent Basys 3 (xc7a35tcpg236-1)
//
// Description : 16-word sliding-window message schedule.
//
//               On i_load the window is filled from the 64-bit input block:
//                   W[0]..W[7]  = i_block[63:56] .. i_block[7:0]
//                   W[8]..W[15] = 0x00
//
//               On i_advance the window shifts one place towards index 0 and
//               a freshly expanded word is appended at W[15]:
//                   sigma0(x) = ROTR1(x) ^ ROTR4(x) ^ SHR1(x)
//                   sigma1(x) = ROTR2(x) ^ ROTR5(x) ^ SHR2(x)
//                   W_new     = sigma1(W[14]) + W[9] + sigma0(W[1]) + W[0]
//                                                                  (mod 256)
//
//               The word consumed by the current compression round is always
//               W[0], driven out combinationally on o_w.  Rounds 0..7 therefore
//               see the eight input bytes directly and rounds 8..31 see
//               expanded words.
//
//               SHR is pure wire routing (zero-fill from the left), exactly
//               like hash8_rotr but discarding the shifted-out bits instead of
//               wrapping them around.  No behavioural + or ^ operator is used.
//=============================================================================

`timescale 1ns / 1ps
`default_nettype none

(* KEEP_HIERARCHY = "yes" *)
module hash8_schedule (
    input  wire        clk,
    input  wire        rst_n,       // Asynchronous, active low
    input  wire        i_load,      // Load W[0..7] from i_block, zero W[8..15]
    input  wire        i_advance,   // Shift window and append expanded word
    input  wire [63:0] i_block,     // 64-bit input block
    output wire [7:0]  o_w          // W[0] -- word for the current round
);

    //-------------------------------------------------------------------------
    // Sliding window storage
    //-------------------------------------------------------------------------
    reg [7:0] w_q [0:15];

    assign o_w = w_q[0];

    //-------------------------------------------------------------------------
    // sigma0(W[1]) = ROTR1(W1) ^ ROTR4(W1) ^ SHR1(W1)
    //-------------------------------------------------------------------------
    wire [7:0] w1_w  = w_q[1];
    wire [7:0] w1_rotr1_w, w1_rotr4_w;
    wire [7:0] w1_shr1_w;
    wire [7:0] sigma0_p_w, sigma0_w;

    hash8_rotr #(.SHIFT(1)) u_rotr_w1a (.i_x(w1_w), .o_y(w1_rotr1_w));
    hash8_rotr #(.SHIFT(4)) u_rotr_w1b (.i_x(w1_w), .o_y(w1_rotr4_w));

    // SHR1: pure wire routing, zero-filled.
    assign w1_shr1_w = {1'b0, w1_w[7:1]};

    hash8_xor u_xor_sg0a (.i_a(w1_rotr1_w), .i_b(w1_rotr4_w), .o_y(sigma0_p_w));
    hash8_xor u_xor_sg0b (.i_a(sigma0_p_w), .i_b(w1_shr1_w),  .o_y(sigma0_w));

    //-------------------------------------------------------------------------
    // sigma1(W[14]) = ROTR2(W14) ^ ROTR5(W14) ^ SHR2(W14)
    //-------------------------------------------------------------------------
    wire [7:0] w14_w = w_q[14];
    wire [7:0] w14_rotr2_w, w14_rotr5_w;
    wire [7:0] w14_shr2_w;
    wire [7:0] sigma1_p_w, sigma1_w;

    hash8_rotr #(.SHIFT(2)) u_rotr_w14a (.i_x(w14_w), .o_y(w14_rotr2_w));
    hash8_rotr #(.SHIFT(5)) u_rotr_w14b (.i_x(w14_w), .o_y(w14_rotr5_w));

    // SHR2: pure wire routing, zero-filled.
    assign w14_shr2_w = {2'b00, w14_w[7:2]};

    hash8_xor u_xor_sg1a (.i_a(w14_rotr2_w), .i_b(w14_rotr5_w), .o_y(sigma1_p_w));
    hash8_xor u_xor_sg1b (.i_a(sigma1_p_w),  .i_b(w14_shr2_w),  .o_y(sigma1_w));

    //-------------------------------------------------------------------------
    // W_new = sigma1(W[14]) + W[9] + sigma0(W[1]) + W[0]   (mod 256)
    //-------------------------------------------------------------------------
    wire [8:0] sum1_w, sum2_w, sum3_w;
    wire [7:0] mod1_w, mod2_w;
    wire [7:0] w_new_w;

    hash8_adder u_add_w1 (.i_a(sigma1_w), .i_b(w_q[9]),  .i_cin(1'b0), .o_sum(sum1_w));
    hash8_mod   u_mod_w1 (.i_x(sum1_w),   .o_y(mod1_w));

    hash8_adder u_add_w2 (.i_a(mod1_w),   .i_b(sigma0_w), .i_cin(1'b0), .o_sum(sum2_w));
    hash8_mod   u_mod_w2 (.i_x(sum2_w),   .o_y(mod2_w));

    hash8_adder u_add_w3 (.i_a(mod2_w),   .i_b(w_q[0]),  .i_cin(1'b0), .o_sum(sum3_w));
    hash8_mod   u_mod_w3 (.i_x(sum3_w),   .o_y(w_new_w));

    //-------------------------------------------------------------------------
    // Window register
    //-------------------------------------------------------------------------
    integer idx;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (idx = 0; idx < 16; idx = idx + 1)
                w_q[idx] <= 8'h00;
        end
        else if (i_load) begin
            // Most significant byte of the block becomes W[0].
            w_q[0]  <= i_block[63:56];
            w_q[1]  <= i_block[55:48];
            w_q[2]  <= i_block[47:40];
            w_q[3]  <= i_block[39:32];
            w_q[4]  <= i_block[31:24];
            w_q[5]  <= i_block[23:16];
            w_q[6]  <= i_block[15:8];
            w_q[7]  <= i_block[7:0];
            for (idx = 8; idx < 16; idx = idx + 1)
                w_q[idx] <= 8'h00;
        end
        else if (i_advance) begin
            for (idx = 0; idx < 15; idx = idx + 1)
                w_q[idx] <= w_q[idx+1];
            w_q[15] <= w_new_w;
        end
    end

endmodule

`default_nettype wire
