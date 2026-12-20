# Namco 163 regression tests

Run `./tests/namco163/run.ps1` from PowerShell with Icarus Verilog and
`vvp` on PATH. The testbench has no ROM dependency. It instantiates
`MAPN163` and `namco163_mixed` with behavioral substitutes for the VHDL
save registers and the synchronous dual-port RAM.

The tests cover all eight CHR pattern banks, CHR ROM write protection,
CIRAM selection, the auto-incrementing audio port, phase wrap and reset,
one through eight voices, and preservation of RAM when sound is absent.
The save test restores a new state in the middle of a phase update.
Internal audio registers changed, so start with a cold boot for comparisons
with older builds.

The reference mix uses signed 4-bit wave samples centered at 8 and
approximates 256 DAC units per step before averaging with the APU. The
mix changes once per full round of active voices. This approximation
omits the original multiplexing tone. For a hardware check, compare
the title screen with expansion audio enabled and disabled using
identical volume settings. Check for clear tiles, sustained notes and
the balance between wavetable and APU voices.

These are module tests. Board timing and the entire audio path require
a full Quartus build and a separate hardware check.
