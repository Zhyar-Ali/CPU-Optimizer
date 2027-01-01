# CPU-Optimizer

A small Windows tool that switches your CPU between three modes, for less heat and noise or more speed.

![The CPU-Optimizer window with its three mode buttons](docs/window.png)

| Mode | What it does | Good for |
|---|---|---|
| **99%** | Turns turbo off. The CPU stays at or just below its base clock. | Less heat and noise, or a PC that crashes under load |
| **150%** | Turns turbo on, but limits it to 1.5 times the base clock. | More speed than 99%, with less heat and strain than full turbo |
| **180%** | Turns turbo on. The CPU runs as fast as its own limits allow. | Full performance |

You can switch at any time without restarting, and one click restores your original settings.

## What the percentages mean

They are percentages of the CPU's **base clock**. For example, an Intel i9-13900K has a base clock of 3.0 GHz, so 99% is about 3.0 GHz, 150% is about 4.5 GHz and 180% is about 5.4 GHz.

**180% is not a guaranteed number.** It is the name of the turbo mode. The real peak depends on your CPU, cooling and workload, and may be lower or higher. The tool shows the speed it measures.

On a CPU whose turbo never reaches 150% of its base clock, the 150% and 180% modes behave the same. On hybrid Intel CPUs the limit mainly affects the P-cores.

## Requirements

- Windows 10 or 11
- A CPU with turbo (Intel Turbo Boost or AMD Precision Boost)

There is nothing to install.

## Usage

1. On GitHub, choose **Code > Download ZIP** and extract it, or clone the repo:
   ```
   git clone https://github.com/Zhyar-Ali/CPU-Optimizer.git
   ```
2. Double-click `cpu-optimizer.cmd`.
3. Click **99%**, **Up to 150%** or **Up to 180%**. The active mode is shown in green.

To see the difference, run something demanding and watch the speed. An idle CPU slows down in both modes.

### Command line

Run these from the CPU-Optimizer folder:

```
.\cpu-optimizer.cmd 99         Turbo off
.\cpu-optimizer.cmd 150        Limited turbo
.\cpu-optimizer.cmd 180        Full turbo
.\cpu-optimizer.cmd status     Show the current mode, speed and safety check
.\cpu-optimizer.cmd restore    Put your original settings back
.\cpu-optimizer.cmd help       Show all commands without changing settings
```

## Is it safe?

The tool only changes standard Windows power-plan settings. It does **not** overclock, change voltages or raise power limits, and your CPU's own temperature and power protection stays on. It does not monitor temperature itself.

**Intel 13th and 14th gen desktop CPUs:** some of these can be permanently damaged by a voltage fault, which causes crashes and instability. Intel fixed the fault in microcode `0x12B`, delivered through motherboard BIOS updates. On affected CPUs:

- If the microcode is older than `0x12B`, the 150% and 180% modes are blocked until you update your BIOS.
- If the microcode can't be checked, you get a warning.
- The update can't repair a CPU that is already damaged. 150% mode may be steadier on such a CPU, but it is a workaround, not a repair. If your PC crashes with turbo on even with a current BIOS, contact Intel or the seller about a warranty replacement.

The command line accepts `-Force` after `150` or `180` to skip the block. This is not recommended.

## How it works

| Windows setting | 99% mode | 150% mode | 180% mode |
|---|---|---|---|
| Maximum processor state | 99% | 100% | 100% |
| Maximum processor frequency | Not changed | 1.5 times base clock | No limit |
| Minimum processor state | Lowered to 99% if it was higher | Not changed | Not changed |
| Processor performance boost mode | Not changed | Set to Aggressive if it was disabled | Set to Aggressive if it was disabled |

Windows does not accept a maximum above 100%. A value of 100% is what allows turbo, and 99% is what prevents it.

Changes apply to the active power plan, both plugged in and on battery, and stay after a restart. If you switch to another power plan, choose a mode again.

Your original values are saved the first time you change a plan, in `%LOCALAPPDATA%\CPU-Optimizer\backup.json`.

## Troubleshooting

- **The speed stays near 100% in 180% mode.** Put the CPU under load first. If it still doesn't rise, check that turbo is enabled in your BIOS.
- **"A group policy may be controlling it".** Your organization manages the power settings on this PC.
- **The mode says "custom".** Your settings match none of the modes. Click one to apply it.

## Uninstall

Click **Restore original settings**, then delete the folder and `%LOCALAPPDATA%\CPU-Optimizer`.

## Tests

```
powershell -ExecutionPolicy Bypass -File tests\run-tests.ps1
```

The tests use a temporary copy of your power plan and do not change your active settings.

To test only the help command without accessing power plans:

```
powershell -ExecutionPolicy Bypass -File tests\test-help.ps1
```

## Contributing

Reports from other CPUs are very welcome, especially AMD and laptops. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT. You are free to use, change and share the code. See [LICENSE](LICENSE).
