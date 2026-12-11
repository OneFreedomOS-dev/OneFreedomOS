⚡ OneFreedomOS

Hobby x86 operating system written from scratch in Flat Assembler (FASM) and C.
No Linux kernel. No GRUB. Just bare-metal x86, bootloaders, and real hardware quirks.
🌐 Website: onefreedomos.site

📦 What's Actually in This Repo


Edition	Mode	Status	Location
DOS Edition 0.5
	16-bit text mode	✅ Ready	Currently in kernel/
beta 0.4
	32-bit Protected Mode, LFB	🚀 Released	Previous GUI milestone
beta 0.5
	32-bit Protected Mode + UEFI	🛠️ In progress	Not in kernel/ yet

⚠️ Heads-up: if you open kernel/ right now, you're reading DOS Edition 0.5 — not the 32-bit graphical beta 0.5 build.

🧠 About

I'm 12 and writing OneFreedomOS from scratch for x86 PCs — from an LGA 775 Pentium D test bench with a real floppy drive to modern machines.
• 🖥️ x86 only — no ARM, no Raspberry Pi port
• ⚙️ FASM first — boot code and low-level routines stay close to the metal
• 🐞 Tested in Bochs (PC & Android) and on real iron
• 🌐 Updates & notes — onefreedomos.site

🗂️ Editions


💾 DOS Edition 0.5 — Ready

• 16-bit text-mode edition
• Lives in kernel/ for now so the repo matches real code, not vaporware

🖼️ beta 0.4 — Released

• 32-bit Protected Mode with Linear Framebuffer (LFB) graphics
• Graphical File Explorer
• Direct PS/2 keyboard and mouse (IRQ 12)

🚧 beta 0.5 — In Progress

• 🔧 Standalone HDD installer: PCI scan, ATA/AHCI, FAT32
• 🧩 Legacy boot sector fixes with proper BPB fields for picky BIOSes (LGA 775, LGA 1155, HP laptops)
• 🚀 Native 64-bit BOOTX64.EFI written in FASM

🗺️ Memory Map (32-bit Branch)


Address	Purpose
0x00007C00
	512-byte boot sector
0x00008000
	32-bit kernel, GDT, IDT
0x00100000
	Planned RAM buffer for double buffering


🔬 Test Bench

• Emulators: Bochs (PC & Android), VirtualBox
• Hardware: Pentium D (LGA 775), 1 GB DDR2, working 1.44 MB floppy drive

🧭 Roadmap to 1.0

• 🪟 Custom window manager
• ✨ Flicker-free double buffering
• 🌐 TCP/IP stack
• 💲 Native shell
• 🐧 Basic Linux/POSIX compatibility layer

📄 License

MIT — see LICENSE.
