# Dotfiles

Personal configuration for an ARM64 macOS workstation and a headless NixOS
development VM, with Stow-managed application settings and a shared Tokyo Night
palette.

## Repository layout

- `.config/`: application configuration symlinked into `~/.config` with Stow.
- `nix/`: nix-darwin, NixOS, and Home Manager configuration, plus the VM
  bootstrap script.
- `scripts/`: the palette generator and its tests.
- `themes/`: the hand-maintained OKLCH palette and generated Rex theme.
- `.pi/`: Pi agent configuration, managed declaratively through Home Manager
  rather than Stow.

## Common commands

Run `just --list` to see all repository commands. Frequently used recipes:

| Command | Purpose |
| --- | --- |
| `just stow` | Symlink Stow-managed application configuration into `~/.config`. |
| `just check` | Check generated palette files, tests, formatting, JSON, and tracked secrets. |
| `just palette` | Regenerate the shared RGB palette and Rex theme. |
| `just rebuild` | Rebuild the Mac configuration; this is Mac-specific and requires `sudo`. |

Preview Stow changes before applying them:

```sh
stow --simulate --verbose --target "$HOME/.config" .config
```

Use the explicit VM rebuild command in the Nix documentation below rather than
`just rebuild`. The VM installation instructions include intentionally
destructive steps; read them fully before running the bootstrap script.

## macOS workstation and headless development VM

### Hosts and shared modules

- `darwinConfigurations.mac`: the existing ARM64 Mac, still named
  `omnx-mac`. Homebrew, GUI applications, fonts, Aerospace, Ghostty, SketchyBar,
  and macOS settings remain Mac-only.
- `nixosConfigurations.dev`: an ARM64 NixOS VM named `dev`, with user
  `asaloojee`, Nushell, Home Manager, Tailscale SSH, and Docker. No desktop
  environment, display server, or GUI applications are enabled. Rex runs on the
  Mac, not inside the VM.
- `nix/modules/shared.nix`: common Nix settings, Rust overlay, package imports,
  and Home Manager integration.
- `nix/modules/packages.nix`: shared CLI/development packages, grouped by purpose.
- `nix/modules/rust.nix`: shared nightly Rust toolchain, Cargo, Clippy, rustfmt,
  rust-src, rust-analyzer, and the `wasm32-unknown-unknown` target.
- `nix/home.nix` and `nix/home/*.nix`: shared terminal configuration, with the
  desktop programs enabled only on Darwin.
- `nix/hosts/dev-vm/default.nix`: VM identity, user, SSH policy, Docker,
  maintenance, and Linux-only packages.
- `nix/bootstrap-dev-vm.sh`: interactive, two-stage installer for an encrypted
  UTM guest.
- `nix/hosts/dev-vm/hardware-configuration.nix`: generated inside each guest and
  Git-ignored; absent from this public repository.

The Mac flake selector remains `#mac`; the root justfile's `rebuild` recipe
remains Mac-specific. For VM rebuilds, use the explicit `path:` command below:
the current Nushell `rebuild` alias uses a Git-backed reference that excludes the
ignored hardware file.

### Package review

All existing shared CLI packages have been retained. Explicit Node.js and
Python runtimes are new shared additions.

| Scope | Tools |
| --- | --- |
| Shared terminal/editor | Neovim, Pi coding agent, btop, fastfetch, fd, ripgrep, jless, jq, just, OpenSSH, Stow, tree, Superfile |
| Shared Home Manager tools | Nushell, Git + Git LFS, Jujutsu, bat, eza, fzf, zoxide, direnv + nix-direnv |
| Shared version control/secrets/containers | GitHub CLI, git-filter-repo, gitleaks, Doppler, GnuPG, YubiKey Manager, lazydocker |
| Shared languages/package managers | Go, Node.js, pnpm, Python 3, uv, PHP Composer, nightly Rust toolchain |
| Shared formatting/linting/parsing | Alejandra, ast-grep, oxfmt, oxlint, Prettier, Ruff, StyLua, tree-sitter |
| Shared specialist CLIs | Shopify CLI, Potrace |
| Shared language servers | Astro, Docker Compose, Dockerfile, Emmet, Lua, Nix (nil), Svelte, Python (ty), TypeScript, Vue, VS Code HTML/CSS/JSON/ESLint, vtsls, YAML |
| VM-only additions | GCC, GNU Make, CMake, pkg-config, Hunk, tmux |
| VM services | Docker Engine (including its CLI), Tailscale + Tailscale SSH, QEMU guest agent |

#### Gaps and review decisions

- **Vite Plus (`vp`)**: currently a Homebrew package on the Mac, absent from
  the pinned nixpkgs input. Not installed on the VM yet; decide how to manage
  its Linux distribution before depending on `vp`.
- Hunk stays Homebrew-managed on macOS and is Nix-managed on Linux.
- YubiKey Manager is retained, but physical token access needs UTM USB
  passthrough and potentially additional smart-card configuration.
- Docker group membership is effectively root access. This is intended as a
  personal development VM, not a multi-user server.
- No database servers or additional language runtimes have been added
  automatically.
- Pi credentials, SSH private keys, cloud credentials, and mutable npm-installed
  agent packages are not copied from the Mac. Configure them separately.

### Recreate the encrypted UTM VM

The two-stage bootstrap follows the manually verified installation: first a small
bootable NixOS base, then the personal flake. It is intentionally specific to
ARM64 NixOS, user `asaloojee`, checkout `~/dotfiles`, and initial
`system.stateVersion = "26.05"`. It is not an unattended or general-purpose installer.

#### 1. Create the VM (on the Mac)

In UTM, choose **Virtualize → Linux**, using the QEMU backend (leave **Use Apple
Virtualization** off). Select a NixOS **26.05 minimal aarch64** ISO.

- 4 CPU cores, 8192 MiB RAM, 128 GiB VirtIO disk.
- UEFI boot; boot from ISO, not a direct kernel image.
- Shared Network; no bridged adapter or SSH port forwarding required.
- Add a **serial console** and keep it attached for boot and disk unlocking.
  The graphical display may say “Display output is not active”; use serial.
- No shared directories, desktop, camera, sound, or USB passthrough required.

The tested manual installation used UTM 5.0.8 on Apple Silicon. The guest disk
contains an unencrypted 1 GiB EFI partition and a LUKS2-encrypted ext4 root.
There is no disk swap. **Every cold boot/reboot requires entering the LUKS
passphrase in UTM before Tailscale becomes available.** Loss of the passphrase
means loss of access to the encrypted data; keep it in a password manager.
Guest encryption does not protect a running/unlocked VM or its saved memory.

#### 2. Bootstrap the disk (inside the live ISO)

Use the UTM console. Inspect architecture, connectivity, and the actual disk:

```sh
uname -m
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS
curl -I https://github.com
```

Fetch the latest pushed script from `main` to a file and inspect it;
**do not pipe a download into a root shell**:

```sh
curl --fail --show-error --location \
  https://raw.githubusercontent.com/asaloojee/dotfiles/main/nix/bootstrap-dev-vm.sh \
  --output /tmp/bootstrap-dev-vm.sh
less /tmp/bootstrap-dev-vm.sh
```

For repeatable use, replace `main` in the GitHub URL with a reviewed commit SHA,
and check out that same SHA before running the configure stage. Git availability
is not required in the live ISO; it is included in the installed base.

**Destructive command — only inside the guest, after verifying the disk:**

```sh
sudo bash /tmp/bootstrap-dev-vm.sh install /dev/vda
```

The script refuses mounted disks/active swap, requires typing the exact erase
confirmation, then partitions and formats the selected disk. It prompts for the
LUKS passphrase, installs the base, and prompts for the local login/sudo password.
These are separate credentials. No secrets are stored in the script or repository.

When it finishes, inspect the result, run `sudo poweroff`, eject **only the ISO**
in UTM, and boot again. Unlock via serial console and log in as `asaloojee`.

If a step fails, stop and inspect it. The install stage is **not resumable by
rerunning it**: it deliberately refuses mounted disks. Do not reformat to fix an
installation error. If filesystems remain mounted, correct the issue and rerun
`sudo nixos-install --no-root-passwd`, then set the account password with:

```sh
sudo nixos-enter --root /mnt -c 'passwd asaloojee'
```

Do not shut down before setting that password. For recovery after a reboot, boot
the ISO and unlock/mount the existing filesystems without formatting:

```sh
sudo cryptsetup open /dev/vda2 cryptroot
sudo mount /dev/mapper/cryptroot /mnt
sudo mkdir -p /mnt/boot
sudo mount /dev/vda1 /mnt/boot
```

Recheck device names first. If `cryptroot` is already open or filesystems are
already mounted, don't repeat those operations. Never repeat `luksFormat` or
`mkfs` as a recovery step.

#### 3. Apply the personal flake (inside the installed VM)

First verify `findmnt /`, `findmnt /boot`, `sudo cryptsetup status cryptroot`,
and HTTPS connectivity. Then, as the normal user:

```sh
git clone https://github.com/asaloojee/dotfiles.git ~/dotfiles
bash ~/dotfiles/nix/bootstrap-dev-vm.sh configure
```

Use a reviewed revision containing the bootstrap changes. If `~/dotfiles`
already exists, skip cloning and review/update it yourself: the script never
pulls, resets, or changes remotes. It can also clone when run from a separately
downloaded script and no checkout exists.

The configure stage:

1. Checks the initial installed `system.stateVersion` is `26.05`.
2. Copies `/etc/nixos/hardware-configuration.nix` into the flake, asking before
   replacing a different copy. The file is Git-ignored and stays on the guest.
3. Evaluates the complete configuration, then asks before building/activating it.
4. Starts interactive Tailscale enrollment. Open its URL in your Mac browser.

It does not update `flake.lock`, stage files, transfer private keys, or change
Tailscale policy. Review the package list before approving activation; Docker
group membership grants effectively root-level access.

The whole-repository `path:` reference is important: it includes the ignored
hardware file **and** the shared Neovim palette outside `nix/`. Do not use
`path:~/dotfiles/nix` or work around missing source files with `--impure`.

**Public-repository hygiene:** never commit passwords, private keys, Tailscale
auth keys/state, or cloud/agent credentials. Disk UUIDs aren't passwords, but
hardware files are machine-local and deliberately excluded. Ignored files are
not a security boundary: the `path:` source can include them in the Nix store,
which is locally readable. Keep secrets outside the checkout and Nix expressions.

#### 4. Connect from Rex and verify persistence

In your personal tailnet's admin console:

- Enable MagicDNS and ensure the Mac uses Tailscale DNS.
- Approve the guest if required; check whether its assigned name is `dev` or
  has a collision suffix.
- Allow both network access on TCP 22 **and** Tailscale SSH as `asaloojee`.
  These are separate policy rules; root SSH access is not required.

From a local Rex pane on the Mac:

```sh
ssh asaloojee@dev
```

Use the full MagicDNS name or `tailscale ip -4` address if short-name resolution
fails. No conventional sshd, authorized key, or UTM port forwarding is required.
Tailscale handles authentication; the local password remains necessary for sudo.

In the remote session:

```sh
whoami
hostname
echo "$SHELL"
sudo -v
systemctl --failed
systemctl is-active tailscaled docker
docker run --rm hello-world
```

Then run `sudo reboot`, unlock the disk in UTM's serial console, reconnect from
Rex, and repeat the service checks and `findmnt /`. This encrypted boot → flake
activation → Tailscale SSH → Docker → reboot/reconnect path was manually verified.
The bootstrap script also passed this sequence in a separate fresh VM at commit
`e8f4b032a9f48da37fbecefd7318e03a661fcdb2`. Pushing script changes to GitHub
does not rerun or update any existing VM.

#### 5. Optional editor setup

Preview the Stow-managed editor links before applying them:

```sh
cd ~/dotfiles
stow --simulate --verbose --target "$HOME/.config" .config
stow --target "$HOME/.config" .config
```

Home Manager already manages terminal tools and Pi configuration links; its live
links expect `~/dotfiles`. The Stow directory also includes Mac-only configuration,
but corresponding applications are not installed or started on Linux. Neovim
plugins, mutable agent packages, and credentials need their own first-run setup.
The bootstrap deliberately does not adopt or overwrite existing editor files.

### Subsequent rebuilds (user-run)

```sh
# On the Mac (unchanged):
sudo -i darwin-rebuild switch --flake ~/dotfiles/nix#mac

# In the VM (includes the ignored hardware file and shared palette):
sudo nixos-rebuild switch --no-write-lock-file \
  --flake "path:$HOME/dotfiles?dir=nix#dev"
```

Use the explicit VM command rather than the current Nushell `rebuild` alias.
Keep `system.stateVersion` at its initial value when updating inputs. A newer
NixOS package version does not require changing this compatibility baseline.

Keep the local password and UTM serial console as recovery paths if Tailscale,
DNS, enrollment, or policy prevents SSH.

References: [UTM](https://docs.getutm.app/),
[Tailscale SSH](https://tailscale.com/kb/1193/tailscale-ssh), and
[MagicDNS](https://tailscale.com/kb/1081/magicdns).

## Tokyo Night Night: shared OKLCH palette

Edit **`themes/tokyonight-night.oklch.json`**, then run `just palette` from the
repo root. This is the only hand-maintained color palette for Rex, Nushell, and
Neovim. `@name` / `@nested.name` aliases share colors rather than duplicating
values.

The baseline is [Tokyo Night Night](https://github.com/folke/tokyonight.nvim),
version 4.14.1, at the revision recorded in the source file. Its full resolved
palette is captured, including diff/git backgrounds and bright terminal colors.
The existing Neovim `normal` sidebar/float backgrounds are preserved. OKLCH L/C
retain six decimal places so conversion reproduces every original 8-bit RGB
color exactly. This is a faithful conversion, not a palette redesign.

### Generated outputs

- `.config/nvim/tokyonight-night.json`: shared RGB palette. Neovim reads it at
  theme load; `nix/home/nushell.nix` reads the same file during Nix evaluation.
- `themes/generated/Tokyo Night Night OKLCH`: Ghostty-format theme for Rex,
  including ANSI slots 0–15, background, foreground, cursor, and selection.
  Slots 16–255 retain the standard terminal defaults.

Keep generated files in version control. Do not edit them directly. Generation
uses Python's standard library (Python 3.10+), with no packages to install.
Out-of-sRGB colors are gamut-mapped by reducing chroma while preserving OKLCH
lightness and hue. Output is deliberately sRGB for cross-app consistency.

```sh
just palette
just palette-check
```

The check covers reference conversions, gamut mapping, aliases, invalid input,
and consistency between the source and both generated files. `just check` also
runs it.

### Applying updates

#### Neovim

The existing stow-managed `~/.config/nvim` link exposes the generated JSON.
Restart Neovim, or run `:colorscheme tokyonight-night` in an existing instance.
Tokyo Night still supplies syntax/plugin highlight rules; `on_colors` replaces
its palette with the shared snapshot. Theme caching is disabled so palette edits
are picked up when the colorscheme is reloaded. Existing typography and floating
border/title overrides remain in place.

#### Nushell

Run your usual **`just rebuild`** yourself to activate the Nix-managed config.
The agent does not overwrite deployed Nushell files or run a privileged rebuild.
Ensure new files are included in your normal jj/Git working-copy workflow before
using the Git-backed flake; Nix excludes untracked files from Git flake inputs.

Nushell's syntax, table, and prompt colors come from the shared JSON. The native
prompt adds Git/jj status, using `dark5` for legibility. No separate prompt
package is required.

#### Rex

Rex keeps its imported theme in app preferences outside this repo. After every
palette regeneration, import again using the supported client action:

```sh
rex client ls --json
rex -C CLIENT_ID do client.theme.import \
  "path=$HOME/dotfiles/themes/generated/Tokyo Night Night OKLCH"
```

Replace `CLIENT_ID` with the intended Rex app client. Importing selects the theme;
it is not a live file link. This is a dark theme, so it belongs to Rex's dark
appearance slot; the light theme is intentionally left alone. Re-import behavior
(such as creating a second custom theme) is managed by Rex.

#### Pi and Hunk

No application-specific palette is added. Keep using their terminal-derived
settings. Hunk already has `theme = "terminal"`. If a running TUI caches terminal
colors, restart it after changing the Rex theme.

### Updating upstream

The snapshot intentionally prevents upstream palette changes from silently
making the apps diverge. When updating it, review upstream additions and aliases
in the OKLCH source, regenerate both outputs, and run the checks. Upstream
highlight rules remain supplied by the installed Tokyo Night plugin.
