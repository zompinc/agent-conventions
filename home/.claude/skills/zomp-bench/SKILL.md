---
name: zomp-bench
description: Working with hardware on a shared bench machine - resetting and power-cycling boards from the gentlest method up, sharing the PC, its USB and network with other agent sessions through busy files in ~/.claude/bench, touching only your own board's ports, writing a card or disk image safely (scripts/write-image.ps1), and checking that a reset worked. Load this before resetting, power-cycling or reflashing a board, before writing an image to an SD card or USB disk, before a test run on one, and before anything that affects the whole host (sleep or hibernate, USB hub power, driver or device changes).
---

# Hardware bench work

These extend `AGENTS.md`, which stays in force. A chip family's own tooling has its own skill (`zomp-esp32-bench`).

## Where the details live

This skill is generic. How a particular board resets belongs to its repository:

- `docs/bench.md`: the board, the PC ports it uses (USB IDs, COM or tty names, any hub and port), which reset methods below work for it and how to run each, and how to tell it is back.
- `scripts/`: the reset and run scripts, which follow the busy-file rules below themselves, so no caller can skip them.
- Facts about this machine and network (which hub port, the host that wakes the PC) go in memory, not the repository.

## Resetting, gentlest first

Use the first method that works, and record in `docs/bench.md` which ones do:

1. **In software:** the program's own reset, a watchdog, a reset command over the console or debug probe.
1. **Boot or reset lines:** a GPIO or the UART's RTS/DTR wired to reset, or buttons the user presses.
1. **The board's power:** a switchable USB hub port, a USB relay module (such as an LCUS-1, a CH340 serial device) in the board's power lead, a smart plug or bench supply, or the board's PMIC. Wire a relay through its normally closed contacts, so the board stays powered when the relay loses USB power, as during a host sleep.
1. **The whole host:** sleep or hibernate, waking by Wake-on-LAN or a timer. It cuts every USB device and network adapter on the PC, other people's boards and links included, so it is the last resort. It needs the user's grant, and every time it goes through the busy files.

Some boot ROMs hang on a hot replug or a USB reset and need real power removed. Write such findings down where the next session will look: in `docs/bench.md`.

A plug or hub port resets the board only if nothing else powers it: a USB data cable to the PC feeds it 5 V and keeps it running, so put a data-only power blocker in that cable. Keep power off long enough for the board to drain (a Pi Zero 2 W needed 8 s; 3 s did not reboot it), and have the tool refuse a shorter off. Know everything a plug powers, and mark plugs that power other equipment as protected in the tool's config so no session switches them.

## Sharing the bench

Several agent sessions may drive boards on one PC. They coordinate through files in `~/.claude/bench`:

- `<name>-busy.txt`: a test is running that needs the host awake: one a USB, power or network interruption would break. `<name>` is the repository or board.
- `<name>-disrupt.txt`: a host-wide action is in progress (sleep, hub power, a driver change).

Each file's first line is the end time in ISO 8601 UTC with a `Z` (`2026-12-06T21:00:30Z`); the lines after it may say what is running. Then:

1. **Before a run,** write your busy file, then check for other sessions' disrupt files. If one counts, delete your busy file, wait for it to go, and start again. Give your busy file an end time that covers retries (15 min, say: a 5-minute one once expired while a load was still retrying USB, and another session's hibernate hit the run).
1. **Before a host-wide action,** wait while another session's disrupt file counts, then write yours, then wait while any other session's busy file counts. Writing first closes the gap in which a test could start; since a test backs off when it sees a disrupt file, the two never wait on each other.
1. **A file counts for as long as it exists,** whatever its end time. Only one whose end time is more than 10 minutes past is stale and may be ignored. Push your own end time forward if a run goes long.
1. **Delete your file as soon as you finish,** in the script itself, so it is deleted on failure too.
1. **When it matters,** message the other session (`ListAgents`, `SendMessage`) instead of waiting it out.

When another session reports failures, match its times against yours from the system log before guessing. On Windows, Kernel-Power events 187 (a program asked for the sleep, so it was deliberate), 42 (the sleep) and 107 (the resume). 107 is stamped before the clock is corrected; the Kernel-General event 1 (a clock change) just after it gives the real wake time.

## Scope

- **Touch only your own board's ports.** Never open another board's serial port, even to look. Find yours by USB ID and serial number, not by the order ports appear.
- **Never disable, reset or remove a device, hub or driver** that another session's board may sit behind, without asking the user. Removing your own board's driver package (`pnputil /delete-driver`) also affects everyone using it.
- **Never write to a disk** you have not identified as the one meant for it.
- **A shared adapter or cable** (a USB serial adapter, a cable, an SD reader moved between setups) belongs to whichever board it is wired to now. Only the user moves it: ask them, and never claim it by opening its port.

## Writing a card or disk image

- **Identify the disk right before writing,** by bus, size and model, never by its number alone: numbers change when a reader is replugged. On Windows, `scripts/write-image.ps1` beside this file does the checks and refuses anything else (`sudo pwsh -File write-image.ps1 -Image x.img -Disk 2 -Model "SD/MMC" -Verify`). On Linux, read `lsblk -o NAME,TRAN,SIZE,MODEL` and write with `dd ... conv=fsync`.
- **Removable media cannot be set offline on Windows,** so Windows can mount a card's partitions as soon as their table is written and lock them against the rest of the write. The script writes the partition table (the first MiB) last. Windows also moves a GPT's backup copy to the end of the card, which changes three fields of the primary header; `-Verify` allows exactly that.
- **To change an image before writing it** (add a service, edit a boot file), loop-mount it as real root. A rootless container cannot set up loop devices. `wsl -d <distro> -u root -- sh <script>` works; pass a script file, since `wsl -- sh -c '...'` loses the inner quoting.
- **When the board's console can't be read** (a baud rate the adapter can't reach, no display), add a one-shot service to the image that writes its results to the card's FAT partition, and read the card back on the PC.

## Checking it worked

- **Start capturing before the reset.** Output nobody reads at that moment is lost. Only one process can hold a serial port, so stop a logger before a flasher or loader needs the port.
- **Confirm the board is back** before a run: it enumerates with the expected USB ID, or its banner arrives. Otherwise the run's failure says nothing about the code. For a network test, check that the host routes to the board through the right adapter (`Find-NetRoute -RemoteIPAddress <ip>` on Windows): right after joining a board's access point, Windows can still route its address out of Ethernet, and traffic silently goes nowhere.
- **Log a reset's time** and what you did, so collisions can be matched later.
- **A watcher waits for failure as well as success:** an error line, a timeout and a silent log all end the wait, not only the success line.
- **Don't filter a watcher's output.** A `grep -v "waiting for"` once hid "waiting for a host", the line that explained the failure.
