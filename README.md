# Ultimate Assassin

Five on five foam-dart battle, made in Godot 4.8.

- `project/` is the game itself. Open `project/project.godot` in Godot.
- `updates/` is what installed copies download when they open. `latest.json` names the newest version.
  Don't move or delete `updates/base/`: updates are made by comparing against it.

To send out a change: `project/tools/publish.sh "What changed"`, test it, then push to `main`.
