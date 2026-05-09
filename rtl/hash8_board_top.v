//=============================================================================
// File        : hash8_board_top.v
// Project     : 8-bit Gate-Level Hash Engine (hash8)
// Board       : Digilent Basys 3 (xc7a35tcpg236-1)
//
// Description : SYNTHESIS TOP LEVEL.  Wraps the hash8_top core with all
//               Basys 3 board I/O:
//
//                 - reset polarity inversion and reset synchronisation
//                 - 20 ms button debouncing plus rising-edge detection
//                 - 64-bit input block assembly from the 16 slide switches
//                 - four-digit hexadecimal seven-segment display
//                 - two status LEDs
//
//               Board controls
//               --------------
//                 BTNC (centre)  reset      -- returns the FSM to S_IDLE
//                 BTNL (left)    start      -- runs one hash
//                 SW15..SW0      16-bit input value, SW15 is the MSB
//                 LD0            valid      -- digest ready
//                 LD1            busy       -- engine running
//                 7-segment      lower 16 bits of the digest, {h6,h7}
//
//               Button polarity: Basys 3 buttons read 1 while pressed, so the
//               active-low core reset is rst_n = ~btn_rst.
//
//               Why debouncing is essential
//               ---------------------------
//               A hash run takes 35 clocks (350 ns) but a mechanical button
//               bounces for 5-20 ms.  Undebounced, one press would launch
//               thousands of back-to-back runs.  The debouncer requires the
//               synchronised input to hold a new value for 2,000,000 clocks
//               (20 ms) before accepting it, and the edge detector then emits
//               exactly one single-cycle pulse per press.
//=============================================================================

`timescale 1ns / 1ps
`default_nettype none

module hash8_board_top #(
    // 20 ms at 100 MHz.  Override in simulation to keep run times short.
    parameter integer DEBOUNCE_CYCLES = 2000000
)(
    input  wire        clk,         // W5, 100 MHz oscillator
    input  wire        btn_rst,     // U18, BTNC -- press to reset
    input  wire        btn_start,   // W19, BTNL -- press to start a hash
    input  wire [15:0] i_data,      // SW15..SW0

    output wire [6:0]  seg,         // Seven-segment cathodes, active low
    output wire        dp,          // Decimal point, active low
    output wire [3:0]  an,          // Seven-segment anodes, active low
    output wire        led_valid,   // LD0
    output wire        led_busy     // LD1
);

    //-------------------------------------------------------------------------
    // Reset: invert the button, then synchronise the release edge.
    //
    // Asserted asynchronously so a press always takes effect immediately;
    // released synchronously so no flip-flop can come out of reset on a
    // different clock edge from its neighbours.
    //-------------------------------------------------------------------------
    wire rst_n_raw_w = ~btn_rst;

    reg  rst_meta_q, rst_sync_q;

    always @(posedge clk or negedge rst_n_raw_w) begin
        if (!rst_n_raw_w) begin
            rst_meta_q <= 1'b0;
            rst_sync_q <= 1'b0;
        end
        else begin
            rst_meta_q <= 1'b1;
            rst_sync_q <= rst_meta_q;
        end
    end

    wire rst_n_w = rst_sync_q;

    //-------------------------------------------------------------------------
    // Start button: two-stage synchroniser -> 20 ms debounce -> edge detect
    //-------------------------------------------------------------------------
    reg        btn_meta_q, btn_sync_q;
    reg        btn_stable_q, btn_stable_d_q;
    reg [20:0] debounce_q;

    always @(posedge clk or negedge rst_n_w) begin
        if (!rst_n_w) begin
            btn_meta_q   <= 1'b0;
            btn_sync_q   <= 1'b0;
            btn_stable_q <= 1'b0;
            debounce_q   <= 21'd0;
        end
        else begin
            // Metastability filter for the asynchronous button input.
            btn_meta_q <= btn_start;
            btn_sync_q <= btn_meta_q;

            if (btn_sync_q != btn_stable_q) begin
                // Input differs from the accepted value: time how long it holds.
                if (debounce_q == (DEBOUNCE_CYCLES - 1)) begin
                    btn_stable_q <= btn_sync_q;
                    debounce_q   <= 21'd0;
                end
                else begin
                    debounce_q <= debounce_q + 1'b1;
                end
            end
            else begin
                // Any glitch back to the accepted value restarts the window.
                debounce_q <= 21'd0;
            end
        end
    end

    // Rising-edge detector: exactly one pulse per completed press.
    always @(posedge clk or negedge rst_n_w) begin
        if (!rst_n_w) btn_stable_d_q <= 1'b0;
        else          btn_stable_d_q <= btn_stable_q;
    end

    wire start_pulse_w = btn_stable_q & ~btn_stable_d_q;

    //-------------------------------------------------------------------------
    // Input block assembly
    //
    // The 16 switches occupy the most significant 16 bits of the 64-bit block
    // and the remaining 48 bits are zero, so:
    //     W[0] = i_data[15:8], W[1] = i_data[7:0], W[2..7] = 0x00
    //-------------------------------------------------------------------------
    wire [63:0] block_w = {i_data, 48'h0000_0000_0000};

    //-------------------------------------------------------------------------
    // Hash engine core
    //-------------------------------------------------------------------------
    wire [63:0] hash_w;
    wire        valid_w;
    wire        busy_w;

    hash8_top u_hash8_top (
        .clk     (clk),
        .rst_n   (rst_n_w),
        .i_start (start_pulse_w),
        .i_block (block_w),
        .o_hash  (hash_w),
        .o_valid (valid_w),
        .o_busy  (busy_w)
    );

    //-------------------------------------------------------------------------
    // Display: lower 16 bits of the digest, i.e. {h6, h7}
    //-------------------------------------------------------------------------
    hash8_seg7 u_seg7 (
        .clk     (clk),
        .rst_n   (rst_n_w),
        .i_value (hash_w[15:0]),
        .i_valid (valid_w),
        .o_seg   (seg),
        .o_dp    (dp),
        .o_an    (an)
    );

    //-------------------------------------------------------------------------
    // Status LEDs
    //-------------------------------------------------------------------------
    assign led_valid = valid_w;
    assign led_busy  = busy_w;

endmodule

`default_nettype wire
