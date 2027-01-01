# Contributing

Thanks for helping. You don't need to write code: trying the tool on your PC and saying what happened is just as useful.

## Report how it works on your CPU

[Open an issue](https://github.com/Zhyar-Ali/CPU-Optimizer/issues/new) with:

- your CPU and Windows version, and whether it's a desktop or a laptop
- the speed shown in each mode while the PC is busy
- what `.\cpu-optimizer.cmd status` prints

## Change the code

1. Fork the repo and make a branch.
2. Make your change. The power settings are in `src/CpuOptimizer.psm1`, and the window is in `src/Gui.ps1`.
3. Run the tests. They use a temporary copy of your power plan and don't change your active settings.
   ```
   powershell -ExecutionPolicy Bypass -File tests\run-tests.ps1
   ```
4. Open a pull request that says what changed and which CPU you tried it on.

Please keep to these rules:

- It must work in Windows PowerShell 5.1, with nothing to install.
- It only changes Windows power-plan settings: no overclocking, voltages or power limits.
- **Restore original settings** must always bring back exactly what the user had.

For a bigger change, open an issue first so we can agree on it.
