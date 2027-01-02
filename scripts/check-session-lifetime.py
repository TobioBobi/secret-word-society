"""Exercise Android task lifetime against an installed standard debug APK.

Use a disposable emulator: the test changes display timeout and clears app data.
"""

import argparse
import json
import re
import subprocess
import time
import xml.etree.ElementTree as ET

PACKAGE = "com.example.secret_word_society"
ACTIVITY = PACKAGE + "/.MainActivity"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--serial", required=True)
    parser.add_argument("--adb", default="adb")
    args = parser.parse_args()
    if not args.serial.startswith("emulator-"):
        parser.error("Use a disposable Android emulator")

    def adb(*command, check=True):
        result = subprocess.run(
            [args.adb, "-s", args.serial, *command],
            capture_output=True, text=True, encoding="utf-8", check=check,
        )
        return result.stdout.strip()

    def shell(*command, check=True):
        return adb("shell", *command, check=check)

    def wait_for(condition, description, timeout=30):
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            value = condition()
            if value is not None and value is not False and value != "":
                return value
            time.sleep(.5)
        raise AssertionError(description)

    def nodes():
        dump = shell("uiautomator", "dump", "/sdcard/sws-lifetime-test.xml", check=False)
        if "dumped" not in dump:
            return []
        return ET.fromstring(shell("cat", "/sdcard/sws-lifetime-test.xml")).iter("node")

    def label(value):
        return wait_for(lambda: next((node for node in nodes()
            if value in (node.get("text"), node.get("content-desc"))), None),
            f"Missing visible label: {value}")

    def center(node):
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds")))
        return str((x1 + x2) // 2), str((y1 + y2) // 2)

    def tap(value):
        shell("input", "tap", *center(label(value)))

    def scroll_to(value):
        for _ in range(10):
            target = next((node for node in nodes() if value == node.get("content-desc")), None)
            if target is not None:
                return target
            shell("input", "swipe", "500", "2000", "500", "550", "400")
        raise AssertionError(f"Missing scroll target: {value}")

    def round_state(phase):
        return state_is(lambda state: (state["session"]["round"] or {}).get("phase") == phase)

    def distribute(count):
        for index in range(count):
            curtain = wait_for(lambda: next((node for node in nodes()
                if "Geheimnis kurz ansehen" in node.get("content-desc", "")), None), "Missing curtain")
            x1, y1, x2, y2 = map(int, re.findall(r"\d+", curtain.get("bounds")))
            x = str((x1 + x2) // 2)
            shell("input", "swipe", x, str(y2 - 120), x, str(y1 + 80), "850")
            if index < count - 1:
                wait_for(lambda: state_is(lambda state: state["session"]["round"]["handoffIndex"] == index + 1), "Handoff did not advance")
        wait_for(lambda: round_state("ready"), "Ready view not reached")

    def launch():
        shell("input", "keyevent", "KEYCODE_WAKEUP")
        shell("wm", "dismiss-keyguard")
        shell("am", "start", "-n", ACTIVITY)

    def snapshot():
        content = shell("run-as", PACKAGE, "cat", "no_backup/active-session")
        return json.loads(content.split("\n", 1)[1])

    def state_is(predicate):
        try:
            state = snapshot()
            return state if predicate(state) else None
        except (subprocess.CalledProcessError, ValueError, IndexError):
            return None

    def add(name, count):
        field = wait_for(lambda: next((node for node in nodes()
            if node.get("class") == "android.widget.EditText"), None), "Missing name field")
        shell("input", "tap", *center(field))
        shell("input", "text", name)
        tap("Name hinzufÃ¼gen")
        wait_for(lambda: state_is(lambda state: len(state["session"]["players"]) == count),
                 f"Player {name} was not saved")

    def background():
        shell("input", "keyevent", "KEYCODE_HOME")
        wait_for(lambda: PACKAGE not in shell("dumpsys", "activity", "activities").split("topResumedActivity=")[-1].splitlines()[0],
                 "App did not leave foreground")

    def pid():
        return shell("pidof", PACKAGE, check=False)

    def kill_background_process():
        original = pid()
        assert original, "Expected running app process"
        background()
        def killed():
            shell("am", "kill", PACKAGE)
            return not pid()
        wait_for(killed, "Android did not kill background process", timeout=60)
        launch()
        wait_for(lambda: pid() and pid() != original, "App process was not recreated")

    def keep_awake():
        windows = shell("dumpsys", "window", "windows")
        return any("KEEP_SCREEN_ON" in block for block in windows.split("Window #")
                   if PACKAGE + "/" in block.splitlines()[0])

    def clear_and_launch():
        shell("am", "force-stop", PACKAGE)
        launch()
        label("Spielen")
        tap("Spielen")
        label("Noch keine Personen")

    old_timeout = shell("settings", "get", "system", "screen_off_timeout")
    try:
        shell("settings", "put", "system", "screen_off_timeout", "120000")
        shell("pm", "clear", PACKAGE)
        launch()
        tap("Spielen")
        for count, name in enumerate(["Anna", "Ben", "Cem", "Dora", "Eva", "Finn"], 1):
            add(name, count)
        field = wait_for(lambda: next((node for node in nodes()
            if node.get("class") == "android.widget.EditText"), None), "Missing draft field")
        shell("input", "tap", *center(field))
        shell("input", "text", "Gina")
        saved = wait_for(lambda: state_is(lambda state: state["name"] == "Gina"), "Draft missing")
        kill_background_process()
        label("Wer ist dabei?")
        assert snapshot() == saved, "Group, identities or draft changed after process loss"
        tap("Name hinzufÃ¼gen")
        wait_for(lambda: state_is(lambda state: len(state["session"]["players"]) == 7), "Seventh player missing")
        print("Group and draft restored after real process death", flush=True)
        shell("input", "keyevent", "KEYCODE_BACK")
        shell("input", "tap", *center(scroll_to("Runde starten")))
        wait_for(keep_awake, "Active handoff did not request screen-on")
        round_before = wait_for(lambda: state_is(lambda state: state["session"]["round"] is not None), "Round missing")
        shell("settings", "put", "system", "screen_off_timeout", "10000")
        time.sleep(12)
        assert keep_awake(), "Keep-screen-on was lost during handoff"
        assert "mWakefulness=Awake" in shell("dumpsys", "power"), "Screen slept during handoff"
        shell("input", "keyevent", "KEYCODE_SLEEP")
        wait_for(lambda: not keep_awake(), "Screen-on flag remained on locked device")
        launch()
        wait_for(keep_awake, "Screen-on flag was not restored after unlocking")
        assert snapshot()["session"]["round"] == round_before["session"]["round"]
        kill_background_process()
        wait_for(keep_awake, "Restored round did not request screen-on")
        assert snapshot()["session"]["round"] == round_before["session"]["round"]
        print("Active handoff survives lock and process death; display stays awake", flush=True)
        shell("settings", "put", "system", "screen_off_timeout", "120000")
        distribute(7)
        assert keep_awake(), "Ready view did not keep display on"
        for _ in range(5):
            tap("15 Sekunden kürzer")
        before_signals = adb("logcat", "-d", "-s", "RoundSignal:I").count("played:timer")
        tap("00:30 starten")
        discussion = wait_for(lambda: round_state("discussion"), "Discussion did not start")
        assert keep_awake(), "Discussion did not keep display on"
        background()
        wait_for(lambda: not keep_awake(), "Background window kept display on")
        ends = discussion["session"]["round"]["discussionEndsAt"] / 1000000
        time.sleep(max(0, min(35, ends - time.time() + 2)))
        after_background = adb("logcat", "-d", "-s", "RoundSignal:I").count("played:timer")
        assert 0 <= after_background - before_signals <= 1, "Duplicate background timer signal"
        launch()
        wait_for(lambda: round_state("voting"), "Expired discussion did not restore voting")
        label("Wem vertraut ihr nicht?")
        assert keep_awake(), "Voting did not keep display on"
        assert adb("logcat", "-d", "-s", "RoundSignal:I").count("played:timer") == after_background, "Missed signal replayed on return"
        print(f"Background discussion expired; native played signals: {after_background - before_signals}", flush=True)
        tap("Anna")
        vote = wait_for(lambda: state_is(lambda state: state["session"]["round"]["suspects"] == ["player-0"]), "Suspicion missing")
        kill_background_process()
        wait_for(keep_awake, "Restored voting did not keep display on")
        assert snapshot()["session"]["round"] == vote["session"]["round"], "Voting selection changed"
        shell("input", "tap", *center(scroll_to("Anna verdächtigen")))
        wait_for(lambda: round_state("reveal"), "Reveal countdown not reached", timeout=3)
        assert keep_awake(), "Reveal countdown did not keep display on"
        wait_for(lambda: round_state("result"), "Result not reached")
        wait_for(lambda: not keep_awake(), "Result kept display on")
        result = snapshot()
        kill_background_process()
        wait_for(lambda: round_state("result"), "Result not restored")
        label("Die Auflösung")
        assert snapshot()["session"]["round"] == result["session"]["round"]
        assert not keep_awake(), "Restored result kept display on"
        print("Voting selection and result restored after process death", flush=True)
        clear_and_launch()
        assert not keep_awake(), "Setup unexpectedly keeps display on"
        print("Forced stop starts an empty session", flush=True)
        add("Anna", 1)
        shell("input", "keyevent", "KEYCODE_APP_SWITCH")
        time.sleep(2)
        shell("input", "swipe", "540", "1400", "540", "200", "400")
        wait_for(lambda: PACKAGE not in shell("dumpsys", "activity", "recents"), "Task not removed from recents")
        launch()
        tap("Spielen")
        label("Noch keine Personen")
        print("Removing task from recents starts an empty session", flush=True)
        add("Anna", 1)
        adb("reboot")
        adb("wait-for-device")
        wait_for(lambda: shell("getprop", "sys.boot_completed", check=False) == "1", "Emulator did not reboot", timeout=180)
        launch()
        tap("Spielen")
        label("Noch keine Personen")
        print("Device restart starts an empty session", flush=True)
    finally:
        shell("settings", "put", "system", "screen_off_timeout", old_timeout)
        shell("rm", "-f", "/sdcard/sws-lifetime-test.xml")


if __name__ == "__main__":
    main()
