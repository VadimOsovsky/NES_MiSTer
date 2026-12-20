## Maintaining this fork

This fork carries the Namco 163 mapper and audio changes in
`rtl/mappers/Namco.sv` on top of MiSTer-devel/NES_MiSTer.
The normal NES core handles all cartridges and FDS. The regression
suite and audio limitations are described in [tests/namco163](tests/namco163/README.md).

After cloning this fork, add the upstream remote once:

```sh
git remote add upstream https://github.com/MiSTer-devel/NES_MiSTer.git
```

Update from the project root with a clean working tree:

```sh
git switch master
git fetch upstream master
git merge upstream/master
pwsh -File tests/namco163/run.ps1
quartus_sh --flow compile NES
```

Review mapper conflicts, check the timing summary, and test both an
ordinary game and a mapper 19 game before pushing to origin/master.
The tested build uses Quartus Prime Lite 17.1 and Icarus Verilog 13.
Deploy `output_files/NES.rbf` as `_Console/NES_YYYYMMDD.rbf` using the
build date. Keep the MGL target at `_Console/NES`. The upstream release
binaries do not include this fork's changes. Check for newer stock
builds after running a MiSTer updater.
