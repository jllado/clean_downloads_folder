# clean_downloads_folder

Delete files older than 30 days from `~/Downloads`, remove empty subdirectories, and show desktop notifications before and after deletion.

## Notifications

The daily job sends:

- one notification listing files that will be deleted in seven days
- one notification listing files that were deleted during the current run
- one critical notification explaining any scan, deletion, or notification failures

The file lists use paths relative to `~/Downloads`. If the list exceeds the Linux argument size limit, the notification shows the file count instead. A successful run with nothing to report stays silent. Advance notifications use the exact daily seven-day warning window and are not backfilled if that run is missed.

If some files are deleted and others fail, you receive both the deletion list and the failure alert. The job also exits with a failure status and records the reason in the system journal. You can check it even if the desktop was unavailable with `journalctl -t clean-downloads`.

On Ubuntu, install the scheduler and desktop notification tools with the following command.

```bash
sudo apt install cron anacron libnotify-bin
```

## Install

Run the installer as your regular user.

```bash
bash install.sh
```

The installer:

- installs `clean_downloads.sh` to `~/.local/bin/clean_downloads.sh`
- creates the user-level `anacron` directories under `~/.local`
- adds an hourly `crontab` entry to run `anacron`
- places the daily cleanup first in the user `anacrontab` so it inherits your home directory from cron

Rerunning the installer migrates the old system-wide cleanup job and removes the copied root settings and system jobs. Other custom jobs are preserved.

The script deletes files permanently. After a repair, the next daily run includes overdue files. Preview them first with `find "$HOME/Downloads" -type f -mtime +30 -print`.

## What Gets Installed

Installed script:

```text
~/.local/bin/clean_downloads.sh
```

Hourly `crontab` entry:

```cron
0 * * * * /usr/sbin/anacron -s -t "${HOME}/.local/etc/anacrontab" -S "${HOME}/.local/var/spool/anacron"
```

User `anacrontab` entry:

```text
1       10      clean.downloads "$HOME/.local/bin/clean_downloads.sh"
```

## Manual Setup

If you do not want to use `install.sh`, run:

```bash
install -Dm755 clean_downloads.sh ~/.local/bin/clean_downloads.sh

mkdir -p ~/.local/var/spool/anacron
mkdir -p ~/.local/etc
touch ~/.local/etc/anacrontab
```

Then add this line to your `crontab`:

```cron
0 * * * * /usr/sbin/anacron -s -t "${HOME}/.local/etc/anacrontab" -S "${HOME}/.local/var/spool/anacron"
```

Place this line first in `~/.local/etc/anacrontab`, before any environment assignments:

```text
1       10      clean.downloads "$HOME/.local/bin/clean_downloads.sh"
```
