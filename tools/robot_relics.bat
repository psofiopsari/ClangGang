@echo off
rem The robot player with relics and potions (tools/effort_sim.gd --relics, every 3rd slot). Resumes where it stopped.
cd /d "C:\Users\Makis\Desktop\Clang Gang\forge"
"C:\Users\Makis\Desktop\Godot\Godot_v4.7.1-stable_win64_console.exe" --headless --path . -s res://tools/effort_sim.gd -- --relics --every=3 > "C:\Users\Makis\Desktop\Clang Gang\forge\tools\robot_relics.log" 2>&1
