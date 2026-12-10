<div align="center">

# ⚡ OneFreedomOS `beta 0.5`

**A lightweight 32-bit graphical operating system written from scratch in pure Flat Assembler (FASM) and C.**

[![Language](https://shields.io)](https://flatassembler.net)
[![Architecture](https://shields.io)]()
[![License](https://shields.io)](LICENSE)
[![Release](https://shields.io)](https://github.com)

*No Linux kernel. No GRUB. No bloated frameworks. Just pure x86 hardware control, linear framebuffer graphics, and a custom kernel.*

</div>

---

## 👨‍💻 About the Project

> *"I'm 12 years old. I write in C and assembly. This is NOT a joke. Yes, I code instead of playing games."*

**OneFreedomOS** is an open-source operating system built from the ground up for x86 PCs — both vintage hardware and modern machines. **No ARM. No Raspberry Pi. Just pure x86.**

Every single component—from the 512-byte boot sector to the linear framebuffer graphics and PS/2 drivers—is written directly for the hardware without third-party OS cores.

> ⚠️ **Note on editions:** This repository contains the main **OneFreedomOS beta 0.5** graphical branch (32-bit Protected Mode, LFB GUI). The 16-bit text-mode *OneFreedomOS DOS Edition 0.5* is a separate branch and not part of this graphical kernel.

---

## ✨ Features (`beta 0.5`)

* 🖥️ **Minimalist 32-bit GUI:** Custom window manager rendered over a Linear Framebuffer (LFB) with RAM-based **Double Buffering** for flicker-free graphics.
* 🖱️ **Direct Hardware Drivers:** Native PS/2 keyboard and mouse handling (`IRQ 12`) with hardware timeout protection.
* 💾 **Standalone HDD Installer (In Progress):** Built-in **PCI bus scanner**, **ATA/AHCI** disk controller drivers, and **FAT32** filesystem support to install and boot directly from a hard drive without a USB stick.
* 🚀 **Legacy BIOS & UEFI Boot:**
  * Fixed Legacy bootloader with proper **BPB** structure for picky motherboards (LGA 775, LGA 1155, HP laptops).
  * Native 64-bit **`BOOTX64.EFI`** bootloader written in pure FASM.
* 📂 **Built-in Apps:** Graphical File Explorer, Notepad, and a Start menu.

---

## 🗂️ Memory Map & Architecture

| Memory Address | Component | Description |
| :--- | :--- | :--- |
| `0x00007C00` | **Bootloader** | Primary 512-byte boot sector, segment setup, and disk sector loading |
| `0x00008000` | **Kernel Space** | Main 32-bit OS kernel, GDT setup, and IDT interrupt handlers |
| `0x00100000` | **Double Buffer** | Off-screen shadow buffer in RAM (1 MB+) for smooth rendering |
| `LFB (VESA/GOP)` | **Video Memory** | Direct hardware video memory (24/32-bit TrueColor) |

---

## 🛠️ Building & Running

### Prerequisites
* **[FASM](https://flatassembler.net)** (Flat Assembler)
* `mkisofs` (for generating the bootable `.iso` image)
* **Bochs**, **QEMU**, or **VirtualBox** (or a real x86 PC)

### Quick Build (Windows)
```bat
git clone https://github.com
cd OneFreedomOS
build.bat
```

### Run in QEMU
```bash
qemu-system-i386 -cdrom OneFreedomOS.iso -m 64M -vga std
```

---

## 🗺️ Roadmap

- [x] **beta 0.3:** Protected Mode switch, A20 line activation, basic graphics, Start menu.
- [x] **beta 0.4:** Double buffering, zero-flicker rendering, IRQ 12 mouse driver, graphical Explorer.
- [ ] **beta 0.5 (Current):**
  - [ ] Minimalist 32-bit window manager (GUI).
  - [ ] PCI scanner, ATA/AHCI disk driver & FAT32 support.
  - [ ] Native Hard Drive (HDD) installer.
  - [ ] Native UEFI bootloader (`BOOTX64.EFI`).
- [ ] **Release 1.0:** Multitasking, TCP/IP network stack, custom Shell, and basic POSIX compatibility layer.

---

## 🤝 Contributing & License

The kernel source code in `/kernel` is completely open-source under the **MIT License**. Feel free to fork, test it on real x86 hardware, or open an **Issue** if you find a bug!

<div align="center">
  <sub>Developed by <b>Andrey Morozov (OneFreedomOS-dev)</b> • Pure x86 Assembly & C</sub>
</div>
