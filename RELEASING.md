# Releasing Medway Drive on GitHub

The game checks `https://github.com/<owner>/<repo>/releases/latest/download/latest.json` every time it
starts. If that file names a newer version, the start menu asks: "Update now" downloads the pack (with a bar, also while
playing), then "Restart now" or the next start uses it. The `-Notes` text is shown in that question: one or two sentences,
at most 420 letters.

## One-time setup

1. On github.com, click **+ → New repository**. Give it a name such as `medway-drive` and make it
   **Public**: the game downloads updates without signing in, so a private repository won't work.
   Tick **Add a README** so the repository isn't empty.

## Every release (including the first)

1. Build it, with your GitHub name and the repository name:

   ```powershell
   powershell -ExecutionPolicy Bypass -File tools\make-update.ps1 -Version 1.0.0 -Repo yourname/medway-drive -Notes "First release"
   ```

   Use a higher version number each time (1.0.1, 1.0.2, 1.1.0, ...).

2. On the repository page, click **Releases → Draft a new release**.
   - **Choose a tag:** type `v1.0.0` (the same version, with a `v` in front), then **Create new tag**.
   - **Title:** for example `Medway Drive 1.0.0`.
   - Drag in **all three files** from `build\update`:
     `MedwayDrive.exe`, `MedwayDrive-<version>.pck` and `latest.json`.
   - Leave **Set as the latest release** ticked, then click **Publish release**.

3. New players download `MedwayDrive.exe` from the release page. Existing players are asked
   the next time they start the game.

## Notes

- Keep `latest.json` and the `.pck` from the same build together in the same release. The game checks the
  pack's size and SHA-256 fingerprint before using it.
- An update pack can change the game's scripts, scenes and map data. A new Godot version or new
  `.exe` settings need players to download the new `.exe`.
- To stop update checks, set `url=""` in `update.cfg` and rebuild.
