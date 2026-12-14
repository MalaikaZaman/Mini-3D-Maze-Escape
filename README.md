Mini 3D Maze Escape — COAL Semester Project
A multi-level, timed maze escape game developed in 32-bit x86 Assembly using MASM32 and the Irvine32 library for the COAL Lab Semester Project (Fall 2026).
Game overview
The player explores three maze levels, collects a key, and reaches the exit before the countdown expires. The game provides a console-based pseudo-3D first-person view, a 2D minimap, keyboard controls, a timer, and a directional hint.
Features
- Three levels with different time limits (60, 40, and 30 seconds).
- Keyboard movement and turning using W/S/A/D.
- Key collection and locked-exit logic.
- Console pseudo-3D ray-style view and 2D maze minimap.
- Countdown timer, move counter, and level progression.
- Directional hint toggle using H.
- Main menu, help screen, timeout screen, and victory screen.
Controls
Key	Action
W	Move forward
S	Move backward
A	Turn left
D	Turn right
H	Toggle hint
Q	Return to main menu


Requirements
- Windows
- Visual Studio with MASM build customization / MASM32 configured
- 32-bit Win32/x86 target
- Irvine32 library, including its include and library paths
Build and run
1. Open the Visual Studio solution/project included in this repository.
2. Select Debug and Win32/x86 (not x64).
3. Confirm the Irvine32 include and library paths are configured on your machine.
4. Ensure MazeEscape.asm and MazeSupport.asm are included as MASM source files.
5. Keep MazeSupport.inc beside the .asm files; it is included by the assembly sources and should not be compiled separately.
6. Build the solution, then run the project.
The project must be built and tested in a local MASM32/Irvine32 environment. Repository contents alone do not guarantee that another computer has the same toolchain paths configured.
Repository contents
- MazeEscape.asm — main game and original gameplay flow.
- MazeSupport.asm — supplemental assembly routines and COAL language-feature examples.
- MazeSupport.inc — shared declarations, macros, structures, and procedure prototypes.
- Visual Studio solution/project files — include the .sln, .vcxproj, and related project configuration files used to build the game.
- Documentation/ — project report and relevant screenshots, when added.
Course
CEL324 — Computer Organization and Assembly Language Lab
Department of Computer Science, Bahria University, Islamabad
Fall 2026
Team
Add both members' names, enrollment numbers, and GitHub usernames here.
Notes
This is an academic project. Both team members should contribute through their own GitHub accounts and use meaningful, regular commits. Update this README with the final repository details, documentation, and demonstration links before submission.
