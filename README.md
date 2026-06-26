# 8-bit Gate-Level Hash Engine on Artix-7 (Basys 3)

A SHA-256-inspired cryptographic hash engine with an 8-bit datapath, implemented
in **structural Verilog using only `and`, `or` and `not` gate primitives**. No
behavioural `+` or `^` operator appears anywhere in the hash datapath — every
addition is an explicit ripple-carry chain, every XOR is five gates per bit, and
every rotation is bare wire routing.

The design runs on a Digilent Basys 3 board: set a 16-bit value on the slide
switches, press a button, and read the digest as four hexadecimal digits on the
seven-segment display.

| | |
|---|---|
| **Target** | Xilinx Artix-7 `xc7a35tcpg236-1` (Digilent Basys 3) |
| **Toolchain** | Vivado 2023.1 |
| **Language** | Verilog-2001 |
| **Clock** | 100 MHz (single domain) |
| **Datapath** | 8-bit, 32 compression rounds |
| **Digest** | 64-bit; lower 16 bits shown on the display |
| **Latency** | 35 clocks (350 ns) per hash |
| **Synthesis top** | `hash8_board_top` |

---

## Table of Contents

- [How it works](#how-it-works)
- [Module hierarchy](#module-hierarchy)
- [Repository layout](#repository-layout)
- [Building](#building)
- [Simulating](#simulating)
- [Using the board](#using-the-board)
- [Pin assignment](#pin-assignment)
- [Verification](#verification)
- [Design notes](#design-notes)
- [Known deviations from the report](#known-deviations-from-the-report)
- [License](#license)
- [References](#references)

---

## How it works

The engine keeps SHA-256's structure — initialisation, message-schedule
expansion, a compression loop, and a finalisation accumulate — but scales every
word from 32 bits to 8 bits and every sum to mod 2⁸.

### Initial hash values

Truncated from the fractional parts of the square roots of the first eight
primes:

```
h0..h7 = 6A BB 3C A5 51 9B 05 68
```

### Round functions

For each round `i` where `0 ≤ i < 32`:

```
Σ₀(A)      = ROTR₁(A) ⊕ ROTR₂(A) ⊕ ROTR₃(A)
Σ₁(E)      = ROTR₁(E) ⊕ ROTR₃(E) ⊕ ROTR₅(E)
Ch(E,F,G)  = (E ∧ F) ⊕ (¬E ∧ G)
Maj(A,B,C) = (A ∧ B) ⊕ (A ∧ C) ⊕ (B ∧ C)

T₁ = H + Σ₁(E) + Ch(E,F,G) + Kᵢ + Wᵢ   (mod 256)
T₂ = Σ₀(A) + Maj(A,B,C)                (mod 256)
```

State update, one round per clock:

```
(A,B,C,D,E,F,G,H) ← (T₁+T₂, A, B, C, D+T₁, E, F, G)   (mod 256)
```

After 32 rounds:

```
hₖ ← hₖ + {A,B,C,D,E,F,G,H}ₖ   (mod 256),  k = 0..7
```

The 64-bit digest is `{h0,h1,h2,h3,h4,h5,h6,h7}` with `h0` in the most
significant byte.

### Message schedule

A 16-word sliding window. On load, `W[0..7]` take the eight input bytes and
`W[8..15]` are zeroed. Each compression clock consumes `W[0]`, shifts the window
down one place, and appends a freshly expanded word:

```
σ₀(x) = ROTR₁(x) ⊕ ROTR₄(x) ⊕ SHR₁(x)
σ₁(x) = ROTR₂(x) ⊕ ROTR₅(x) ⊕ SHR₂(x)

W_new = σ₁(W[14]) + W[9] + σ₀(W[1]) + W[0]   (mod 256)
```

### Round constants

`K[0..31]` are the most significant bytes of the first 32 SHA-256 round
constants (`K32[i] >> 24`): `42 71 B5 E9 39 59 92 AB D8 12 ...`

### Control FSM

Six Moore states. A complete run is 35 clocks.

```mermaid
stateDiagram-v2
    [*] --> S_IDLE
    S_IDLE --> S_INIT : i_start
    S_INIT --> S_LOAD : h0..h7 ← constants
    S_LOAD --> S_COMPRESS : A..H ← h0..h7, load W[]
    S_COMPRESS --> S_COMPRESS : round < 31
    S_COMPRESS --> S_FINALISE : round = 31
    S_FINALISE --> S_DONE : hk += {A..H}k
    S_DONE --> S_INIT : i_start
    S_DONE --> S_DONE : idle, o_valid = 1
```

| Code | State | Active outputs | Transition |
|---|---|---|---|
| `3'd0` | `S_IDLE` | — | `i_start` → `S_INIT` |
| `3'd5` | `S_INIT` | `o_init`, `o_busy` | → `S_LOAD` |
| `3'd1` | `S_LOAD` | `o_load`, `o_busy` | → `S_COMPRESS` |
| `3'd2` | `S_COMPRESS` | `o_compress`, `o_busy` | `round == 31` → `S_FINALISE` |
| `3'd3` | `S_FINALISE` | `o_finalise`, `o_busy` | → `S_DONE` |
| `3'd4` | `S_DONE` | `o_valid` | `i_start` → `S_INIT` |

**`S_INIT` is what makes the engine deterministic.** Without it, `h0..h7` would
accumulate on top of the previous run's finalised values and the same input
would hash differently on every press. Testbench vector 6 proves the point: it
re-hashes vector 3's input with no intervening reset and must return an
identical digest.

---

## Module hierarchy

```
hash8_board_top            synthesis top: debounce, reset sync, board I/O
├── hash8_top              core engine: h0..h7 and A..H register banks
│   ├── hash8_control      6-state FSM, round counter
│   ├── hash8_schedule     16-word sliding-window message schedule
│   ├── hash8_constants    32-entry K ROM
│   ├── hash8_alu          Σ₀, Σ₁, Ch, Maj, T₁, T₂ (combinational)
│   ├── hash8_adder  ×10   working-variable and finalisation adders
│   └── hash8_mod    ×10
└── hash8_seg7             4-digit hex display, 763 Hz refresh
```

Shared gate-level primitives, instantiated by `hash8_alu` and `hash8_schedule`:

| Module | Role | Gates |
|---|---|---|
| `hash8_xor` | 8-bit XOR from `(a ∧ ¬b) ∨ (¬a ∧ b)` | 5 per bit |
| `hash8_adder` | 8-bit ripple-carry full adder, 9-bit output | 10 per bit |
| `hash8_rotr` | Parameterised right-rotate, `SHIFT = 1..7` | **zero** — pure routing |
| `hash8_mod` | Mod-256: discard the carry bit | **zero** — pure routing |

Every module carries `(* KEEP_HIERARCHY = "yes" *)` and the build script sets
`FLATTEN_HIERARCHY none`, so the full structure survives synthesis and is
walkable in Vivado's schematic viewer.

### Why `hash8_adder` produces 9 bits

The adder emits `{carry, sum[7:0]}` and a separate `hash8_mod` instance drops
the carry. Splitting the two makes the modular reduction an explicit, visible
step rather than an implicit assignment-width truncation — which is exactly the
kind of silent bug that is hard to find in a hash datapath.

---

## Repository layout

```
.
├── rtl/                        11 synthesisable Verilog modules
│   ├── hash8_board_top.v       synthesis top level
│   ├── hash8_top.v             core engine (also the simulation top)
│   ├── hash8_control.v         6-state FSM
│   ├── hash8_schedule.v        message schedule
│   ├── hash8_constants.v       K ROM
│   ├── hash8_alu.v             compression round ALU
│   ├── hash8_seg7.v            seven-segment controller
│   ├── hash8_adder.v           gate-level ripple-carry adder
│   ├── hash8_xor.v             gate-level XOR
│   ├── hash8_rotr.v            parameterised rotate (routing only)
│   └── hash8_mod.v             mod-256 (routing only)
├── sim/
│   └── hash8_tb.v              self-checking testbench, 7 vectors
├── constraints/
│   └── hash8_top.xdc           Basys 3 pin and timing constraints
├── scripts/
│   ├── create_project.tcl      project + synth + impl + bitstream + reports
│   ├── run_sim.tcl             xsim regression run
│   ├── program_board.tcl       USB-JTAG programming
│   └── build.bat               Windows convenience wrapper
├── docs/
│   └── golden_model.py         Python reference model (generates expected digests)
├── project_files/              generated Vivado project (git-ignored)
└── reports/                    generated utilisation/timing reports (git-ignored)
```

---

## Building

Requires Vivado 2023.1 or newer with Artix-7 device support. The Basys 3 board
files are optional — the script falls back to building by part number.

**One command, full flow:**

```bash
vivado -mode batch -source scripts/create_project.tcl
```

On Windows, after sourcing `settings64.bat`:

```bash
scripts\build.bat
```

The script runs eight steps: create project → add RTL → add constraints → add
testbench → synthesis → implementation → bitstream → reports. It aborts with a
non-zero exit if any stage fails to reach 100%.

Output bitstream:

```
project_files/hash8.runs/impl_1/hash8_board_top.bit
```

Reports land in `reports/`: `utilization.rpt`, `timing_summary.rpt`, `drc.rpt`,
`clock_utilization.rpt`.

**Programming the board** (JP1 set to JTAG, USB connected, power on):

```bash
vivado -mode batch -source scripts/program_board.tcl
```

Or use Vivado's Hardware Manager: *Open Target → Program Device → select the
`.bit`*. Configuration is volatile and is lost at power-off.

---

## Simulating

```bash
vivado -mode batch -source scripts/run_sim.tcl
```

Or, with any other Verilog-2001 simulator:

```bash
iverilog -g2001 -o hash8.vvp rtl/*.v sim/hash8_tb.v && vvp hash8.vvp
```

The testbench is self-checking. It passes only if the console shows:

```
RESULT: ALL 9 CHECKS PASSED
```

Expected digests are not hand-written — they are generated by the independent
Python model:

```bash
python docs/golden_model.py
```

---

## Using the board

1. **Reset** — press and release **BTNC** (centre). The FSM returns to
   `S_IDLE`, the hash state reloads its constants, and the display shows
   `----`.
2. **Set the input** — flip **SW0–SW15** to any 16-bit value. SW15 is the MSB
   (leftmost); switch up = `1`.
3. **Start** — press and release **BTNL** (left). The debouncer waits 20 ms and
   emits exactly one pulse. **LD1** (busy) flashes for 350 ns; **LD0** (valid)
   then lights.
4. **Read the digest** — the display shows the lower 16 bits of the 64-bit
   digest as four hex digits.
5. **Repeat** — change the switches and press BTNL again. No reset is needed;
   `S_INIT` re-initialises every run.

The 16 switch bits occupy the **most significant** 16 bits of the 64-bit input
block, so `W[0] = SW[15:8]`, `W[1] = SW[7:0]`, and `W[2..7] = 0x00`.

### Expected display values

Produced by `docs/golden_model.py` — useful for checking a board bring-up:

| Switches | 64-bit digest | Display |
|---|---|---|
| `0x0000` | `0D39C6DF0597ECDF` | `ECDF` |
| `0x0001` | `3E70E7E83EEFBB28` | `BB28` |
| `0x0002` | `D8140BDAE7DF37FF` | `37FF` |
| `0xFFFF` | `C0BDC25F76F904D0` | `04D0` |

Flipping a single switch changes the display completely — the avalanche
property. Returning to `0x0000` must show `ECDF` again — the determinism
property.

---

## Pin assignment

All from the Basys 3 Reference Manual (Rev. B).

| Signal | Pin | Board component | Dir |
|---|---|---|---|
| `clk` | `W5` | 100 MHz oscillator | in |
| `btn_rst` | `U18` | BTNC (centre) — reset | in |
| `btn_start` | `W19` | BTNL (left) — start | in |
| `i_data[15:0]` | `R2 T1 U1 W2 R3 T2 T3 V2 W13 W14 V15 W15 W17 W16 V16 V17` | SW15…SW0 | in |
| `seg[6:0]` | `U7 V5 U5 V8 U8 W6 W7` | cathodes g…a | out |
| `dp` | `V7` | decimal point (off) | out |
| `an[3:0]` | `W4 V4 U4 U2` | digit anodes | out |
| `led_valid` | `U16` | LD0 — digest ready | out |
| `led_busy` | `E19` | LD1 — engine running | out |

Buttons read logic `1` while pressed, so the core's active-low reset is
`rst_n = ~btn_rst`. Segment cathodes and digit anodes are both active low.

Switch and button inputs carry `set_false_path` because they are asynchronous
and are captured by explicit synchronisers. Display and LED outputs are also
false-pathed — they drive human eyes at 763 Hz, not a timed interface.

---

## Verification

Two independent models cross-check the design:

1. **`docs/golden_model.py`** — an *algorithmic* implementation written
   straight from the equations above.
2. **The RTL** — a *structural* implementation built from gate primitives.

The testbench embeds the golden model's digests as expected values, so any
divergence between the two fails the run.

### Test vectors

| # | Input block | Label | Expected digest | Checks |
|---|---|---|---|---|
| 1 | `0000000000000000` | ZEROS | `0D39C6DF0597ECDF` | baseline |
| 2 | `FFFFFFFFFFFFFFFF` | ALL_ONES | `7F6B01A02FCA267C` | maximum input |
| 3 | `0102030405060708` | INCR_BYTES | `CD1EC78A33DF1162` | sequential bytes |
| 4 | `A55AA55AA55AA55A` | ALT_PATTERN | `242D8F228D83AF1A` | alternating bits |
| 5 | `4861736838626974` | Hash8bit | `3BEDCA318F2CFDE3` | ASCII `Hash8bit` |
| 6 | `0102030405060708` | INCR_BYTES_RPT | `CD1EC78A33DF1162` | **determinism** |
| 7 | `0102030405060709` | INCR_BYTES_CHG | `9F52F33254142D63` | **avalanche** |

Vector 6 runs with **no reset** after vector 5, which is precisely what exercises
`S_INIT`. Vector 7 differs from vector 3 by one input bit and produces a digest
differing in **28 of 64 bits**.

### Additional assertions

- `o_valid` and `o_busy` are never high simultaneously.
- Every run takes exactly 35 busy clocks.
- The engine is idle (`!valid && !busy`) after reset.
- A 50 µs watchdog aborts the run if `o_valid` never arrives.

### Verifying the round-0 trace by hand

For the all-zero block, round 0 computes:

```
Σ₀(6A) = 35 ⊕ 9A ⊕ 4D = E2      Ch(51,9B,05) = 11 ⊕ 04         = 15
Σ₁(51) = A8 ⊕ 2A ⊕ 8A = 08      Maj(6A,BB,3C) = 2A ⊕ 28 ⊕ 38   = 3A
T₁ = 68 + 08 + 15 + 42 + 00 = C7
T₂ = E2 + 3A = 1C  (mod 256)
→ (A..H) = (E3, 6A, BB, 3C, 6C, 51, 9B, 05)
```

Run `python docs/golden_model.py` and pass `trace=True` to `hash8()` to print
every round.

---

## Design notes

### Button debouncing is not optional

A hash run finishes in 350 ns. A mechanical button bounces for 5–20 ms — four
to five orders of magnitude longer. Undebounced, a single press would launch
thousands of back-to-back runs and the displayed digest would be whatever the
last bounce happened to produce.

`hash8_board_top` handles this in three stages:

1. **Two-flop synchroniser** — removes metastability from the asynchronous
   button input.
2. **20 ms stable-window filter** — a 21-bit counter that restarts on any
   change and only accepts a new level after 2,000,000 stable clocks.
3. **Rising-edge detector** — turns the debounced level into exactly one
   single-cycle pulse.

### Reset handling

`rst_n` is asserted asynchronously — a press takes effect immediately, whatever
the clock is doing — but released through a two-flop synchroniser, so no
flip-flop leaves reset on a different clock edge from its neighbours.

### Critical path

The longest combinational path is the T₁ chain: four `hash8_adder` instances in
series, each an 8-bit ripple carry, with a `hash8_mod` between them, feeding the
working-variable registers. At 8 bits wide, the ripple structure fits
comfortably in the 10 ns budget. If the datapath were widened, this is the first
thing to replace — a carry-lookahead or carry-select adder would be the natural
next step.

### Where behavioural operators *are* used

To be precise about the "gate-level" claim: the hash datapath — Σ₀, Σ₁, Ch, Maj,
T₁, T₂, the message-schedule expansion, the working-variable update and the
finalisation accumulate — contains **no** `+` or `^` operator. Every one of
those operations is an instance of `hash8_adder`, `hash8_xor`, `hash8_rotr` or
`hash8_mod`.

Three counters *do* use a behavioural `+ 1'b1`: the FSM round counter, the
button debounce counter, and the display refresh counter. None of them touches
the digest — they are control and timing housekeeping — and writing them as
gate chains would add noise without adding transparency.

---

## Known deviations from the report

Two items where this implementation and the written report differ.

**1. Round-1 hand-trace arithmetic (report §8.1).** The report gives
`T₂ = 5F` and `A = 80` after round 1. Recomputing from the report's own values:
`Σ₀(E3) = 75` and `Maj(E3,6A,BB) = EB`, so `T₂ = 75 + EB = 0x160 → 0x60`, and
`A = T₁ + T₂ = 21 + 60 = 0x81`. The report's round-0 trace is correct in every
detail and matches the RTL exactly; only this one round-1 subtraction slipped.
The implementation follows the stated equations.

**2. A `dp` port was added.** The report's pin table lists the seven segment
cathodes and the four anodes but not the decimal point. Left unconstrained, `dp`
floats. It is driven permanently off here and constrained to `V7`.

---

## License

Released under the MIT License. See [LICENSE](LICENSE).

---

## References

1. NIST (2015). *FIPS PUB 180-4: Secure Hash Standard (SHS)*.
   [doi:10.6028/NIST.FIPS.180-4](https://doi.org/10.6028/NIST.FIPS.180-4)
2. Digilent Inc. (2021). *Basys 3 FPGA Board Reference Manual*.
3. Xilinx Inc. (2023). *Vivado Design Suite User Guide: Synthesis (UG901)*.
4. Ciletti, M. D. (2011). *Advanced Digital Design with the Verilog HDL*, 2nd ed.
5. Chu, P. P. (2008). *FPGA Prototyping by Verilog Examples*. Wiley-Interscience.
6. Palnitkar, S. (2003). *Verilog HDL: A Guide to Digital Design and Synthesis*, 2nd ed.
