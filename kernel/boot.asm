use16
org 0x7C00


boot_start:
    jmp short boot_code
    nop

    OEMName             db 'ONEFREE5'
    BytesPerSector      dw 512
    SectorsPerCluster   db 1
    ReservedSectors     dw 32
    NumberOfFATs        db 2
    RootEntries         dw 224
    TotalSectors        dw 2880
    MediaDescriptor     db 0xF0
    SectorsPerFAT       dw 9
    SectorsPerTrack     dw 18
    NumberOfHeads       dw 2
    HiddenSectors       dd 0
    TotalSectorsBig     dd 0
    DriveNumber         db 0
    ReservedByte        db 0
    BootSignature       db 0x29
    VolumeID            dd 0x20261208
    VolumeLabel         db 'ONEFREEDOM '
    FileSystemType      db 'FAT12   '

boot_code:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    sti

    mov [DriveNumber], dl

    push es
    mov ah, 0x08
    mov dl, [DriveNumber]
    int 0x13
    pop es
    jc .def_geom
    and cx, 0x003F
    mov [SectorsPerTrack], cx
    movzx dx, dh
    inc dx
    mov [NumberOfHeads], dx
.def_geom:

    mov ax, 0x9000
    mov es, ax
    xor bx, bx
    mov cx, 31
    mov ax, 1
.read_k:
    push ax
    push cx
    call boot_read_lba
    pop cx
    pop ax
    inc ax
    add bx, 512
    loop .read_k

    mov dl, [DriveNumber]
    jmp 0x9000:0000

boot_read_lba:
    push bx
    xor dx, dx
    div word [SectorsPerTrack]
    inc dx
    mov cl, dl
    xor dx, dx
    div word [NumberOfHeads]
    mov ch, al
    mov dh, dl
    mov dl, [DriveNumber]
    pop bx
    mov ax, 0x0201
    int 0x13
    jc boot_err
    ret

boot_err:
    mov si, b_err_msg
.p: lodsb
    or al, al
    jz $
    mov ah, 0x0E
    int 0x10
    jmp .p

b_err_msg db 'Boot Error!', 0
times 510 - ($ - $$) db 0
dw 0xAA55



org 0x0000

KERNEL_SEG      = 0x9000
COM_SEG         = 0x2000
VGA_SEG         = 0xB800

FAT1_LBA        = 32
FAT2_LBA        = 41
FAT_SECTORS     = 9
ROOT_LBA        = 50
ROOT_SECTORS    = 14
DATA_LBA        = 64

ATTR_BG         = 0x1F
ATTR_BORDER     = 0x1B
ATTR_HEADER     = 0x30
ATTR_CURSOR     = 0x3F
ATTR_STATUS     = 0x70

kernel_start:
    cli
    mov ax, KERNEL_SEG
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0xFFFE
    mov [k_boot_drive], dl
    sti

    push es
    mov ah, 0x08
    mov dl, [k_boot_drive]
    int 0x13
    pop es
    jc .k_def_geom
    and cx, 0x003F
    mov [k_spt], cx
    movzx dx, dh
    inc dx
    mov [k_heads], dx
.k_def_geom:

    call setup_dos_interrupts
    call verify_system_integrity

    mov ax, 0x0003
    int 0x10

    mov si, dos_banner
    call bios_print_str


dos_shell_loop:
    call verify_system_integrity

    cmp byte [k_boot_drive], 0x80
    jae .pr_c
    mov al, 'A'
    jmp .pr_go
.pr_c:
    mov al, 'C'
.pr_go:
    mov ah, 0x0E
    int 0x10
    mov si, current_path_str
    call bios_print_str
    mov al, '>'
    mov ah, 0x0E
    int 0x10

    mov di, cmd_buf
    call read_line_uppercase

    cmp byte [cmd_buf], 0
    je dos_shell_loop

    call split_cmd_and_arg

    mov si, cmd_word
    mov di, s_help
    call strcmp
    je .do_help

    mov si, cmd_word
    mov di, s_ver
    call strcmp
    je .do_ver

    mov si, cmd_word
    mov di, s_cls
    call strcmp
    je .do_cls

    mov si, cmd_word
    mov di, s_dir
    call strcmp
    je .do_dir

    mov si, cmd_word
    mov di, s_cd
    call strcmp
    je .do_cd

    mov si, cmd_word
    mov di, s_cd_dotdot
    call strcmp
    je .do_cd_root

    mov si, cmd_word
    mov di, s_mkdir
    call strcmp
    je .do_mkdir

    mov si, cmd_word
    mov di, s_md
    call strcmp
    je .do_mkdir

    mov si, cmd_word
    mov di, s_del
    call strcmp
    je .do_del

    mov si, cmd_word
    mov di, s_rmdir
    call strcmp
    je .do_del

    mov si, cmd_word
    mov di, s_rd
    call strcmp
    je .do_del

    mov si, cmd_word
    mov di, s_tc
    call strcmp
    je .do_tc

    mov si, cmd_word
    mov di, s_nc
    call strcmp
    je .do_tc

    mov si, cmd_word
    mov di, s_install
    call strcmp
    je .do_install

    mov byte [return_to_tc], 0
    mov si, cmd_word
    call fat12_run_program_in_curdir
    jnc dos_shell_loop

    mov si, msg_bad_cmd
    call bios_print_str
    jmp dos_shell_loop

.do_help:
    mov si, msg_help
    call bios_print_str
    jmp dos_shell_loop

.do_ver:
    mov si, msg_ver
    call bios_print_str
    jmp dos_shell_loop

.do_cls:
    mov ax, 0x0003
    int 0x10
    jmp dos_shell_loop

.do_dir:
    call fat12_print_curdir
    jmp dos_shell_loop

.do_cd:
    call fat12_change_dir
    jmp dos_shell_loop

.do_cd_root:
    mov word [cur_dir_cluster], 0
    mov byte [current_path_str], '\'
    mov byte [current_path_str + 1], 0
    jmp dos_shell_loop

.do_mkdir:
    call fat12_make_dir
    jmp dos_shell_loop

.do_del:
    call fat12_delete_entry
    jmp dos_shell_loop

.do_install:
    call install_from_console
    jmp dos_shell_loop

.do_tc:
    call fat12_scan_curdir_to_tc
    mov ah, 0x01
    mov cx, 0x2607
    int 0x10
    jmp main_ui_loop


verify_system_integrity:
    mov ax, KERNEL_SEG
    mov ds, ax
    mov es, ax
    mov dx, ROOT_LBA
    mov cx, ROOT_SECTORS
.sec_loop:
    push cx
    push dx
    mov ax, dx
    mov bx, sector_buf
    call read_lba
    pop dx
    jc .read_skip

    mov si, sector_buf
    mov cx, 16
.ent_loop:
    cmp byte [si], 0x00
    je .not_found_pop
    cmp byte [si], 0xE5
    je .next
    test byte [si + 11], 0x10
    jz .next

    push si
    push cx
    mov di, sys_dir_name
    mov cx, 11
    repe cmpsb
    pop cx
    pop si
    je .system_ok

.next:
    add si, 32
    loop .ent_loop

    pop cx
    inc dx
    loop .sec_loop
    jmp .system_crashed

.read_skip:
    pop cx
    ret

.not_found_pop:
    pop cx

.system_crashed:
    cli
    mov ax, KERNEL_SEG
    mov ds, ax
    mov ax, 0x0003
    int 0x10
    mov ax, VGA_SEG
    mov es, ax
    xor di, di
    mov cx, 2000
    mov ax, 0x4F20
    rep stosw

    mov dh, 4
    mov dl, 10
    mov si, bsod_line1
    mov bl, 0x4F
    call print_str_at

    mov dh, 6
    mov dl, 10
    mov si, bsod_line2
    mov bl, 0x4E
    call print_str_at

    mov dh, 8
    mov dl, 10
    mov si, bsod_line3
    mov bl, 0x4F
    call print_str_at

    mov dh, 10
    mov dl, 10
    mov si, bsod_line4
    mov bl, 0x4F
    call print_str_at

    mov dh, 13
    mov dl, 10
    mov si, bsod_line5
    mov bl, 0x4F
    call print_str_at

    hlt
    jmp $

.system_ok:
    pop cx
    ret


fat12_change_dir:
    cmp byte [arg_word], 0
    je .done
    cmp byte [arg_word], '\'
    je .go_root
    cmp word [arg_word], '..'
    jne .search_sub

    cmp word [cur_dir_cluster], 0
    je .done
    mov di, fat_search_name
    mov cx, 11
    mov al, ' '
    rep stosb
    mov word [fat_search_name], '..'
    call fat12_find_in_curdir
    jc .not_found
    test byte [found_attr], 0x10
    jz .not_found
    mov ax, [found_cluster]
    mov [cur_dir_cluster], ax
    or ax, ax
    jz .go_root
    ret

.go_root:
    mov word [cur_dir_cluster], 0
    mov byte [current_path_str], '\'
    mov byte [current_path_str + 1], 0
.done:
    ret

.search_sub:
    mov si, arg_word
    call format_dir_name_83
    call fat12_find_in_curdir
    jc .not_found
    test byte [found_attr], 0x10
    jz .not_dir

    mov ax, [found_cluster]
    mov [cur_dir_cluster], ax

    mov di, current_path_str
    mov byte [di], '\'
    inc di
    mov si, arg_word
.cp_path:
    lodsb
    or al, al
    jz .end_path
    stosb
    jmp .cp_path
.end_path:
    mov byte [di], 0
    ret

.not_found:
    mov si, msg_dir_not_found
    call bios_print_str
    ret
.not_dir:
    mov si, msg_not_a_dir
    call bios_print_str
    ret

fat12_make_dir:
    cmp byte [arg_word], 0
    je .err_name

    mov si, arg_word
    call format_dir_name_83

    call fat12_alloc_cluster
    jc .disk_full
    mov [new_dir_cluster], ax

    mov ax, KERNEL_SEG
    mov es, ax
    mov di, sector_buf
    mov cx, 512
    xor al, al
    rep stosb

    mov di, sector_buf
    mov cx, 11
    mov al, ' '
    rep stosb
    mov byte [sector_buf], '.'
    mov byte [sector_buf + 11], 0x10
    mov ax, [new_dir_cluster]
    mov word [sector_buf + 26], ax

    mov di, sector_buf + 32
    mov cx, 11
    mov al, ' '
    rep stosb
    mov word [sector_buf + 32], '..'
    mov byte [sector_buf + 32 + 11], 0x10
    mov ax, [cur_dir_cluster]
    mov word [sector_buf + 32 + 26], ax

    mov ax, [new_dir_cluster]
    sub ax, 2
    add ax, DATA_LBA
    mov bx, sector_buf
    call write_lba

    mov si, fat_search_name
    mov al, 0x10
    mov bx, [new_dir_cluster]
    call fat12_create_entry_in_curdir
    jc .disk_full

    mov si, msg_mkdir_ok
    call bios_print_str
    ret

.err_name:
    mov si, msg_syntax_err
    call bios_print_str
    ret
.disk_full:
    mov si, msg_disk_full
    call bios_print_str
    ret

fat12_delete_entry:
    cmp byte [arg_word], 0
    je .err_name

    mov si, arg_word
    call format_dir_name_83
    call fat12_find_in_curdir
    jnc .found_to_del

    mov si, arg_word
    call format_file_name_83
    call fat12_find_in_curdir
jc .not_found
.found_to_del:
mov ax, KERNEL_SEG
mov es, ax
mov ax, [found_dir_lba]
mov bx, sector_buf
call read_lba
mov si, sector_buf
add si, [found_dir_offset]
mov byte [si], 0xE5
mov ax, [found_dir_lba]
mov bx, sector_buf
call write_lba
mov ax, [found_cluster]
cmp ax, 2
jb .del_done
call fat12_free_chain
.del_done:
mov si, msg_del_ok
call bios_print_str
ret
.err_name:
mov si, msg_syntax_err
call bios_print_str
ret
.not_found:
mov si, msg_file_not_found
call bios_print_str
ret
fat12_alloc_cluster:
call load_fat_table
mov cx, 2
.scan:
cmp cx, 2800
jae .full
mov ax, cx
call get_fat_entry
or ax, ax
jz .found_free
inc cx
jmp .scan
.found_free:
mov ax, cx
mov dx, 0x0FFF
call set_fat_entry
call save_fat_table
mov ax, cx
clc
ret
.full:
stc
ret
fat12_free_chain:
push ax
call load_fat_table
pop ax
.loop:
cmp ax, 2
jb .save
cmp ax, 0x0FF8
jae .save
push ax
call get_fat_entry
mov bx, ax
pop ax
xor dx, dx
call set_fat_entry
mov ax, bx
jmp .loop
.save:
call save_fat_table
ret
load_fat_table:
mov ax, KERNEL_SEG
mov es, ax
mov bx, fat_table_buf
mov ax, FAT1_LBA
mov cx, FAT_SECTORS
.l: push ax
push cx
call read_lba
pop cx
pop ax
inc ax
add bx, 512
loop .l
ret
save_fat_table:
mov ax, KERNEL_SEG
mov es, ax
mov bx, fat_table_buf
mov ax, FAT1_LBA
mov cx, FAT_SECTORS
.s1:
push ax
push cx
call write_lba
pop cx
pop ax
inc ax
add bx, 512
loop .s1
mov bx, fat_table_buf
mov ax, FAT2_LBA
mov cx, FAT_SECTORS
.s2:
push ax
push cx
call write_lba
pop cx
pop ax
inc ax
add bx, 512
loop .s2
ret
get_fat_entry:
mov dx, ax
shr dx, 1
add dx, ax
mov si, fat_table_buf
add si, dx
mov dx, [si]
test ax, 1
jz .even
shr dx, 4
mov ax, dx
ret
.even:
and dx, 0x0FFF
mov ax, dx
ret
set_fat_entry:
push bx
push cx
mov bx, ax
shr bx, 1
add bx, ax
mov si, fat_table_buf
add si, bx
mov cx, [si]
test ax, 1
jz .even
and cx, 0x000F
shl dx, 4
or cx, dx
mov [si], cx
pop cx
pop bx
ret
.even:
and cx, 0xF000
and dx, 0x0FFF
or cx, dx
mov [si], cx
pop cx
pop bx
ret
fat12_create_entry_in_curdir:
mov [new_ent_attr], al
mov [new_ent_clust], bx
mov di, new_ent_name
mov cx, 11
rep movsb
call get_curdir_lba_range
.sec_loop:
push cx
push dx
mov ax, dx
mov bx, sector_buf
call read_lba
pop dx
mov si, sector_buf
mov cx, 16
.ent_loop:
cmp byte [si], 0x00
je .slot_found
cmp byte [si], 0xE5
je .slot_found
add si, 32
loop .ent_loop
pop cx
inc dx
loop .sec_loop
stc
ret
.slot_found:
pop cx
mov di, si
push di
mov cx, 32
xor al, al
rep stosb
pop di
mov si, new_ent_name
mov cx, 11
rep movsb
mov al, [new_ent_attr]
mov [di], al
mov ax, [new_ent_clust]
mov [di + 15], ax
mov ax, dx
mov bx, sector_buf
call write_lba
clc
ret
get_curdir_lba_range:
cmp word [cur_dir_cluster], 0
jne .sub
mov dx, ROOT_LBA
mov cx, ROOT_SECTORS
ret
.sub:
mov dx, [cur_dir_cluster]
sub dx, 2
add dx, DATA_LBA
mov cx, 2
ret
fat12_find_in_curdir:
mov ax, KERNEL_SEG
mov es, ax
call get_curdir_lba_range
.sec_loop:
push cx
push dx
mov ax, dx
mov bx, sector_buf
call read_lba
pop dx
mov si, sector_buf
mov cx, 16
.ent_loop:
cmp byte [si], 0x00
je .not_found_pop
cmp byte [si], 0xE5
je .next
test byte [si + 11], 0x08
jnz .next
push si
push cx
mov di, fat_search_name
mov cx, 11
repe cmpsb
pop cx
pop si
je .found
.next:
add si, 32
loop .ent_loop
pop cx
inc dx
loop .sec_loop
stc
ret
.found:
mov al, [si + 11]
mov [found_attr], al
mov ax, [si + 26]
mov [found_cluster], ax
mov ax, [si + 28]
mov [found_size], ax
mov [found_dir_lba], dx
sub si, sector_buf
mov [found_dir_offset], si
pop cx
clc
ret
.not_found_pop:
pop cx
stc
ret
fat12_run_program_in_curdir:
push si
.chk_dot:
lodsb
or al, al
jz .no_dot
cmp al, '.'
je .has_dot
jmp .chk_dot
.has_dot:
pop si
call format_dir_name_83
call fat12_load_and_run_83
ret
.no_dot:
pop si
push si
mov word [auto_ext_3], 'CO'
mov byte [auto_ext_3 + 2], 'M'
call format_auto_ext_83
call fat12_load_and_run_83
pop si
jnc .ok
mov word [auto_ext_3], 'EX'
mov byte [auto_ext_3 + 2], 'E'
call format_auto_ext_83
call fat12_load_and_run_83
.ok:
ret
format_auto_ext_83:
push ax
push cx
push si
push di
mov di, fat_search_name
mov cx, 11
mov al, ' '
rep stosb
mov di, fat_search_name
xor cx, cx
.nl:
lodsb
or al, al
jz .set_e
cmp cx, 8
jae .nl
stosb
inc cx
jmp .nl
.set_e:
mov di, fat_search_name + 8
mov ax, word [auto_ext_3]
mov [di], ax
mov al, [auto_ext_3 + 2]
mov [di + 2], al
pop di
pop si
pop cx
pop ax
ret
fat12_load_and_run_83:
call fat12_find_in_curdir
jc .not_found
test byte [found_attr], 0x10
jnz .not_found
call load_fat_table
mov ax, [found_cluster]
mov bx, 0x2010
mov es, bx
xor bx, bx
.cluster_loop:
cmp ax, 0x0FF8
jae .file_loaded
cmp ax, 2
jb .file_loaded
push ax
push bx
sub ax, 2
add ax, DATA_LBA
call read_lba
pop bx
pop ax
mov dx, es
add dx, 0x0020
mov es, dx
call get_fat_entry
jmp .cluster_loop
.file_loaded:
mov [saved_ss], ss
mov [saved_sp], sp
mov word [next_free_seg], 0x5000
mov ax, COM_SEG
mov es, ax
xor di, di
mov cx, 128
xor ax, ax
rep stosw
mov byte [es:0x0000], 0xCD
mov byte [es:0x0001], 0x20
mov word [es:0x0002], 0x8FFF
cmp byte [cs:arg_word], 0
je .psp_no_args
mov byte [es:0x0081], ' '
mov si, arg_word
mov di, 0x0082
mov cx, 1
.psp_cp_arg:
mov al, [cs:si]
or al, al
jz .psp_arg_done
mov [es:di], al
inc si
inc di
inc cx
cmp cx, 126
jb .psp_cp_arg
.psp_arg_done:
mov byte [es:di], 0x0D
mov [es:0x0080], cl
jmp .psp_args_ready
.psp_no_args:
mov byte [es:0x0080], 0
mov byte [es:0x0081], 0x0D
.psp_args_ready:
mov ax, 0x2010
mov ds, ax
cmp word [0x0000], 0x5A4D
je .launch_mz_exe
cli
mov ax, COM_SEG
mov ds, ax
mov es, ax
mov ss, ax
mov sp, 0xFFFE
push word 0x0000
sti
jmp COM_SEG:0x0100
.launch_mz_exe:
mov ax, [0x0008]
add ax, 0x2010
mov bx, ax
mov cx, [0x0006]
jcxz .reloc_done
mov si, [0x0018]
.reloc_loop:
mov di, [si]
mov ax, [si + 2]
add ax, bx
mov es, ax
add [es:di], bx
add si, 4
loop .reloc_loop
.reloc_done:
mov ax, [0x000E]
add ax, bx
mov dx, [0x0010]
mov cx, [0x0016]
add cx, bx
mov di, [0x0014]
push cx
push di
mov si, sp
mov bp, ss
cli
mov es, bp
mov cx, [es:si]
mov di, [es:si + 2]
mov ss, ax
mov sp, dx
push di
push cx
mov ax, COM_SEG
mov ds, ax
mov es, ax
sti
retf
.not_found:
stc
ret
fat12_print_curdir:
mov si, msg_dir_hdr
call bios_print_str
mov word [dir_file_count], 0
mov ax, KERNEL_SEG
mov es, ax
call get_curdir_lba_range
.sec_loop:
push cx
push dx
mov ax, dx
mov bx, sector_buf
call read_lba
pop dx
mov si, sector_buf
mov cx, 16
.entry_loop:
cmp byte [si], 0x00
je .done_all
cmp byte [si], 0xE5
je .next
test byte [si + 11], 0x08
jnz .next
push cx
push si
mov cx, 8
.p_name:
lodsb
mov ah, 0x0E
int 0x10
loop .p_name
mov al, ' '
mov ah, 0x0E
int 0x10
mov cx, 3
.p_ext:
lodsb
mov ah, 0x0E
int 0x10
loop .p_ext
mov si, msg_dir_sep
call bios_print_str
pop si
test byte [si + 11], 0x10
jz .is_file
push si
mov si, msg_dir_tag
call bios_print_str
pop si
jmp .cnt_inc
.is_file:
mov ax, [si + 28]
call print_dec_word
push si
mov si, msg_dir_bytes
call bios_print_str
pop si
.cnt_inc:
inc word [dir_file_count]
pop cx
.next:
add si, 32
loop .entry_loop
pop cx
inc dx
loop .sec_loop
jmp .footer
.done_all:
pop cx
.footer:
mov si, msg_dir_tot1
call bios_print_str
mov ax, [dir_file_count]
call print_dec_word
mov si, msg_dir_tot2
call bios_print_str
ret
fat12_scan_curdir_to_tc:
mov byte [left_count], 0
mov byte [left_idx], 0
mov ax, KERNEL_SEG
mov es, ax
call get_curdir_lba_range
.sec_loop:
push cx
push dx
mov ax, dx
mov bx, sector_buf
call read_lba
pop dx
mov si, sector_buf
mov cx, 16
.entry_loop:
cmp byte [si], 0x00
je .done_scan
cmp byte [si], 0xE5
je .next
test byte [si + 11], 0x08
jnz .next
cmp byte [left_count], 18
jae .done_scan
movzx bx, byte [left_count]
imul bx, 11
lea di, [tc_raw_names + bx]
push si
push cx
mov cx, 11
rep movsb
pop cx
pop si
movzx bx, byte [left_count]
mov al, [si + 11]
mov [tc_attrs + bx], al
imul bx, 16
lea di, [tc_disp_names + bx]
push si
push cx
test byte [si + 11], 0x10
jz .fmt_file
mov byte [di], '['
inc di
mov cx, 8
rep movsb
mov byte [di], ']'
mov byte [di + 1], 0
jmp .fmt_done
.fmt_file:
mov cx, 8
rep movsb
mov byte [di], '.'
inc di
mov cx, 3
rep movsb
mov byte [di], 0
.fmt_done:
pop cx
pop si
inc byte [left_count]
.next:
add si, 32
loop .entry_loop
pop cx
inc dx
dec cx
jnz .sec_loop
ret
.done_scan:
pop cx
ret
format_file_name_83:
push ax
push cx
push si
push di
mov di, fat_search_name
mov cx, 11
mov al, ' '
rep stosb
mov di, fat_search_name
xor cx, cx
.nl:
lodsb
or al, al
jz .ac
cmp al, '.'
je .ep
cmp cx, 8
jae .nl
stosb
inc cx
jmp .nl
.ac:
mov di, fat_search_name + 8
mov byte [di], 'C'
mov byte [di+1], 'O'
mov byte [di+2], 'M'
jmp .dn
.ep:
mov di, fat_search_name + 8
xor cx, cx
.el:
lodsb
or al, al
jz .dn
cmp cx, 3
jae .dn
stosb
inc cx
jmp .el
.dn:
pop di
pop si
pop cx
pop ax
ret
format_dir_name_83:
push ax
push cx
push si
push di
mov di, fat_search_name
mov cx, 11
mov al, ' '
rep stosb
mov di, fat_search_name
xor cx, cx
.nl:
lodsb
or al, al
jz .dn
cmp al, '.'
je .ep
cmp cx, 8
jae .nl
stosb
inc cx
jmp .nl
.ep:
mov di, fat_search_name + 8
xor cx, cx
.el:
lodsb
or al, al
jz .dn
cmp cx, 3
jae .dn
stosb
inc cx
jmp .el
.dn:
pop di
pop si
pop cx
pop ax
ret
read_lba:
push ax
push bx
push cx
push dx
mov [tmp_bx], bx
xor dx, dx
div word [k_spt]
inc dx
mov cl, dl
xor dx, dx
div word [k_heads]
mov ch, al
mov dh, dl
mov dl, [k_boot_drive]
mov bx, [tmp_bx]
mov ax, 0x0201
int 0x13
pop dx
pop cx
pop bx
pop ax
ret
write_lba:

or ax, ax
jz .skip_wr0
push ax
push bx
push cx
push dx
mov [tmp_bx], bx
xor dx, dx
div word [k_spt]
inc dx
mov cl, dl
xor dx, dx
div word [k_heads]
mov ch, al
mov dh, dl
mov dl, [k_boot_drive]
mov bx, [tmp_bx]
mov ax, 0x0301
int 0x13
pop dx
pop cx
pop bx
pop ax
.skip_wr0:
ret

main_ui_loop:
call draw_total_commander
.wait_key:
xor ax, ax
int 0x16
cmp ah, 0x48
je .key_up
cmp ah, 0x50
je .key_down
cmp al, 0x09
je .key_tab
cmp al, 0x0D
je .key_enter
cmp ah, 0x3F
je .install_hdd
cmp ah, 0x42
je .key_f8_delete
cmp ah, 0x44
je .exit_to_dos
cmp al, 0x1B
je .exit_to_dos
jmp .wait_key
.key_up:
cmp byte [active_panel], 0
jne main_ui_loop
cmp byte [left_idx], 0
je main_ui_loop
dec byte [left_idx]
jmp main_ui_loop
.key_down:
cmp byte [active_panel], 0
jne main_ui_loop
mov al, [left_idx]
inc al
cmp al, [left_count]
jae main_ui_loop
mov [left_idx], al
jmp main_ui_loop
.key_tab:
xor byte [active_panel], 1
jmp main_ui_loop
.key_enter:
cmp byte [active_panel], 0
jne main_ui_loop
cmp byte [left_count], 0
je main_ui_loop
movzx bx, byte [left_idx]
mov al, [tc_attrs + bx]
imul bx, 11
lea si, [tc_raw_names + bx]
mov di, fat_search_name
mov cx, 11
rep movsb
test al, 0x10
jnz .enter_dir
mov byte [arg_word], 0
mov byte [return_to_tc], 1
call fat12_load_and_run_83
jmp main_ui_loop
.enter_dir:
call fat12_find_in_curdir
jc main_ui_loop
mov ax, [found_cluster]
mov [cur_dir_cluster], ax
call fat12_scan_curdir_to_tc
jmp main_ui_loop
.key_f8_delete:
cmp byte [active_panel], 0
jne main_ui_loop
cmp byte [left_count], 0
je main_ui_loop
movzx bx, byte [left_idx]
imul bx, 11
lea si, [tc_raw_names + bx]
mov di, fat_search_name
mov cx, 11
rep movsb
call fat12_find_in_curdir
jc main_ui_loop
mov ax, KERNEL_SEG
mov es, ax
mov ax, [found_dir_lba]
mov bx, sector_buf
call read_lba
mov si, sector_buf
add si, [found_dir_offset]
mov byte [si], 0xE5
mov ax, [found_dir_lba]
mov bx, sector_buf
call write_lba
call verify_system_integrity
call fat12_scan_curdir_to_tc
jmp main_ui_loop
.install_hdd:
call install_to_hard_drive_ui
jmp main_ui_loop
.exit_to_dos:
mov ax, 0x0003
int 0x10
jmp dos_shell_loop

install_from_console:
mov si, msg_inst_ask
call bios_print_str
mov si, msg_crlf
call bios_print_str
xor ax, ax
int 0x16
cmp al, 'y'
je .run
cmp al, 'Y'
je .run
ret
.run:
call write_os_to_hdd
jc .err
mov si, msg_inst_ok
call bios_print_str
mov si, msg_crlf
call bios_print_str
ret
.err:
mov si, msg_inst_err
call bios_print_str
mov si, msg_crlf
call bios_print_str
ret
install_to_hard_drive_ui:
mov dh, 10
mov dl, 18
mov si, msg_inst_ask
mov bl, 0x4F
call print_str_at
xor ax, ax
int 0x16
cmp al, 'y'
je .do_install
cmp al, 'Y'
je .do_install
ret
.do_install:
call write_os_to_hdd
jc .inst_fail
mov dh, 12
mov dl, 18
mov si, msg_inst_ok
mov bl, 0x2F
call print_str_at
xor ax, ax
int 0x16
ret
.inst_fail:
mov dh, 12
mov dl, 18
mov si, msg_inst_err
mov bl, 0x4F
call print_str_at
xor ax, ax
int 0x16
ret
write_os_to_hdd:
mov ax, KERNEL_SEG
mov es, ax
mov bx, sector_buf
mov ah, 0x02
mov al, 1
mov ch, 0
mov cl, 1
mov dh, 0
mov dl, [k_boot_drive]
int 0x13
jc .fail
mov bx, hdd_mbr_buf
mov ah, 0x02
mov al, 1
mov ch, 0
mov cl, 1
mov dh, 0
mov dl, 0x80
int 0x13
jc .fail
mov si, hdd_mbr_buf + 0x1BE
mov di, sector_buf + 0x1BE
mov cx, 64
rep movsb
mov bx, sector_buf
mov ah, 0x03
mov al, 1
mov ch, 0
mov cl, 1
mov dh, 0
mov dl, 0x80
int 0x13
jc .fail
push es
mov ah, 0x08
mov dl, 0x80
int 0x13
pop es
jc .fail
and cx, 0x003F
mov [hdd_spt], cx
movzx dx, dh
inc dx
mov [hdd_heads], dx
mov cx, 850
mov ax, 1
.wr_loop:
push ax
push cx
mov bx, sector_buf
call read_lba
xor dx, dx
div word [hdd_spt]
inc dx
mov cl, dl
xor dx, dx
div word [hdd_heads]
mov ch, al
mov dh, dl
mov dl, 0x80
mov bx, sector_buf
mov ax, 0x0301
int 0x13
pop cx
pop ax
jc .fail
inc ax
loop .wr_loop
clc
ret
.fail:
stc
ret

setup_dos_interrupts:
cli
xor ax, ax
mov es, ax
mov word [es:0x0080], dos_exit_program
mov word [es:0x0082], KERNEL_SEG
mov word [es:0x0084], dos_int21_handler
mov word [es:0x0086], KERNEL_SEG
mov word [es:0x00BC], dummy_iret
mov word [es:0x00BE], KERNEL_SEG
sti
ret
dummy_iret:
iret
dos_int21_handler:
cmp ah, 0x01
je .func_01
cmp ah, 0x02
je .func_02
cmp ah, 0x06
je .func_06
cmp ah, 0x09
je .func_09
cmp ah, 0x0B
je .func_0B
cmp ah, 0x25
je .func_25
cmp ah, 0x2C
je .func_2C
cmp ah, 0x30
je .func_30
cmp ah, 0x35
je .func_35
cmp ah, 0x3C
je .func_3C
cmp ah, 0x3D
je .func_3D
cmp ah, 0x3E
je .func_3E
cmp ah, 0x3F
je .func_3F
cmp ah, 0x40
je .func_40
cmp ah, 0x42
je .func_42
cmp ah, 0x48
je .func_48
cmp ah, 0x4C
je dos_exit_program
jmp .dos_ok_iret
.func_01:
xor ax, ax
int 0x16
mov ah, 0x0E
int 0x10
iret
.func_02:
push ax
mov al, dl
mov ah, 0x0E
int 0x10
pop ax
iret
.func_06:
cmp dl, 0xFF
je .f06_in
push ax
mov al, dl
mov ah, 0x0E
int 0x10
pop ax
iret
.f06_in:
mov ah, 0x01
int 0x16
jz .f06_nokey
xor ax, ax
int 0x16
iret
.f06_nokey:
xor al, al
iret
.func_09:
push ax
push si
mov si, dx
.loop_09:
lodsb
cmp al, '$'
je .done_09
mov ah, 0x0E
int 0x10
jmp .loop_09
.done_09:
pop si
pop ax
iret
.func_0B:
mov ah, 0x01
int 0x16
jz .f0b_no
mov al, 0xFF
iret
.f0b_no:
xor al, al
iret
.func_25:
push bx
push es
xor bx, bx
mov es, bx
mov bl, al
shl bx, 2
cli
mov [es:bx], dx
mov [es:bx + 2], ds
sti
pop es
pop bx
iret
.func_2C:
push ax
xor ax, ax
int 0x1A
mov ch, cl
mov cl, dl
mov dh, dl
pop ax
iret
.func_30:
mov al, 5
mov ah, 0
xor bx, bx
xor cx, cx
iret
.func_35:
push ax
xor bx, bx
mov es, bx
mov bl, al
shl bx, 2
mov ax, [es:bx + 2]
mov bx, [es:bx]
mov es, ax
pop ax
iret

.func_3C:
push bx
push cx
push dx
push si
push di
push ds
push es
mov si, dx
mov ax, KERNEL_SEG
mov es, ax
mov di, open_name_buf
mov cx, 63
.c3c_fn:
lodsb
or al, al
jz .c3c_copied
cmp al, 'a'
jb .c3c_up
cmp al, 'z'
ja .c3c_up
sub al, 32
.c3c_up:
stosb
loop .c3c_fn
.c3c_copied:
mov byte [es:di], 0
mov ds, ax
xor bx, bx
.c3c_slot:
cmp bx, 4
jae .open_err
cmp byte [fh_used + bx], 0
je .c3c_slot_ok
inc bx
jmp .c3c_slot
.c3c_slot_ok:
push bx
mov si, open_name_buf
call format_dir_name_83
call fat12_find_in_curdir
jc .c3c_create_new
mov ax, [found_dir_lba]
cmp ax, ROOT_LBA
jb .c3c_err_pop
mov bx, sector_buf
call read_lba
mov si, sector_buf
add si, [found_dir_offset]
mov byte [si], 0xE5
mov ax, [found_dir_lba]
mov bx, sector_buf
call write_lba
mov ax, [found_cluster]
cmp ax, 2
jb .c3c_create_new
call fat12_free_chain
.c3c_create_new:
call fat12_alloc_cluster
pop bx
jc .open_err
mov [tmp_new_cl], ax
push bx
mov si, fat_search_name
mov al, 0x20
mov bx, [tmp_new_cl]
call fat12_create_entry_in_curdir
jc .c3c_err_pop
call fat12_find_in_curdir
jc .c3c_err_pop
pop bx
mov byte [fh_used + bx], 2
mov ax, bx
add ax, 5
mov [tmp_ret_ax], ax
shl bx, 1
mov ax, [tmp_new_cl]
mov [fh_start_cl + bx], ax
mov word [fh_size + bx], 0
mov word [fh_pos + bx], 0
mov ax, [found_dir_lba]
mov [fh_dir_lba + bx], ax
mov ax, [found_dir_offset]
mov [fh_dir_off + bx], ax
pop es
pop ds
pop di
pop si
pop dx
pop cx
pop bx
mov ax, [cs:tmp_ret_ax]
jmp .dos_ok_iret
.c3c_err_pop:
pop bx
jmp .open_err

.func_3D:
push bx
push cx
push dx
push si
push di
push ds
push es
mov si, dx
mov ax, KERNEL_SEG
mov es, ax
mov di, open_name_buf
mov cx, 63
.copy_fn:
lodsb
or al, al
jz .fn_copied
cmp al, 'a'
jb .no_up
cmp al, 'z'
ja .no_up
sub al, 32
.no_up:
stosb
loop .copy_fn
.fn_copied:
mov byte [es:di], 0
mov ds, ax
xor bx, bx
.find_slot:
cmp bx, 4
jae .open_err
cmp byte [fh_used + bx], 0
je .slot_ok
inc bx
jmp .find_slot
.slot_ok:
push bx
mov si, open_name_buf
mov di, si
.strip_sl:
lodsb
or al, al
jz .sl_done
cmp al, ''
je .upd_sl
cmp al, '/'
je .upd_sl
jmp .strip_sl
.upd_sl:
mov di, si
jmp .strip_sl
.sl_done:
mov si, di
call format_dir_name_83
call fat12_find_in_curdir
pop bx
jc .open_err
mov byte [fh_used + bx], 1
mov ax, bx
add ax, 5
mov [tmp_ret_ax], ax
shl bx, 1
mov ax, [found_cluster]
mov [fh_start_cl + bx], ax
mov ax, [found_size]
mov [fh_size + bx], ax
mov word [fh_pos + bx], 0
pop es
pop ds
pop di
pop si
pop dx
pop cx
pop bx
mov ax, [cs:tmp_ret_ax]
jmp .dos_ok_iret
.open_err:
pop es
pop ds
pop di
pop si
pop dx
pop cx
pop bx
mov ax, 0x0002
jmp .dos_err_iret

.func_3E:
cmp bx, 5
jb .dos_ok_iret
cmp bx, 8
ja .dos_ok_iret
push ax
push bx
push si
push ds
push es
mov ax, KERNEL_SEG
mov ds, ax
mov es, ax
sub bx, 5
cmp byte [fh_used + bx], 2
jne .c3e_done
mov byte [fh_used + bx], 0
shl bx, 1
mov ax, [fh_dir_lba + bx]
cmp ax, ROOT_LBA
jb .c3e_exit
push bx
mov bx, sector_buf
call read_lba
pop bx
mov si, sector_buf
add si, [fh_dir_off + bx]
mov ax, [fh_size + bx]
mov [si + 28], ax
mov word [si + 30], 0
mov ax, [fh_dir_lba + bx]
mov bx, sector_buf
call write_lba
jmp .c3e_exit
.c3e_done:
mov byte [fh_used + bx], 0
.c3e_exit:
pop es
pop ds
pop si
pop bx
pop ax
jmp .dos_ok_iret

.func_3F:
cmp bx, 5
jb .read_zero
cmp bx, 8
ja .read_zero
push bx
push cx
push dx
push si
push di
push ds
push es
mov [cs:user_buf_off], dx
mov [cs:user_buf_seg], ds
mov [cs:req_bytes], cx
mov ax, KERNEL_SEG
mov ds, ax
mov es, ax
sub bx, 5
cmp byte [fh_used + bx], 0
je .read_fail
shl bx, 1
mov ax, [fh_size + bx]
sub ax, [fh_pos + bx]
jbe .read_eof
cmp ax, [req_bytes]
jbe .cnt_ready
mov ax, [req_bytes]
.cnt_ready:
mov [actual_read], ax
or ax, ax
jz .read_eof
push bx
call load_fat_table
pop bx
mov cx, [actual_read]
xor di, di
.read_byte_loop:
mov ax, [fh_pos + bx]
xor dx, dx
mov si, 512
div si
mov [in_sec_off], dx
mov si, [fh_start_cl + bx]
.walk_cl:
or ax, ax
jz .cl_found
push ax
mov ax, si
call get_fat_entry
mov si, ax
pop ax
dec ax
jmp .walk_cl
.cl_found:
push bx
push cx
push di
mov ax, si
sub ax, 2
add ax, DATA_LBA
mov bx, sector_buf
call read_lba
pop di
pop cx
pop bx
mov si, sector_buf
add si, [in_sec_off]
mov al, [si]
push es
push di
mov es, [user_buf_seg]
add di, [user_buf_off]
mov [es:di], al
pop di
pop es
inc word [fh_pos + bx]
inc di
loop .read_byte_loop
mov ax, [actual_read]
mov [tmp_ret_ax], ax
pop es
pop ds
pop di
pop si
pop dx
pop cx
pop bx
mov ax, [cs:tmp_ret_ax]
jmp .dos_ok_iret
.read_eof:
pop es
pop ds
pop di
pop si
pop dx
pop cx
pop bx
.read_zero:
xor ax, ax
jmp .dos_ok_iret
.read_fail:
pop es
pop ds
pop di
pop si
pop dx
pop cx
pop bx
mov ax, 0x0005
jmp .dos_err_iret

.func_40:
cmp bx, 1
je .f40_print
cmp bx, 2
je .f40_print
cmp bx, 5
jb .read_zero
cmp bx, 8
ja .read_zero
push bx
push cx
push dx
push si
push di
push ds
push es
mov [cs:user_buf_off], dx
mov [cs:user_buf_seg], ds
mov [cs:req_bytes], cx
mov ax, KERNEL_SEG
mov ds, ax
mov es, ax
sub bx, 5
cmp byte [fh_used + bx], 0
je .read_fail
shl bx, 1
mov cx, [req_bytes]
or cx, cx
jz .w40_done
push bx
call load_fat_table
pop bx
; Пишем по 512 байт за кластер
mov word [cur_write_idx], 0
mov si, [fh_start_cl + bx]
.w40_chunk_loop:
; Копируем до 512 байт из буфера программы в sector_buf
mov di, sector_buf
push cx
mov cx, 512
xor al, al
rep stosb
pop cx
mov di, sector_buf
xor dx, dx                
.w40_fill_sec:
or cx, cx
jz .w40_flush_sec
cmp dx, 512
jae .w40_flush_sec
push es
mov es, [user_buf_seg]
push bx
mov bx, [user_buf_off]
add bx, [cur_write_idx]
mov al, [es:bx]
pop bx
pop es
mov [di], al
inc di
inc dx
inc word [cur_write_idx]
inc word [fh_pos + bx]
dec cx
jmp .w40_fill_sec
.w40_flush_sec:
push bx
push cx
push si
mov ax, si
sub ax, 2
add ax, DATA_LBA
mov bx, sector_buf
call write_lba
pop si
pop cx
pop bx
or cx, cx
jz .w40_update_size
; Нужен следующий кластер
push bx
push cx
push si
call fat12_alloc_cluster
mov dx, ax
pop si
pop cx
pop bx
jc .read_fail
push dx
mov ax, si
call set_fat_entry
call save_fat_table
pop si
jmp .w40_chunk_loop
.w40_update_size:
mov ax, [fh_pos + bx]
cmp ax, [fh_size + bx]
jbe .w40_done
mov [fh_size + bx], ax
.w40_done:
mov ax, [req_bytes]
mov [tmp_ret_ax], ax
pop es
pop ds
pop di
pop si
pop dx
pop cx
pop bx
mov ax, [cs:tmp_ret_ax]
jmp .dos_ok_iret
.f40_print:
push cx
push si
mov si, dx
jcxz .f40_done
.f40_loop:
lodsb
mov ah, 0x0E
int 0x10
loop .f40_loop
.f40_done:
pop si
pop ax
jmp .dos_ok_iret
; --- AH=42h: LSEEK ---
.func_42:
cmp bx, 5
jb .dos_err_iret
cmp bx, 8
ja .dos_err_iret
push bx
sub bx, 5
shl bx, 1
cmp al, 0
je .seek_0
cmp al, 1
je .seek_1
cmp al, 2
je .seek_2
pop bx
jmp .dos_err_iret
.seek_0:
mov [cs:fh_pos + bx], dx
jmp .seek_done
.seek_1:
add [cs:fh_pos + bx], dx
jmp .seek_done
.seek_2:
mov ax, [cs:fh_size + bx]
add ax, dx
mov [cs:fh_pos + bx], ax
.seek_done:
mov ax, [cs:fh_pos + bx]
xor dx, dx
pop bx
jmp .dos_ok_iret
; --- AH=48h: Выделение блока памяти ---
.func_48:
mov ax, [cs:next_free_seg]
add [cs:next_free_seg], bx
cmp word [cs:next_free_seg], 0x8F00
ja .mem_err
jmp .dos_ok_iret
.mem_err:
mov ax, 0x0008
mov bx, 0x1000
jmp .dos_err_iret
.dos_ok_iret:
push bp
mov bp, sp
and word [bp + 6], 0xFFFE
pop bp
iret
.dos_err_iret:
push bp
mov bp, sp
or word [bp + 6], 0x0001
pop bp
iret
dos_exit_program:
cli
mov ax, KERNEL_SEG
mov ds, ax
mov es, ax
mov ss, [saved_ss]
mov sp, [saved_sp]
sti
cmp byte [return_to_tc], 1
je .back_tc
mov si, msg_crlf
call bios_print_str
jmp dos_shell_loop
.back_tc:
mov ax, 0x0003
int 0x10
mov ah, 0x01
mov cx, 0x2607
int 0x10
call fat12_scan_curdir_to_tc
jmp main_ui_loop

split_cmd_and_arg:
mov si, cmd_buf
mov di, cmd_word
.w1:
lodsb
or al, al
jz .end_w1
cmp al, ' '
je .skip_sp
stosb
jmp .w1
.end_w1:
mov byte [di], 0
mov byte [arg_word], 0
ret
.skip_sp:
mov byte [di], 0
.sp_loop:
lodsb
cmp al, ' '
je .sp_loop
dec si
mov di, arg_word
.w2:
lodsb
or al, al
jz .end_w2
stosb
jmp .w2
.end_w2:
mov byte [di], 0
ret
bios_print_str:
push ax
push bx
push si
xor bx, bx
.next:
lodsb
or al, al
jz .done
mov ah, 0x0E
int 0x10
jmp .next
.done:
pop si
pop bx
pop ax
ret
print_dec_word:
push ax
push bx
push cx
push dx
xor cx, cx
mov bx, 10
.div_loop:
xor dx, dx
div bx
push dx
inc cx
or ax, ax
jnz .div_loop
.print_loop:
pop ax
add al, '0'
mov ah, 0x0E
int 0x10
loop .print_loop
pop dx
pop cx
pop bx
pop ax
ret
read_line_uppercase:
push es
mov ax, ds
mov es, ax
xor cx, cx
.loop:
xor ax, ax
int 0x16
cmp al, 0x0D
je .enter
cmp al, 0x08
je .backspace
cmp al, 0x20
jb .loop
cmp cx, 60
jae .loop
xor bx, bx
mov ah, 0x0E
int 0x10
cmp al, 'a'
jb .store
cmp al, 'z'
ja .store
sub al, 32
.store:
stosb
inc cx
jmp .loop
.backspace:
or cx, cx
jz .loop
dec di
dec cx
xor bx, bx
mov ah, 0x0E
mov al, 0x08
int 0x10
mov al, ' '
int 0x10
mov al, 0x08
int 0x10
jmp .loop
.enter:
mov byte [di], 0
mov si, msg_crlf
call bios_print_str
pop es
ret
strcmp:
push si
push di
.loop:
mov al, [si]
mov bl, [di]
cmp al, bl
jne .done
or al, al
jz .done
inc si
inc di
jmp .loop
.done:
pop di
pop si
ret

draw_total_commander:
push es
mov ax, VGA_SEG
mov es, ax
xor di, di
mov cx, 2000
mov ax, (ATTR_BG shl 8) or ' '
rep stosw
xor di, di
mov cx, 80
mov ax, (ATTR_HEADER shl 8) or ' '
rep stosw
mov dh, 0
mov dl, 2
mov si, ui_top_title
mov bl, ATTR_HEADER
call print_str_at
mov dh, 1
mov dl, 0
call draw_panel_box
mov dh, 1
mov dl, 40
call draw_panel_box
mov dh, 1
mov dl, 2
mov si, path_left
mov bl, ATTR_BORDER
call print_str_at
mov dh, 1
mov dl, 42
mov si, path_right
mov bl, ATTR_BORDER
call print_str_at
cmp byte [left_count], 0
je .empty_left
xor cx, cx
.draw_left_files:
cmp cl, [left_count]
jae .done_left_files
mov dh, 3
add dh, cl
mov dl, 2
mov bl, ATTR_BG
cmp byte [active_panel], 0
jne .no_l_cur
cmp cl, [left_idx]
jne .no_l_cur
mov bl, ATTR_CURSOR
.no_l_cur:
push cx
movzx bx, cl
imul bx, 16
lea si, [tc_disp_names + bx]
call print_str_at
pop cx
inc cl
jmp .draw_left_files
.empty_left:
mov dh, 3
mov dl, 2
mov si, msg_no_files
mov bl, ATTR_BG
call print_str_at
.done_left_files:
mov dh, 3
mov dl, 42
mov si, r_info1
mov bl, ATTR_BG
call print_str_at
mov dh, 4
mov dl, 42
mov si, r_info2
mov bl, ATTR_BG
call print_str_at
mov dh, 5
mov dl, 42
mov si, r_info3
mov bl, ATTR_BG
call print_str_at
mov di, 24 * 160
mov cx, 80
mov ax, (ATTR_STATUS shl 8) or ' '
rep stosw
mov dh, 24
mov dl, 1
mov si, ui_bottom_keys
mov bl, ATTR_STATUS
call print_str_at
pop es
ret
draw_panel_box:
pusha
mov bl, ATTR_BORDER
mov al, 0xC9
call put_char_at
mov cx, 38
inc dl
.top_line:
mov al, 0xCD
call put_char_at
inc dl
loop .top_line
mov al, 0xBB
call put_char_at
sub dl, 39
mov cx, 21
.side_lines:
inc dh
mov al, 0xBA
call put_char_at
add dl, 39
call put_char_at
sub dl, 39
loop .side_lines
inc dh
mov al, 0xC8
call put_char_at
mov cx, 38
inc dl
.bot_line:
mov al, 0xCD
call put_char_at
inc dl
loop .bot_line
mov al, 0xBC
call put_char_at
popa
ret
put_char_at:
push ax
push bx
push dx
push di
push es
mov di, VGA_SEG
mov es, di
push ax
mov al, dh
mov ah, 80
mul ah
xor dh, dh
add ax, dx
shl ax, 1
mov di, ax
pop ax
mov ah, bl
stosw
pop es
pop di
pop dx
pop bx
pop ax
ret
print_str_at:
push ax
push dx
push si
.next_ch:
lodsb
or al, al
jz .done
call put_char_at
inc dl
jmp .next_ch
.done:
pop si
pop dx
pop ax
ret

k_boot_drive        db 0
k_spt               dw 18
k_heads             dw 2
hdd_spt             dw 63
hdd_heads           dw 16
saved_ss            dw 0
saved_sp            dw 0
return_to_tc        db 0
tmp_bx              dw 0
dir_file_count      dw 0
cur_dir_cluster     dw 0
current_path_str    db '', 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
sys_dir_name        db 'SYSTEM     '
found_attr          db 0
found_cluster       dw 0
found_size          dw 0
found_dir_lba       dw 0
found_dir_offset    dw 0
new_dir_cluster     dw 0
new_ent_attr        db 0
new_ent_clust       dw 0
new_ent_name        rb 11
auto_ext_3          db 'COM'
fh_used             db 0, 0, 0, 0
fh_start_cl         dw 0, 0, 0, 0
fh_size             dw 0, 0, 0, 0
fh_pos              dw 0, 0, 0, 0
fh_dir_lba          dw 0, 0, 0, 0
fh_dir_off          dw 0, 0, 0, 0
tmp_new_cl          dw 0
tmp_ret_ax          dw 0
user_buf_off        dw 0
user_buf_seg        dw 0
req_bytes           dw 0
actual_read         dw 0
in_sec_off          dw 0
cur_write_idx       dw 0
next_free_seg       dw 0x5000
dos_banner          db 'OneFreedomOS DOS Edition [Version 0.5.0 - Full File R/W + PSP]', 13, 10
db '(C) 2026 OneFreedomOS Project. Type HELP for commands.', 13, 10, 13, 10, 0
msg_crlf            db 13, 10, 0
s_help              db 'HELP', 0
s_ver               db 'VER', 0
s_cls               db 'CLS', 0
s_dir               db 'DIR', 0
s_cd                db 'CD', 0
s_cd_dotdot         db 'CD..', 0
s_mkdir             db 'MKDIR', 0
s_md                db 'MD', 0
s_del               db 'DEL', 0
s_rmdir             db 'RMDIR', 0
s_rd                db 'RD', 0
s_tc                db 'TC', 0
s_nc                db 'NC', 0
s_install           db 'INSTALL', 0
msg_bad_cmd         db 'Bad command or file name', 13, 10, 0
msg_dir_not_found   db 'Invalid directory', 13, 10, 0
msg_not_a_dir       db 'Not a directory', 13, 10, 0
msg_file_not_found  db 'File or directory not found', 13, 10, 0
msg_syntax_err      db 'Required parameter missing', 13, 10, 0
msg_disk_full       db 'Disk full or directory limit reached', 13, 10, 0
msg_mkdir_ok        db 'Directory created.', 13, 10, 0
msg_del_ok          db 'Deleted.', 13, 10, 0
msg_ver             db 'OneFreedomOS DOS Kernel v0.5 (FAT12 R/W + COM/EXE + PSP Args)', 13, 10, 0
msg_help            db 'DOS Commands:', 13, 10
db '  DIR           - List files and folders', 13, 10
db '  CD       - Enter folder (CD .. or CD \ to go back)', 13, 10
db '  MKDIR    - Create new directory', 13, 10
db '  DEL     - Delete file or directory', 13, 10
db '  TC / NC       - Open Total Commander (F8 deletes item)', 13, 10
db '   [ARG]  - Run .COM/.EXE with command line arguments', 13, 10
db '  INSTALL       - Install OS + Games to Hard Drive (0x80)', 13, 10
db '  VER / CLS     - Version / Clear screen', 13, 10, 0
msg_dir_hdr         db ' Volume in drive is ONEFREEDOM', 13, 10, 13, 10, 0
msg_dir_sep         db '    ', 0
msg_dir_tag         db '', 13, 10, 0
msg_dir_bytes       db ' bytes', 13, 10, 0
msg_dir_tot1        db 13, 10, '        ', 0
msg_dir_tot2        db ' item(s)', 13, 10, 0
bsod_line1          db '*** FATAL SYSTEM ERROR: CRITICAL OS DIRECTORY MISSING ***', 0
bsod_line2          db 'System folder "\SYSTEM" (System32 equivalent) was deleted!', 0
bsod_line3          db 'Kernel integrity check failed. System halted to prevent damage.', 0
bsod_line4          db 'STOP: 0x0000007B (SYSTEM_DIR_DESTROYED_BY_USER)', 0
bsod_line5          db 'Reinstall OneFreedomOS or rebuild image to recover.', 0
active_panel        db 0
left_idx            db 0
left_count          db 0
ui_top_title        db 'OneFreedomOS DOS v0.5 | Total Commander (FAT12)', 0
ui_bottom_keys      db 'Enter: Open/Run | F5: Install | F8: Delete | F10/Esc: DOS Shell', 0
path_left           db ' FAT12 BROWSER ', 0
path_right          db ' SYSTEM STATUS ', 0
msg_no_files        db '', 0
r_info1             db 'FAT12 R/W + PSP: READY', 0
r_info2             db 'F8 = Delete File/Folder', 0
r_info3             db 'Warning: Do not del SYSTEM', 0
msg_inst_ask        db ' Install OneFreedomOS 0.5 to HDD (0x80)? [Y/N] ', 0
msg_inst_ok         db ' Success! Reboot without floppy. Press key...   ', 0
msg_inst_err        db ' Error writing to HDD 0x80! Press any key...    ', 0
fat_search_name     rb 12
open_name_buf       rb 64
cmd_buf             rb 64
cmd_word            rb 32
arg_word            rb 32
tc_raw_names        rb 18 * 11
tc_disp_names       rb 18 * 16
tc_attrs            rb 18
sector_buf          rb 512
hdd_mbr_buf         rb 512
fat_table_buf       rb 4608
times 15872 - ($ - $$) db 0
