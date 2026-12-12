<p align="center">
  <img src="docs/media/icon.png" width="128" alt="">
</p>

<h1 align="center">OmaHatch — Run the Omarchy desktop on your Mac.</h1>

<p align="center">
  An unofficial macOS app based on Underlay.<br>
  <span lang="ja">Mac で Omarchy を動かす、Underlay ベースの非公式アプリ</span><br><br>
  <a href="https://crewzusa0905.github.io/OmaHatch/">Website</a> ·
  <a href="https://github.com/crewzusa0905/OmaHatch/releases">Releases</a> ·
  <a href="docs/building.md">Building</a>
</p>

OmaHatch 0.1.0 includes Underlay 0.1.4 (upstream commit `fd8d84d`).

![Omarchy running in an OmaHatch window on macOS, with btop and fastfetch open](docs/media/omahatch-desktop.png)

## Why OmaHatch

I love Omarchy and want to use it on every machine I own. However, when
developing for iOS, there are always moments where macOS is unavoidable,
so I cannot give up my Mac completely. Wanting to use Omarchy as
comfortably as possible right on macOS, I forked the high-performance
[Underlay](https://github.com/seg6/underlay) virtualization engine and
adapted it to run Omarchy natively on Apple silicon.

> Omarchy は大好きで全てのマシンで使いたいのですが、iOS 開発ではどうしても macOS が必要になるシーンがあり、完全に macOS を手放すことができません。だからこそ Mac の上でも少しでも快適に Omarchy を使いたいと思い、パフォーマンスに優れた [Underlay](https://github.com/seg6/underlay) をフォークして Omarchy を動かせるようにしました。

## How it works

OmaHatch runs the Omarchy desktop in a Linux virtual machine on
Apple silicon. macOS keeps running and presents the Linux desktop in
a window or full screen.

```text
macOS app  ↔  Underlay virtual machine  ↔  Omarchy on Arch Linux ARM
```

- **OmaHatch** is the macOS app you open. It manages your virtual
  machines, presents the desktop, and passes keyboard and trackpad input
  to Linux.
- **Underlay** provides the virtualization engine. It connects the guest to
  the Mac's graphics, audio and networking.
- **Omarchy** runs inside the VM on Arch Linux ARM. It provides Hyprland,
  the desktop configuration and the Linux apps you use.

On first launch, the app asks you to create a Linux account and prepares
a guest disk from a bundled image or from packages downloaded by the
installer. Later launches reuse the same disk, where your Linux apps,
settings and files are stored. You can share selected Mac folders and
switch back to macOS with **Control–Option–Command–H**.

Use `omarchy update` inside the VM to update the Linux desktop and its
packages. Updates to OmaHatch and its Underlay engine arrive in
a new macOS app build. See [Architecture](docs/architecture.md) for the
host and guest components.

## Features

| Area | What OmaHatch provides |
|---|---|
| Display | A Wayland desktop at the panel's native resolution and 120 Hz, paced by the Mac's vsync. External displays are supported. |
| Graphics | Vulkan 1.4 on the Mac's GPU through Venus and KosmicKrisp, and OpenGL 4.6 through Zink. |
| Input | Every key reaches Linux, including system shortcuts and media keys. The trackpad is passed through as a multitouch touchpad, so scrolling, tapping and gestures are handled by libinput. |
| Boot | A login prompt in under a second. The guest boots by EFI and systemd-boot from its own disk. |
| Hardware | Sound, the microphone, networking, the battery, the lid, sleep, the clock and the time zone. |
| Storage | A sparse disk image that grows on demand, with optional LUKS encryption unlocked by the Mac's keychain after Touch ID, or by a passphrase. |
| Shared folders | Selected Mac folders appear in Linux under `/mnt/mac`. |
| Clipboard | One clipboard for text and images, synchronised when switching between Linux and macOS. |
| Networking | A server that listens in Linux is reachable at `localhost` on the Mac. |
| Command line | `underlay CMD` runs a command in Linux from the Mac's terminal. `mac-open` in Linux opens a URL, a shared file or a Mac application. |
| Desktop integration | Mac applications in the Linux launcher, Linux notifications on the Mac, the Mac's media player exposed over MPRIS, and Touch ID for `sudo` and polkit. |
| Machines | Several independent Linux installations, one running at a time. New machines start with the Omarchy desktop. |

### Known limitations

- The camera is not available in Linux.
- Video decoding is not hardware accelerated.
- Touch ID does not unlock Linux screen lockers.

## Requirements

- A Mac with Apple silicon
- macOS 26 or later
- An internet connection for the first launch when using the installer build

## Installation

1. Download `OmaHatch.dmg` from [GitHub Releases](https://github.com/crewzusa0905/OmaHatch/releases)
   (or build it from source using the instructions below).
2. Open the image and drag **OmaHatch** to the Applications folder.
3. macOS blocks the first launch of an ad-hoc signed app. Allow it with:

   ```sh
   xattr -dr com.apple.quarantine "/Applications/OmaHatch.app"
   ```

   or under **System Settings → Privacy & Security → Open Anyway**.
4. Open OmaHatch and follow the first-run window. Setup downloads and builds a fresh Omarchy system from official repositories.

## Usage

Every key goes to Linux. OmaHatch reserves a small set of chords that use
Control-Option-Command:

| Shortcut | Action |
|---|---|
| ⌃⌥⌘H | Switch to macOS. Open OmaHatch again to return to Linux. |
| ⌃⌥⌘W | Switch between full screen and windowed mode |
| ⌃⌥⌘, | Open OmaHatch settings |
| ⌃⌥⌘S | Suspend Linux and switch to macOS |
| ⌃⌥⌘R | Restart Linux |
| ⌃⌥⌘Q | Shut Linux down and quit |
| ⌃⌥⌘F | Show or hide the frame rate overlay |

Holding Control-Option-Command shows this list on screen.

From the Mac's terminal, once the command-line tool is installed from
the settings window:

```sh
underlay                  # a login shell in Linux
underlay make -j8         # run one command; the exit status is the command's
tar c . | underlay tar x  # pipes work in both directions
```

Update an existing Omarchy guest from its **Update → Omarchy** menu or by
running `omarchy update` in the guest.

## Building from source

Building needs Xcode's command-line tools, Rust and a few Homebrew
packages on the Mac, and an Arch Linux ARM machine for the guest kernel
and packages. [docs/building.md](docs/building.md) has the full
instructions.

```sh
vendor/build.sh     # libkrun, virglrenderer and KosmicKrisp with this project's patches
dist/dev-build.sh   # underlayd and the app
```

## Documentation

| Document | Contents |
|---|---|
| [Architecture](docs/architecture.md) | The components, the repository layout and how each subsystem works |
| [Building](docs/building.md) | Building the host, the guest packages, the disk image and the app bundle |
| [Design decisions](docs/design.md) | The significant technical choices and the alternatives that were considered |
| [Security](docs/security.md) | The trust boundary between the guest and the host |
| [Patches](docs/patches.md) | The patches carried on libkrun, virglrenderer, Mesa and the Linux kernel |
| [Benchmarking](docs/benchmarking.md) | The measurement harness and its suites |

## Licence

The Mac host app is licensed under the GNU General Public License, version 3. See
[LICENSE](LICENSE).

The patch series modify other projects and remain under those projects'
licences: `patches/libkrun` is Apache-2.0, `patches/mesa` and
`patches/virglrenderer` are MIT, and the kernel patches in `guest/kernel`
are GPL-2.0.

This Mac app is an unofficial port based on [Underlay](https://github.com/seg6/underlay).
It is not affiliated with Omarchy, Underlay, Arch Linux, Arch Linux ARM or Apple.
