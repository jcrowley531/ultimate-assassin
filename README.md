# Ultimate Assassin

Five on five foam-dart battle, made in Godot 4.8.

- `project/` is the game itself. Open `project/project.godot` in Godot.
- `updates/` is what installed copies download when they open. `latest.json` names the newest version.
  Don't move or delete `updates/base/`: updates are made by comparing against it.

To send out a change: `project/tools/publish.sh "What changed"`, sign it with `tools/sign.py`, test it, then push to `main`.

Updates are signed. Games only install an update whose signature matches the public key in `project/scripts/signed_updates.gd`.
The private key is on the owner's computer, in Documents/Game Signing Key. It must never be put in this repository.
