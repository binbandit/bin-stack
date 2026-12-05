import os
from pathlib import Path
import subprocess
import tempfile
import unittest


REPO = Path(__file__).resolve().parents[2]


class LinkSkillsTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="bin-stack home ")
        self.addCleanup(self.temp.cleanup)
        self.skills = Path(self.temp.name) / ".agents/skills"

    def run_script(self, *names, check=True):
        env = {**os.environ, "HOME": self.temp.name}
        return subprocess.run(
            [str(REPO / "scripts/link-skills.sh"), *names],
            capture_output=True, text=True, check=check, env=env,
        )

    def test_skips_opt_in_skills_unless_named(self):
        self.run_script()

        self.assertEqual((self.skills / "arena").resolve(), REPO / "skills/arena")
        self.assertFalse((self.skills / "herdr").exists())

        self.run_script("herdr")

        self.assertEqual((self.skills / "herdr").resolve(), REPO / "skills/herdr")

    def test_rejects_unknown_skill(self):
        self.assertNotEqual(self.run_script("nope", check=False).returncode, 0)
        self.assertFalse(self.skills.exists())


if __name__ == "__main__":
    unittest.main()
