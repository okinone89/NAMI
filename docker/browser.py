"""Exercise both stores and both transfer directions with isolated app instances."""
from contextlib import contextmanager, ExitStack
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

from startup import postgres_settings, running_api


@contextmanager
def app(provider):
    with TemporaryDirectory() as tmp, ExitStack() as stack:
        directory = Path(tmp)
        if provider == "postgres":
            settings = stack.enter_context(postgres_settings(directory))
        else:
            settings = {"Database__Provider": "SQLite", "Database__File": str(directory / "test.db")}
        settings["ASPNETCORE_ENVIRONMENT"] = "Development"
        yield stack.enter_context(running_api(directory, settings))


def test(source, destination=None):
    label = f"{source}-to-{destination}" if destination else source
    print(f"Browser suite: {label}", flush=True)
    with ExitStack() as stack:
        env = dict(os.environ, NAMI_TEST_ORIGIN=stack.enter_context(app(source)))
        args = ["npm", "test", "--", "--config=playwright.ci.config.ts",
                f"--output=../artifacts/{label}", "--reporter=list"]
        if destination:
            env["NAMI_TEST_TRANSFER_DESTINATION"] = stack.enter_context(app(destination))
            args.append("plan-packages.spec.ts")
        subprocess.run(args, cwd="frontend", env=env, check=True)


test("sqlite")
test("postgres")
test("sqlite", "postgres")
test("postgres", "sqlite")
