# Dyser modular package

This package keeps the existing one-file launch flow: run `Run_Fifth_Module.lua`.

## Upload to GitHub
Upload the entire `Dyser_Modular_Package` folder to the repository `Haralampos2009/DyserLib-Roblox` on the `main` branch, preserving the folder and file names exactly.
Then replace/run the fifth module using `Run_Fifth_Module.lua`.

## How it works
Each original module is split into ordered source parts. Its small loader downloads those parts and concatenates them **in their original order before compiling once**. This preserves the original Lua lexical scope, local variables, function relationships, and return statements; the parts are not independently executed.

## Part sizes

First:
- `First/First_Part_1.lua` — 2035 lines
- `First/First_Part_2.lua` — 1471 lines

Second:
- `Second/Second_Part_1.lua` — 1941 lines
- `Second/Second_Part_2.lua` — 1414 lines
- `Second/Second_Part_3.lua` — 1362 lines

Third:
- `Third/Third_Part_1.lua` — 1115 lines

Fourth:
- `Fourth/Fourth_Part_1.lua` — 1587 lines
- `Fourth/Fourth_Part_2.lua` — 2145 lines

## Important
- Do not rename parts or change their order in the loader.
- The original module logic is preserved except for the three internal module URLs, which now point to the modular loaders.
- The fifth file is the launch entry point. Its sample `Five` tab is unchanged from the supplied example.
- This package has not been live-tested in Roblox or published to GitHub from this environment. Upload it first, then test in your normal environment.
