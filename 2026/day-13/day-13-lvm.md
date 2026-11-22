# Linux Volume Management - LVM (Day 13)

Ubuntu 22.04 on WSL2. I don't have a spare disk, so I made a fake 1 GB disk from a file (a loop device) and practiced LVM on that. Nothing on my real disk gets touched.

---

## What is LVM (in simple words)

Normally a disk is split into fixed partitions, and changing their size later is painful. LVM adds a layer in between so I can grow storage without stopping anything.

```
disk (/dev/loop0)
   -> Physical Volume (PV)   the disk, prepared for LVM
   -> Volume Group (VG)      a pool of space made from one or more PVs
   -> Logical Volume (LV)    a piece of the pool that I format and mount, like a partition
```

If the LV gets full, I take more space from the VG. If the VG gets full, I add another disk to it.

---

## Setup: root user, LVM tools and a fake disk

```bash
sudo -i
apt install lvm2 -y
dd if=/dev/zero of=/tmp/disk1.img bs=1M count=1024
losetup -fP /tmp/disk1.img
losetup -a
```

Why I used these:
- `sudo -i` - become root, every LVM command needs it
- `apt install lvm2` - gives the `pvcreate`, `vgcreate`, `lvcreate` commands
- `dd` - makes a 1 GB file full of zeros (1M x 1024)
- `losetup -fP` - turns that file into a disk device like `/dev/loop0`
- `losetup -a` - shows which loop device it got

![setup](Screenshot/01-setup.png)

lvm2 was already installed, and dd made a 1 GB file in 0.27 seconds.
But `losetup -a` shows the same disk1.img on **two** devices, loop0 and loop1. `losetup -f` takes a new free device every time it runs, so the file got attached twice. That caused a problem in Task 2.

---

## Task 1: Check current storage

```bash
lsblk
lsblk -f
pvs
vgs
lvs
df -hT
```

Why I used these:
- `lsblk` - all disks and partitions as a tree
- `lsblk -f` - same tree, plus the file system type of each one
- `pvs`, `vgs`, `lvs` - the LVM layers, all should be empty right now
- `df -hT` - space used on mounted disks, `-T` adds the file system type

Always look before creating anything. `pvcreate` wipes whatever is on the disk, so it must only ever run on the empty loop disk.

![current storage](Screenshot/02-check-storage.png)

loop0 and loop1 show up as 1 GB disks with no file system. sda to sdd are WSL's own disks (sdd is my Linux root `/`, sdc is swap), so I didn't touch those.
pvs, vgs and lvs printed nothing, so there was no LVM yet.

---

## Task 2: Create Physical Volume

```bash
pvcreate /dev/loop0
pvs
losetup -a
losetup -d /dev/loop1
pvs
```

Why I used these:
- `pvcreate` - marks the disk so LVM can use it
- `losetup -a` + `losetup -d` - to find and remove the duplicate loop device (see below)

![pv](Screenshot/03-pv.png)

The PV got created, but `pvs` warned `Not using device /dev/loop1` because both loop0 and loop1 pointed to the same disk1.img, so LVM saw the same PV twice.
I detached the extra one with `losetup -d /dev/loop1`, and the next `pvs` was clean: one PV, 1 GB, all free.

---

## Task 3: Create Volume Group

```bash
vgcreate devops-vg /dev/loop0
vgs
```

Why I used these:
- `vgcreate` - makes a pool called devops-vg from the PV

![vg](Screenshot/04-vg.png)

devops-vg has 1 PV and 0 LVs, size 1020 MB. 4 MB less than the disk, because LVM keeps a little space for its own info.

---

## Task 4: Create Logical Volume

```bash
lvcreate -L 500M -n app-data devops-vg
lvs
```

Why I used these:
- `-L 500M` - the size, `-n app-data` - the name

![lv](Screenshot/05-lv.png)

app-data got created with 500 MB. The `a` in `-wi-a-----` means it's active.

---

## Task 5: Format and mount

```bash
mkfs.ext4 /dev/devops-vg/app-data
mkdir -p /mnt/app-data
mount /dev/devops-vg/app-data /mnt/app-data
df -h /mnt/app-data
echo "data before resize" > /mnt/app-data/test.txt
lsblk
```

Why I used these:
- `mkfs.ext4` - puts a file system on it, without this I can't store files
- `mkdir` + `mount` - connects it to a folder, so `/mnt/app-data` is now this volume (Day 7: `/mnt` is for mount points)
- the `echo` - a test file, to check later that resizing doesn't delete data
- `lsblk` - shows the whole tree

![format and mount](Screenshot/06-mount.png)

`df` shows 452 MB and not 500, because ext4 keeps some space for its own tables and the journal.
`lsblk` shows the chain loop0 -> devops--vg-app--data (type lvm) -> /mnt/app-data. The `--` in the name is how device-mapper writes a `-`.

---

## Task 6: Extend the volume

```bash
lvextend -L +200M /dev/devops-vg/app-data
resize2fs /dev/devops-vg/app-data
df -h /mnt/app-data
cat /mnt/app-data/test.txt
```

Why I used these:
- `lvextend -L +200M` - takes 200 MB more from the pool
- `resize2fs` - makes the file system use the new space. Without it `df` still shows the old size
- `cat` - my test file should still be there

![extend](Screenshot/07-extend.png)

The LV went from 500 MB to 700 MB, and resize2fs did an "on-line resize", so the volume stayed mounted the whole time. `df` went from 452M to 637M.
`cat` still prints "data before resize", so growing the volume didn't touch my data.

Shortcut: `lvextend -r -L +200M ...` does both steps in one go, `-r` runs the resize for me.

---

## Extra: add a second disk to the pool (this one failed)

```bash
dd if=/dev/zero of=/tmp/disk2.img bs=1M count=512
losetup -fP /tmp/disk2.img
losetup -a
pvcreate /dev/loop1
vgextend devops-vg /dev/loop1
vgs
lvextend -r -l +100%FREE /dev/devops-vg/app-data
df -h /mnt/app-data
cat /mnt/app-data/test.txt
```

Why I used these:
- `vgextend` - adds a new disk to the same pool
- `-l +100%FREE` - give the volume all the free space left in the pool, `-r` resizes the file system too

![add disk](Screenshot/08-add-disk.png)

disk2.img was attached twice too, on loop1 **and** loop2, and I didn't remove the extra one, so `vgextend` failed with `Cannot use device /dev/loop1 with duplicates`.
`vgs` shows a second problem: the pool already has 2 PVs and one is "missing", with a different id than the new PV. So disk2.img was already in the pool from an earlier run, and running `dd` on it again wiped it. That's why `lvextend` refused with `Cannot change VG devops-vg while PVs are missing`. My volume stayed at 637M and test.txt was still safe.

---

## Clean up

```bash
umount /mnt/app-data
lvremove -y /dev/devops-vg/app-data
vgremove devops-vg
pvremove /dev/loop0 /dev/loop1
losetup -d /dev/loop0
losetup -d /dev/loop1
rm /tmp/disk1.img /tmp/disk2.img
```

![cleanup](Screenshot/09-cleanup.png)

`umount` and `lvremove` worked. But because the VG was broken from the extra step, `vgremove` failed and so did `pvremove /dev/loop0`.
Then I detached loop0 and loop1 and deleted both files. The VG info was stored inside disk1.img, so it's gone with the file. loop2 was still attached to the deleted file. This detaches it and checks that nothing is left:

```bash
losetup -d /dev/loop2
losetup -a
pvs
vgs
```

---

## Problems I hit

| Problem | Why | Fix |
|---|---|---|
| `pvs` warned `Not using device /dev/loop1` | the same file was attached twice, `losetup -f` uses a new device on every run | `losetup -a` to see it, `losetup -d` to remove the extra one |
| `vgextend` said `Cannot use device /dev/loop1 with duplicates` | same thing with disk2.img (loop1 + loop2), and I didn't check first | always run `losetup -a` and remove duplicates before `pvcreate` |
| `lvextend` said `Cannot change VG while PVs are missing` | disk2.img was already in the pool and `dd` overwrote it | `vgreduce --removemissing devops-vg` drops the missing PV, or start fresh |
| `vgremove` and `pvremove` failed | the VG was still broken | detached the loop devices and deleted the files, the VG info lived inside them |

Before attaching a file, check if it's already attached:

```bash
losetup -j /tmp/disk1.img
```

No output means it's free. If it prints a device, use that one and don't run `losetup -f` again.

---

## Commands Used

| Command | What it does |
|---|---|
| `sudo -i` | become root |
| `apt install lvm2` | installs the LVM tools |
| `dd if=/dev/zero of=file bs=1M count=1024` | makes a 1 GB empty file |
| `losetup -fP file` | attaches the file as a loop disk |
| `losetup -a` | lists loop disks and their files |
| `losetup -d /dev/loopX` | detaches a loop disk |
| `lsblk` / `lsblk -f` | disks as a tree, with file system type |
| `df -h` / `df -hT` | space on mounted disks |
| `pvcreate` / `pvs` | makes and lists Physical Volumes |
| `vgcreate` / `vgs` | makes and lists Volume Groups |
| `vgextend` | adds a disk to a Volume Group |
| `lvcreate -L 500M -n name vg` | makes a Logical Volume |
| `lvs` | lists Logical Volumes |
| `mkfs.ext4` | puts a file system on the volume |
| `mount` / `umount` | connects / disconnects the volume to a folder |
| `lvextend -L +200M` | grows the volume |
| `resize2fs` | grows the file system to match |
| `lvremove` / `vgremove` / `pvremove` | removes LV, VG, PV |

## What I Learned

- LVM has 3 layers: the disk becomes a PV, PVs make a pool (VG), and I cut volumes (LV) out of the pool
- A volume can grow while it's mounted and in use: `lvextend` + `resize2fs`, and my test file was never touched
- Growing the LV is not enough, the file system has to be grown too, otherwise `df` still shows the old size
- Check before every step. Running `dd` again on a disk that was already in the pool broke the whole VG, and on a real server that would be lost data
