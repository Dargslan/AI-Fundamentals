# hwcheck.sh - Can this box run a local LLM?
 
**AI Fundamentals on Linux · Day 01 lab** · [dargslan.com](https://dargslan.com) · YouTube [@Dargslan](https://youtube.com/@Dargslan)
 
`hwcheck.sh` checks your CPU, RAM, GPU, disk and OS in a few seconds and tells you
which **hardware tier** your machine is in for the course, and which model sizes fit.
 
- **Read-only:** it changes nothing on your system.
- **No root needed:** run it as a normal user.
- **No downloads, no network:** it only reads local system information.
- **Every tier finishes the course:** each lab has a CPU path.
 
---
 
## Contents
 
1. [Quick start](#quick-start)
2. [Requirements](#requirements)
3. [Example output](#example-output)
4. [What every line means](#what-every-line-means)
5. [The five tiers](#the-five-tiers)
6. [Warnings and what to do](#warnings-and-what-to-do)
7. [Save a baseline](#save-a-baseline)
8. [Troubleshooting](#troubleshooting)
9. [How it works](#how-it-works)
10. [FAQ](#faq)
 
---
 
## Quick start
 
```bash
mkdir -p ~/ai-lab
cd ~/Downloads && unzip LAIF_D01_Lab_Files.zip -d ~/ai-lab
cd ~/ai-lab
less hwcheck.sh                    # read it first: good habit for every script
bash hwcheck.sh
```
 
Save the result as your baseline (you will compare against it on Day 12):
 
```bash
bash hwcheck.sh | tee ~/ai-lab/hw-baseline.txt
grep -E 'Tier|Fits' ~/ai-lab/hw-baseline.txt
```
 
---
 
## Requirements
 
| Need | Why | Missing? |
|---|---|---|
| Linux (any modern distro) | Reads `/proc` and `/sys` | Tested on Ubuntu, Debian, Fedora |
| `bash` | The script language | Installed everywhere |
| `lspci` (package `pciutils`) | Finds the GPU | `sudo apt install pciutils` or `sudo dnf install pciutils` |
| `lsblk`, `df`, `nproc` | Disk and CPU info | Part of the base system (util-linux, coreutils) |
| `nvidia-smi` | NVIDIA VRAM | Optional. Comes with the NVIDIA driver (Day 12) |
 
The script still runs if an optional tool is missing. It prints a warning instead.
 
---
 
## Example output
 
A desktop with an NVIDIA RTX 3060:
 
```text
=== AI on Linux - hardware check (2026-12-08 09:12) ===
OS:            Ubuntu 26.04 LTS
Kernel:        7.0.0-14-generic
Virtual:       none
CPU:           AMD Ryzen 7 5700X 8-Core Processor
Threads:       16
SIMD:          avx2
RAM:           32 GB total, 26 GB available
Swap:          8 GB
GPU:           NVIDIA Corporation GA106 [GeForce RTX 3060 Lite Hash Rate]
NVIDIA VRAM:   12 GB (driver OK)
Disk free:     410 GB in /home/anna
Disk type:     SSD/NVMe
 
=== What fits on this box (approx, Q4 models) ===
Tier:          GPU-8
Fits:          7-8B fast, 14B with partial offload.
 
Course ready: every lab has a CPU path. See you on Day 02.
```
 
A small cloud container, real output (note the warnings):
 
```text
OS:            Ubuntu 24.04.5 LTS
Virtual:       docker
CPU:           Intel(R) Xeon(R) Processor @ 2.30GHz
Threads:       2
SIMD:          avx2 avx512f
RAM:           8 GB total, 7 GB available
Swap:          0 GB
GPU:           none detected
Disk free:     30 GB in /root
Disk type:     spinning HDD
 
Tier:          CPU-SMALL
Fits:          1-3B models only. Consider more RAM.
 
=== Warnings ===
! lspci missing: install pciutils (apt install pciutils / dnf install pciutils).
! Less than 50 GB free: models are big files.
! HDD: model loading will be slow.
```
 
The "spinning HDD" line here is a virtual disk reporting the wrong type. See
[Troubleshooting](#troubleshooting).
 
---
 
## What every line means
 
| Line | Source | What to look for |
|---|---|---|
| `OS` | `/etc/os-release` | Your distro and version. The course default is Ubuntu 26.04 LTS. |
| `Kernel` | `uname -r` | Matters for GPU drivers later (Day 02, Day 12). |
| `Virtual` | `systemd-detect-virt` | `none` = bare metal. `kvm`, `vmware`, `oracle`, `docker`... = virtual. A VM sees no GPU unless it has GPU passthrough. |
| `CPU` | `/proc/cpuinfo` | Model name. |
| `Threads` | `nproc` | How many threads a runtime like llama.cpp can use. More is better on the CPU path. |
| `SIMD` | CPU flags | `avx2` or `avx512f` on x86, `asimd`/`neon` on ARM. These make CPU inference several times faster. |
| `RAM` | `/proc/meminfo` | Total, and **available**: what you can really use right now. Without a GPU the whole model must fit here. |
| `Swap` | `/proc/meminfo` | A safety net (Day 02). Never plan to run a model from swap. |
| `GPU` | `lspci` | Every graphics device found. |
| `NVIDIA VRAM` | `nvidia-smi` | Graphics memory in GB. Only shown when the NVIDIA driver works. |
| `AMD VRAM` | `/sys/class/drm/card*/device/mem_info_vram_total` | Graphics memory of AMD cards, read straight from the kernel. |
| `Disk free` | `df` on your home directory | Space for models. 50 GB minimum, ~200 GB recommended by Day 60. |
| `Disk type` | `lsblk` ROTA flag | `SSD/NVMe` (ROTA 0) or `spinning HDD` (ROTA 1). A 5 GB model loads in seconds from SSD. |
| `Tier` | the rules below | Your hardware tier for the course. |
| `Fits` | the tier | Which model sizes run well. Sizes are for 4-bit (Q4) models. |
 
---
 
## The five tiers
 
The script checks from top to bottom and stops at the first match:
 
| Tier | Rule | What fits (approx., Q4 models) | In the course |
|---|---|---|---|
| **GPU-16** | 16 GB+ VRAM | 7-8B very fast, 14B fast, ~30B possible | Every lab at full speed |
| **GPU-8** | 8-15 GB VRAM | 7-8B fast, 14B with partial offload | Every lab; smaller model on the vLLM day |
| **CPU-32** | no usable GPU, 32 GB+ RAM | 7-8B usable, 14B slow | Every lab, slower; vLLM day as read-along |
| **CPU-16** | no usable GPU, ~16 GB RAM | 1-4B smooth, 7-8B slow but works | Every lab with small models |
| **CPU-SMALL** | under ~16 GB RAM | 1-3B models only | Most labs with the smallest models |
 
Why these numbers? From the Day 01 memory rule:
 
```text
model size  ≈  parameters × bytes per weight      (Q4 ≈ 0.6 byte)
8B at Q4    ≈  5 GB   + 1-2 GB for the context    ≈  6-7 GB
```
 
A 16 GB machine is counted as 15 GB or more, because the kernel and firmware
reserve a little memory, so `MemTotal` usually shows slightly less than the RAM
you bought.
 
> Integrated GPUs (most Intel and AMD laptop graphics) share system RAM. The
> script does not count them as VRAM, so these machines land in a CPU tier.
> That is correct for this course.
 
---
 
## Warnings and what to do
 
| Warning | What it means | What to do |
|---|---|---|
| `No AVX2: CPU inference will be very slow.` | Old x86 CPU without AVX2 | Stick to 1-3B models. A GPU helps most here. |
| `lspci missing: install pciutils ...` | Minimal or container install | `sudo apt install pciutils` (Fedora: `sudo dnf install pciutils`) and run again. |
| `nvidia-smi found but the driver is not talking.` | Tools installed, driver not loaded | Do not fix it today. Driver install is Day 12. |
| `NVIDIA GPU found but no driver yet.` | Card present, no driver | Normal at this point. Day 12. |
| `Less than 50 GB free: models are big files.` | Small disk or full home | Free space, or plan to put `~/ai-lab/models` on a bigger disk (Day 02). |
| `HDD: model loading will be slow.` | ROTA = 1 | On bare metal: consider an SSD. In a VM: often wrong, see below. |
 
A warning is not a failure. The tier is still valid, and you can start the course.
 
---
 
## Save a baseline
 
Record how the box looks today, then compare after big changes (GPU driver on
Day 12, RAM upgrade, new disk):
 
```bash
bash hwcheck.sh | tee ~/ai-lab/hw-baseline.txt
 
# later:
bash hwcheck.sh | diff ~/ai-lab/hw-baseline.txt -
```
 
`diff` shows exactly what changed, for example a new `NVIDIA VRAM` line and a
better tier. The date line will always differ; that is expected.
 
---
 
## Troubleshooting
 
| Symptom | Cause | Fix |
|---|---|---|
| `bash: hwcheck.sh: No such file or directory` | Wrong folder | `cd ~/ai-lab` or give the full path |
| `Permission denied` with `./hwcheck.sh` | No execute bit after unzip | Use `bash hwcheck.sh`, or `chmod +x hwcheck.sh` |
| `GPU: none detected`, but the host has a GPU | VM without passthrough, or container | Use the CPU path, or run on bare metal |
| `Disk type: spinning HDD` inside a VM | Virtual disks often report ROTA=1 | Check the host's real disk. Ignore the warning if the host uses SSD |
| `Disk type: unknown` | Disk on LVM, RAID, network or overlay storage | Harmless. Check the physical disk with `lsblk -d -o NAME,ROTA,SIZE,MODEL` |
| VRAM missing on an AMD card | Old kernel or driver | Run `cat /sys/class/drm/card*/device/mem_info_vram_total`; Day 13 covers ROCm |
| RAM looks lower than installed | Firmware/kernel reserve, or memory shared with an iGPU | Normal. The tiers already allow for it |
| `$'\r': command not found` | File was edited on Windows (CRLF line endings) | `sed -i 's/\r$//' hwcheck.sh` |
 
---
 
## How it works
 
The script is plain bash, about 100 lines, and only **reads**:
 
```text
/etc/os-release                         distro
uname -r, systemd-detect-virt           kernel, virtualisation
/proc/cpuinfo, nproc                    CPU model, threads, SIMD flags
/proc/meminfo                           RAM total/available, swap
lspci                                   GPU list
nvidia-smi --query-gpu=memory.total     NVIDIA VRAM (if the driver works)
/sys/class/drm/card*/device/mem_info_vram_total   AMD VRAM
df, lsblk                               free space and disk type of $HOME
```
 
Then it applies the tier rules and prints any warnings. It always exits with
status 0, because a warning is information, not an error. Read the full source
with `less hwcheck.sh`; it is good Bash practice.
 
---
 
## FAQ
 
**Is it safe to run?**
Yes. It writes nothing, needs no root and makes no network connections. Read it
first anyway: that is the rule for every script you get from the internet.
 
**Does it work on WSL2 or macOS?**
It is written for Linux. WSL2 mostly works but may not see the GPU through
`lspci`. macOS is not supported (no `/proc`).
 
**My tier is CPU-SMALL. Should I stop?**
No. Every lab has a CPU path. You will use the smallest models, and you learn
exactly the same skills.
 
**Can I share my output?**
Yes, that is the Day 01 homework: post your tier in the comments and we reply
with models that fit. The output contains your username in the `Disk free`
path. Remove it if you prefer.
 
**Will the tier change?**
After installing a GPU driver (Day 12) a GPU machine moves from a CPU tier to
GPU-8 or GPU-16. Compare with your baseline.
 
---
 
**Next:** Day 02, *Build your AI box*: updates, toolbox, Python with uv, and the
`~/ai-lab` project folder.
 
AI Fundamentals on Linux · free 60-day course · [dargslan.com](https://dargslan.com)
 
