# Testing, speed, delivery

More: `library/godot/godot-testing-debug`, `godot-performance`, `godot-export-platforms`.

```
godot_console --headless --path . --import                                   # after new files or class_name
godot_console --headless --path . --fixed-fps 60 -s res://tests/bot.gd       # logic, faster than real time
godot_console --headless --path . --fixed-fps 60 -s res://addons/game_maker/test/run_tests.gd    # these tools
godot_console --headless --path . --fixed-fps 60 -s res://addons/game_maker/test/mover_test.gd
```
- One Godot at a time on a computer with 16 GB or less. Window tests: `--audio-driver Dummy --position 6000,6000`, never catch the mouse.
- Count `SCRIPT ERROR` lines; a run can say "all ok" above thousands of them.
- A bot for every hero that plays the way a person would. It finds frozen bosses and unfair fights that unit tests miss.
- Film every scene and open the sheet. Black, white, empty, facing away, text cut off: only pictures show it.
- Test with the real exe: full screen (`WINDOW_MODE_EXCLUSIVE_FULLSCREEN` on Windows), compressed textures, saves in their own folder.

## Speed
Limit first: 16.7 ms on the target computer, measured in the fullest place. Median 10 % under it, the slowest 1 % under it. Compare old and new in the same minute, other programs make the numbers jump threefold. Look for the largest cost, change one thing, measure again. Usual order: too many physics bodies, animation of far people, draw calls, shadows, big transparent things.

## Large jobs with helpers
Story, brief and fixed interfaces first. One worktree and own files per helper, one runner for heavy work, merge as soon as one is finished, and the lead looks at a picture sheet after each merge.

## Showing it
Say what changed in plain words, with a before and after picture. Name what is not checked. Ask one question at most: the one that decides the next step.
