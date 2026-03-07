#!/usr/bin/env python3
"""
Golden reference model for the 8-bit gate-level hash engine (hash8).

This is a bit-exact software twin of the RTL in rtl/.  It implements the
algorithm exactly as specified in the project report:

    Sigma0(A) = ROTR1(A) ^ ROTR2(A) ^ ROTR3(A)
    Sigma1(E) = ROTR1(E) ^ ROTR3(E) ^ ROTR5(E)
    Ch(E,F,G) = (E & F) ^ (~E & G)
    Maj(A,B,C)= (A & B) ^ (A & C) ^ (B & C)
    T1        = H + Sigma1(E) + Ch(E,F,G) + K[i] + W[i]   (mod 256)
    T2        = Sigma0(A) + Maj(A,B,C)                    (mod 256)

    (A,B,C,D,E,F,G,H) <- (T1+T2, A, B, C, D+T1, E, F, G)  (mod 256)

    sigma0(x) = ROTR1(x) ^ ROTR4(x) ^ SHR1(x)
    sigma1(x) = ROTR2(x) ^ ROTR5(x) ^ SHR2(x)
    W_new     = sigma1(W[14]) + W[9] + sigma0(W[1]) + W[0] (mod 256)

Run it to regenerate the expected digests embedded in sim/hash8_tb.v:

    python docs/golden_model.py
"""

MASK = 0xFF

# Initial hash values h0..h7 (report section 5.1, equation 1).
H_INIT = [0x6A, 0xBB, 0x3C, 0xA5, 0x51, 0x9B, 0x05, 0x68]

# Round constants: the most significant byte of the first 32 SHA-256 K values.
K = [
    0x42, 0x71, 0xB5, 0xE9, 0x39, 0x59, 0x92, 0xAB,
    0xD8, 0x12, 0x24, 0x55, 0x72, 0x80, 0x9B, 0xC1,
    0xE4, 0xEF, 0x0F, 0x24, 0x2D, 0x4A, 0x5C, 0x76,
    0x98, 0xA8, 0xB0, 0xBF, 0xC6, 0xD5, 0x06, 0x14,
]

ROUNDS = 32


def rotr(x, n):
    """Rotate an 8-bit value right by n bits."""
    return ((x >> n) | (x << (8 - n))) & MASK


def shr(x, n):
    """Logical shift right of an 8-bit value."""
    return (x >> n) & MASK


def big_sigma0(a):
    return rotr(a, 1) ^ rotr(a, 2) ^ rotr(a, 3)


def big_sigma1(e):
    return rotr(e, 1) ^ rotr(e, 3) ^ rotr(e, 5)


def small_sigma0(x):
    return rotr(x, 1) ^ rotr(x, 4) ^ shr(x, 1)


def small_sigma1(x):
    return rotr(x, 2) ^ rotr(x, 5) ^ shr(x, 2)


def ch(e, f, g):
    return (e & f) ^ ((~e & MASK) & g)


def maj(a, b, c):
    return (a & b) ^ (a & c) ^ (b & c)


def schedule_next(w):
    """One sliding-window expansion step: returns the new W[15]."""
    return (small_sigma1(w[14]) + w[9] + small_sigma0(w[1]) + w[0]) & MASK


def hash8(block, trace=False):
    """Hash a 64-bit integer block, returning the 64-bit digest as an int."""
    # S_LOAD: W[0..7] from the input block (MSB first), W[8..15] zeroed.
    w = [(block >> (56 - 8 * i)) & MASK for i in range(8)] + [0] * 8

    # S_INIT / S_LOAD: working variables start from the fixed constants.
    h = list(H_INIT)
    a, b, c, d, e, f, g, hh = h

    for i in range(ROUNDS):
        s0 = big_sigma0(a)
        s1 = big_sigma1(e)
        ch_v = ch(e, f, g)
        maj_v = maj(a, b, c)
        t1 = (hh + s1 + ch_v + K[i] + w[0]) & MASK
        t2 = (s0 + maj_v) & MASK

        if trace:
            print(
                f"  round {i:2d}  K={K[i]:02X} W={w[0]:02X} "
                f"S0={s0:02X} S1={s1:02X} Ch={ch_v:02X} Maj={maj_v:02X} "
                f"T1={t1:02X} T2={t2:02X}"
            )

        a, b, c, d, e, f, g, hh = (
            (t1 + t2) & MASK, a, b, c, (d + t1) & MASK, e, f, g,
        )

        # The message schedule advances on the same clock edge.
        w = w[1:] + [schedule_next(w)]

        if trace:
            print(
                f"            A..H = {a:02X} {b:02X} {c:02X} {d:02X} "
                f"{e:02X} {f:02X} {g:02X} {hh:02X}"
            )

    # S_FINALISE
    var = [a, b, c, d, e, f, g, hh]
    h = [(h[k] + var[k]) & MASK for k in range(8)]

    digest = 0
    for byte in h:
        digest = (digest << 8) | byte
    return digest


TEST_VECTORS = [
    (0x0000000000000000, "ZEROS"),
    (0xFFFFFFFFFFFFFFFF, "ALL_ONES"),
    (0x0102030405060708, "INCR_BYTES"),
    (0xA55AA55AA55AA55A, "ALT_PATTERN"),
    (0x4861736838626974, "Hash8bit"),
    (0x0102030405060708, "INCR_BYTES_RPT"),
    (0x0102030405060709, "INCR_BYTES_CHG"),
]


def popcount(x):
    return bin(x).count("1")


def main():
    print("Round-0 trace for the all-zero block (report section 8.1):")
    hash8(0x0000000000000000, trace=False)

    print("\n64-bit digests for the testbench vectors")
    print("-" * 58)
    digests = []
    for block, label in TEST_VECTORS:
        d = hash8(block)
        digests.append(d)
        print(f"  {label:<16} in=0x{block:016X}  hash=0x{d:016X}")

    print("-" * 58)
    print(f"determinism (T3 == T6) : {digests[2] == digests[5]}")
    diff = popcount(digests[2] ^ digests[6])
    print(f"avalanche  (T3 vs T7)  : {diff}/64 bits differ")

    print("\nSeven-segment display value = lower 16 bits {h6,h7}:")
    for (block, label), d in zip(TEST_VECTORS, digests):
        print(f"  {label:<16} SW=0x{block >> 48:04X} -> display {d & 0xFFFF:04X}")

    print("\nVerilog localparam block for sim/hash8_tb.v:")
    for idx, ((block, label), d) in enumerate(zip(TEST_VECTORS, digests), start=1):
        print(f"    localparam [63:0] EXP{idx} = 64'h{d:016X}; // {label}")


if __name__ == "__main__":
    main()
