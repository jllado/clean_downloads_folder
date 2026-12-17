import os
import subprocess
import tempfile
import unittest
from pathlib import Path


INSTALLER = Path(__file__).resolve().parents[1] / "install.sh"


class CleanupInstallation(unittest.TestCase):
    def test_migrates_user_schedule_once(self):
        with tempfile.TemporaryDirectory() as directory:
            home = Path(directory)
            tab = home / ".local/etc/anacrontab"
            tab.parent.mkdir(parents=True)
            tab.write_text(
                "HOME=/root\nLOGNAME=root\n"
                "1 5 cron.daily run-parts --report /etc/cron.daily\n"
                "1 10 clean.downloads /usr/local/bin/clean_downloads.sh\n"
                "1 15 personal /usr/bin/true\n"
            )
            cron = home / "jobs"
            cron.write_text("0 1 * * * /usr/bin/true\n")
            crontab = home / "crontab"
            crontab.write_text(
                '#!/bin/sh\nif [ "$1" = -l ]; then cat "$HOME/jobs"; else cp "$1" "$HOME/jobs"; fi\n'
            )
            crontab.chmod(0o755)
            env = dict(os.environ, HOME=directory, PATH=f"{home}:/usr/bin:/bin")
            subprocess.run([INSTALLER], env=env, check=True, capture_output=True)
            second = subprocess.run([INSTALLER], env=env, check=True, capture_output=True)
            self.assertEqual(second.stdout, b"")
            self.assertTrue(os.access(home / ".local/bin/clean_downloads.sh", os.X_OK))
            self.assertEqual(tab.read_text().splitlines(), [
                '1       10      clean.downloads "$HOME/.local/bin/clean_downloads.sh"',
                "1 15 personal /usr/bin/true",
            ])
            self.assertIn("0 1 * * * /usr/bin/true", cron.read_text())
            self.assertEqual(cron.read_text().count("/usr/sbin/anacron"), 1)
