@echo off
rem The robot player rates every slot (tools/effort_sim.gd --pool). Resumes where it stopped.
cd /d "C:\Users\Makis\Desktop\Clang Gang\forge"
"C:\Users\Makis\Desktop\Godot\Godot_v4.7.1-stable_win64_console.exe" --headless --path . -s res://tools/effort_sim.gd -- --pool > "C:\Users\Makis\Desktop\Clang Gang\forge\tools\robot_pool.log" 2>&1
