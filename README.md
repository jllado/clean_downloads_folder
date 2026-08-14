# clean_downloads_folder

Delete files older than 30 days from `~/Downloads`, remove empty directories, and show desktop notifications before and after deletion.

## Notifications

The daily job sends:

- one notification listing files that will be deleted in seven days
- one notification listing files that were deleted during the current run

Paths are displayed relative to `~/Downloads`, and no notification is sent when the corresponding list is empty. Advance notifications use the exact daily seven-day warning window and are not backfilled if that run is missed.

Notifications require `notify-send`. On Ubuntu, install it with:

```bash
sudo apt install libnotify-bin
```

## Install

Run:

```bash
bash install.sh
```

The installer:

- installs `clean_downloads.sh` to `/usr/local/bin/clean_downloads.sh`
- creates the user-level `anacron` directories under `~/.local`
- adds an hourly `crontab` entry to run `anacron`
- adds an `anacrontab` job that runs the cleanup script every day

The script deletes files permanently.

## What Gets Installed

Installed script:

```text
/usr/local/bin/clean_downloads.sh
```

Hourly `crontab` entry:

```cron
0 * * * * /usr/sbin/anacron -s -t "${HOME}/.local/etc/anacrontab" -S "${HOME}/.local/var/spool/anacron"
```

User `anacrontab` entry:

```text
1       10      clean.downloads /usr/local/bin/clean_downloads.sh
```

## Manual Setup

If you do not want to use `install.sh`, run:

```bash
sudo cp clean_downloads.sh /usr/local/bin/clean_downloads.sh
sudo chmod a+x /usr/local/bin/clean_downloads.sh

mkdir -p ~/.local/var/spool/anacron
mkdir -p ~/.local/etc
cp /etc/anacrontab ~/.local/etc/anacrontab
```

Then add this line to your `crontab`:

```cron
0 * * * * /usr/sbin/anacron -s -t "${HOME}/.local/etc/anacrontab" -S "${HOME}/.local/var/spool/anacron"
```

And add this line to `~/.local/etc/anacrontab`:

```text
1       10      clean.downloads /usr/local/bin/clean_downloads.sh
```
