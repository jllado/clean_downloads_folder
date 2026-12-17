import os
import subprocess
import tempfile
import time
import unittest
from pathlib import Path


SCRIPT = Path(__file__).resolve().parents[1] / "clean_downloads.sh"


class CleanupNotifications(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.home = Path(temporary.name)
        self.downloads = self.home / "Downloads"
        self.downloads.mkdir()
        self.bin = self.home / "bin"
        self.bin.mkdir()
        self.notifications = self.home / "notifications"
        self.notifications.touch()
        self.stub("notify-send", 'printf "%s\\n" "$@" >> "$HOME/notifications"')
        self.stub("logger", 'printf "%s\\n" "$@" >> "$HOME/journal"')

    def stub(self, name, body):
        command = self.bin / name
        command.write_text(f"#!/bin/sh\n{body}\n")
        command.chmod(0o755)

    def file(self, name, age):
        path = self.downloads / name
        path.touch()
        timestamp = time.time() - age * 86400
        os.utime(path, (timestamp, timestamp))
        return path

    def cleanup(self):
        env = dict(os.environ, HOME=str(self.home), PATH=f"{self.bin}:/usr/bin:/bin")
        result = subprocess.run([SCRIPT], env=env, capture_output=True, text=True)
        return result.returncode, self.notifications.read_text()

    def test_success_and_quiet_run(self):
        warning = self.file("due soon", 24)
        expired = self.file("expired", 32)
        status, notices = self.cleanup()
        self.assertEqual(status, 0)
        self.assertIn("in 7 days\ndue soon", notices)
        self.assertIn("files deleted\nexpired", notices)
        self.assertNotIn("failed", notices)
        self.assertFalse(expired.exists())
        warning.unlink()
        self.notifications.write_text("")
        self.assertEqual(self.cleanup(), (0, ""))

    def test_large_warning_lists_use_a_file_count(self):
        for index in range(700):
            self.file("é" * 100 + str(index), 24)
        status, notices = self.cleanup()
        self.assertEqual(status, 0)
        self.assertIn(f"700 files in {self.downloads}", notices)

    def test_partial_deletion_reports_both_results(self):
        locked = self.file("locked", 32)
        removed = self.file("removable", 32)
        self.stub("rm", 'if [ "$3" = "$HOME/Downloads/locked" ]; then exit 1; fi\nexec /usr/bin/rm "$@"')
        status, notices = self.cleanup()
        self.assertNotEqual(status, 0)
        self.assertTrue(locked.exists())
        self.assertFalse(removed.exists())
        self.assertIn("files deleted\nremovable", notices)
        self.assertEqual(notices.count("Downloads cleanup failed"), 1)
        self.assertIn("locked", notices.split("Downloads cleanup failed")[1])

    def test_failed_scan_reaches_desktop(self):
        self.stub("find", 'if [ "$5" = "+30" ]; then exit 1; fi\nexec /usr/bin/find "$@"')
        status, notices = self.cleanup()
        self.assertNotEqual(status, 0)
        self.assertIn("--urgency=critical\nDownloads cleanup failed", notices)

    def test_unavailable_desktop_leaves_a_journal_entry(self):
        self.file("expired", 32)
        self.stub("notify-send", "exit 1")
        status, _ = self.cleanup()
        self.assertNotEqual(status, 0)
        self.assertIn("notification", (self.home / "journal").read_text().lower())


if __name__ == "__main__":
    unittest.main()
