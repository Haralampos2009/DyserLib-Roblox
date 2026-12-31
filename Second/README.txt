DyserLib - Second module

Upload all five files in this folder to:
DyserLib-Roblox/Second/

Files:
- Second.lua             Loader. This is the file the Third module should load.
- Second_Part_1.lua      Source part 1
- Second_Part_2.lua      Source part 2
- Second_Part_3.lua      Source part 3

Do not run the part files individually. Second.lua downloads all three, joins
them with newline separators, compiles the combined source once, and returns
the original Second module result.

The source was updated to load the new First loader from:
First/First.lua

After uploading, update the Third module's Second-module URL to:
https://raw.githubusercontent.com/Haralampos2009/DyserLib-Roblox/main/Second/Second.lua
