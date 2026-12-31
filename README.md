# CPU-Optimizer

A small Windows tool that switches your CPU between two modes:

| Mode | What it does | Good for |
|---|---|---|
| **99%** | Turns turbo off. The CPU stays at or just below its base clock. | Less heat and noise, or a PC that crashes under load |
| **180%** | Turns turbo on. The CPU runs as fast as its own limits allow. | Full performance |

You can switch at any time without restarting, and one click restores your original settings.

## What the percentages mean

They are percentages of the CPU's **base clock**. For example, an Intel i9-13900K has a base clock of 3.0 GHz, so 99% is about 3.0 GHz and 180% is about 5.4 GHz.

**180% is not a guaranteed number.** It is the name of the turbo mode. The real peak depends on your CPU, cooling and workload, and may be lower or higher. The tool shows the speed it measures.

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
3. Click **99%** or **Up to 180%**. The active mode is shown in green.

To see the difference, run something demanding and watch the speed. An idle CPU slows down in both modes.

### Command line

Run these from the CPU-Optimizer folder:

```
.\cpu-optimizer.cmd 99         Turbo off
.\cpu-optimizer.cmd 180        Turbo on
.\cpu-optimizer.cmd status     Show the current mode, speed and safety check
.\cpu-optimizer.cmd restore    Put your original settings back
```

## Is it safe?

The tool only changes standard Windows power-plan settings. It does **not** overclock, change voltages or raise power limits, and your CPU's own temperature and power protection stays on. It does not monitor temperature itself.

**Intel 13th and 14th gen desktop CPUs:** some of these can be permanently damaged by a voltage fault, which causes crashes and instability. Intel fixed the fault in microcode `0x12B`, delivered through motherboard BIOS updates. On affected CPUs:

- If the microcode is older than `0x12B`, turbo mode is blocked until you update your BIOS.
- If the microcode can't be checked, you get a warning.
- The update can't repair a CPU that is already damaged. If your PC is only stable at 99% even with a current BIOS, contact Intel or the seller about a warranty replacement.

The command line accepts `180 -Force` to skip the block. This is not recommended.

## How it works

| Windows setting | 99% mode | 180% mode |
|---|---|---|
| Maximum processor state | 99% | 100% |
| Minimum processor state | Lowered to 99% if it was higher | Not changed |
| Processor performance boost mode | Not changed | Set to Aggressive if it was disabled |

Windows does not accept a maximum above 100%. A value of 100% is what allows turbo, and 99% is what prevents it.

Changes apply to the active power plan, both plugged in and on battery, and stay after a restart. If you switch to another power plan, choose a mode again.

Your original values are saved the first time you change a plan, in `%LOCALAPPDATA%\CPU-Optimizer\backup.json`.

## Troubleshooting

- **The speed stays near 100% in 180% mode.** Put the CPU under load first. If it still doesn't rise, check that turbo is enabled in your BIOS.
- **"A group policy may be controlling it".** Your organization manages the power settings on this PC.
- **The mode says "custom".** Your settings match neither mode. Click one to apply it.

## Uninstall

Click **Restore original settings**, then delete the folder and `%LOCALAPPDATA%\CPU-Optimizer`.

## Tests

```
powershell -ExecutionPolicy Bypass -File tests\run-tests.ps1
```

The tests use a temporary copy of your power plan and do not change your active settings.

## License

MIT. You are free to use, change and share the code. See [LICENSE](LICENSE).
