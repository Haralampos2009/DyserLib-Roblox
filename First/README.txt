DyserLib First module split

Upload these four Lua files into the existing GitHub folder:
DyserLib-Roblox/First/

Files:
- First.lua (loader)
- First_Part_1.lua
- First_Part_2.lua
- First_Part_3.lua

Keep the original "Moduls First D.lua" as a backup; it is not needed by this loader.

Run First.lua. It downloads all 3 parts, joins them into one source string,
then compiles/runs that combined source once so the original shared local scope
is preserved.

The loader currently points to:
https://raw.githubusercontent.com/Haralampos2009/DyserLib-Roblox/main/First/
