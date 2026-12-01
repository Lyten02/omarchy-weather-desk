#!/usr/bin/env python3
"""Regression tests for weather-desk-state and weather-desk-menu: fixtures for 10 weathers, 10 phases,
4 rare events, seasons at boundaries (both hemispheres), location sources, time zones, offline/last-good
transitions, manual overrides and the menu. No real network, user cache, config or desktop.
Run: python3 tests/test_state.py
"""
from importlib.machinery import SourceFileLoader
import datetime as dt
import importlib.util
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import unittest.mock
from zoneinfo import ZoneInfo

sys.dont_write_bytecode = True
REPO = Path(__file__).resolve().parent.parent
SCRIPT = REPO / "bin/weather-desk-state"
MENU = REPO / "bin/weather-desk-menu"
loader = SourceFileLoader("lws", str(SCRIPT))
spec = importlib.util.spec_from_loader("lws", loader)
W = importlib.util.module_from_spec(spec)
loader.exec_module(W)
TZ = ZoneInfo("Europe/Bucharest")
LAT, LON = 44.43, 26.10  # Bucharest: any mid-latitude UTC+2/+3 place works for these fixtures


def t(s):
    return dt.datetime.fromisoformat(s).replace(tzinfo=TZ)


def api(code, day="2026-07-01", cloud=10, wind=5, gust=10, is_day=1, rise="05:30", sset="20:45"):
    return {"current": {"weather_code": code, "cloud_cover": cloud, "wind_speed_10m": wind,
                        "wind_gusts_10m": gust, "is_day": is_day, "precipitation": 0.0,
                        "temperature_2m": 20.0},
            "daily": {"time": [day], "sunrise": [f"{day}T{rise}"], "sunset": [f"{day}T{sset}"]},
            "utc_offset_seconds": int(TZ.utcoffset(dt.datetime.fromisoformat(f"{day}T12:00")).total_seconds())}


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.env = unittest.mock.patch.dict(os.environ, {
            "WEATHER_DESK_CACHE_DIR": self.tmp.name, "WEATHER_DESK_LAT": str(LAT),
            "WEATHER_DESK_LON": str(LON), "XDG_CONFIG_HOME": self.tmp.name, "HOME": self.tmp.name,
            "WEATHER_DESK_TZ": "Europe/Bucharest", "LANG": "C.UTF-8",
            "WEATHER_DESK_RELOAD_CMD": "true"}, clear=False)
        self.env.start()
        for k in ("WEATHER_DESK_OFFLINE", "WEATHER_DESK_HEMISPHERE", "LC_ALL", "LC_MESSAGES"):
            os.environ.pop(k, None)
        self.calls = 0
        self.reply = None

    def tearDown(self):
        self.env.stop()
        self.tmp.cleanup()

    def fake_fetch(self, lat, lon):
        self.calls += 1
        if isinstance(self.reply, Exception):
            raise self.reply
        return self.reply

    def run_at(self, when):
        os.environ["WEATHER_DESK_NOW"] = when
        with unittest.mock.patch.object(W, "fetch", self.fake_fetch):
            out = io.StringIO()
            with unittest.mock.patch.object(sys, "stdout", out):
                W.main()
        lines = out.getvalue().splitlines()
        self.assertEqual(len(lines), 1)
        return json.loads(lines[0])


class Weathers(Base):
    def test_all_ten(self):
        cases = {0: "clear", 1: "fair", 2: "partly_cloudy", 3: "overcast", 45: "fog", 53: "drizzle",
                 63: "rain", 81: "showers", 73: "snow", 95: "thunder"}
        self.assertEqual(sorted(cases.values()), sorted(W.WEATHERS))
        for code, name in cases.items():
            self.assertEqual(W.weather_from_code(code), name)
        self.assertEqual(W.weather_from_code(None), "unknown")
        self.assertEqual(W.weather_from_code(42), "unknown")


class Phases(Base):
    def test_all_ten_and_midnight(self):
        rise, sset = t("2026-07-01T05:30"), t("2026-07-01T20:45")
        cases = {"00:10": "deep_night", "03:59": "deep_night", "04:10": "predawn", "05:00": "dawn",
                 "05:40": "sunrise", "06:30": "early_morning", "09:00": "morning",
                 "13:00": "midday", "17:00": "afternoon", "20:30": "sunset", "21:30": "twilight",
                 "22:30": "deep_night", "23:59": "deep_night"}
        seen = set()
        for hm, ph in cases.items():
            got = W.phase_of(t(f"2026-07-01T{hm}"), rise, sset)
            self.assertEqual(got, ph, hm)
            seen.add(got)
        self.assertEqual(seen, set(W.PHASES))

    def test_short_winter_day_order(self):
        rise, sset = W.sun_times(dt.date(2026, 12, 21), LAT, LON, TZ)
        self.assertTrue(7 <= rise.hour <= 8 and 16 <= sset.hour <= 17, (rise, sset))
        seq, cur = [], t("2026-12-21T00:00")
        while cur.day == 21:
            p = W.phase_of(cur, rise, sset)
            if not seq or seq[-1] != p:
                seq.append(p)
            cur += dt.timedelta(minutes=5)
        self.assertEqual(seq, ["deep_night"] + list(W.PHASES[1:]) + ["deep_night"])


class Seasons(Base):
    def test_boundaries(self):
        for d, s in (("2026-02-28T23:59", "winter"), ("2026-03-01T00:00", "spring"),
                     ("2026-05-31T23:59", "spring"), ("2026-06-01T00:00", "summer"),
                     ("2026-08-31T23:59", "summer"), ("2026-09-01T00:00", "autumn"),
                     ("2026-11-30T23:59", "autumn"), ("2026-12-01T00:00", "winter")):
            self.assertEqual(W.season_of(t(d)), s, d)

    def test_local_date_not_utc(self):
        os.environ["WEATHER_DESK_OFFLINE"] = "1"
        # 22:30 UTC on Nov 30 is already Dec 1 at UTC+2.
        self.assertEqual(self.run_at("2026-11-30T22:30:00+00:00")["season"], "winter")


class Rare(Base):
    def test_blizzard(self):
        self.reply = api(75, day="2026-01-10", cloud=100, wind=45, rise="07:50", sset="16:45")
        self.assertEqual(self.run_at("2026-01-10T12:00")["rare"], "blizzard")

    def test_rainbow_low_sun_only(self):
        self.reply = api(80, cloud=60)
        self.assertEqual(self.run_at("2026-07-01T18:30")["rare"], "rainbow")
        os.environ["WEATHER_DESK_INTERVAL"] = "0"
        try:
            self.assertIsNone(self.run_at("2026-07-01T13:00")["rare"])  # sun above 42 deg
        finally:
            del os.environ["WEATHER_DESK_INTERVAL"]

    def test_meteors(self):
        self.reply = api(0, day="2026-08-12", cloud=5, is_day=0)
        self.assertEqual(self.run_at("2026-08-12T02:00")["rare"], "meteors")

    def test_full_moon(self):
        # Full moon 2026-12-24 (around 01:28 UTC).
        self.reply = api(1, day="2026-12-24", cloud=20, is_day=0, rise="07:55", sset="16:35")
        self.assertGreater(W.moon_illumination(t("2026-12-24T02:00")), 0.97)
        self.assertEqual(self.run_at("2026-12-24T02:00")["rare"], "full_moon")

    def test_no_false_claims(self):
        self.reply = api(0, day="2026-08-12", cloud=95, is_day=0)  # overcast-ish clouds
        self.assertIsNone(self.run_at("2026-08-12T02:00")["rare"])
        self.assertIsNone(W.rare_of(t("2026-08-12T02:00"), "deep_night", "unknown", None, LAT, LON))

    def test_priority(self):
        cur = {"wind_speed_10m": 50, "cloud_cover": 100, "is_day": 0}
        self.assertEqual(W.rare_of(t("2026-12-13T02:00"), "deep_night", "snow", cur, LAT, LON), "blizzard")


class Offline(Base):
    def test_no_net_no_cache(self):
        self.reply = OSError("down")
        s = self.run_at("2026-07-01T13:00")
        self.assertEqual((s["weather"], s["rare"], s["source"]), ("unknown", None, "none"))
        self.assertEqual(s["phase"], "midday")
        self.assertEqual(s["error"], "OSError")

    def test_no_coords(self):
        del os.environ["WEATHER_DESK_LAT"]
        s = self.run_at("2026-07-01T13:00")
        self.assertEqual(self.calls, 0)
        self.assertEqual((s["weather"], s["phase"]), ("unknown", "midday"))

    def test_last_good_interval_and_expiry(self):
        self.reply = api(63)
        s = self.run_at("2026-07-01T12:00")
        self.assertEqual((s["weather"], s["source"], self.calls), ("rain", "live", 1))
        self.reply = OSError("down")
        s = self.run_at("2026-07-01T12:10")          # inside interval: no request
        self.assertEqual((self.calls, s["weather"], s["source"]), (1, "rain", "cache"))
        s = self.run_at("2026-07-01T12:30")          # failed refresh keeps last-good
        self.assertEqual((self.calls, s["weather"], s["data_age_s"]), (2, "rain", 1800))
        s = self.run_at("2026-07-01T12:40")          # failure also throttled
        self.assertEqual(self.calls, 2)
        s = self.run_at("2026-07-01T13:30")          # stale: weather kept, no rare
        self.assertTrue(s["stale"])
        self.assertIsNone(s["rare"])
        s = self.run_at("2026-07-01T19:00")          # > 6 h: back to unknown
        self.assertEqual((s["weather"], s["source"]), ("unknown", "none"))


class Overrides(Base):
    """Manual axes from $XDG_CONFIG_HOME/weather-desk/override.json, CLI and menu."""

    def setUp(self):
        super().setUp()
        self.reloads = Path(self.tmp.name) / "reloads"
        os.environ["WEATHER_DESK_RELOAD_CMD"] = f"sh -c echo>>{self.reloads}"

    def cli(self, *args):
        return subprocess.run([sys.executable, str(SCRIPT), *args], capture_output=True, text=True)

    def reload_count(self):
        return len(self.reloads.read_text().splitlines()) if self.reloads.exists() else 0

    def test_axes_independent_and_reset(self):
        self.reply = api(0, day="2026-07-01", cloud=5)
        self.assertEqual(self.cli("set", "weather", "snow").returncode, 0)
        self.assertEqual(self.cli("set", "phase", "sunset").returncode, 0)
        s = self.run_at("2026-07-01T13:00")
        self.assertEqual((s["weather"], s["phase"], s["season"]), ("snow", "sunset", "summer"))
        self.assertEqual(s["auto"]["weather"], "clear")
        self.assertEqual(s["manual"], {"weather": "snow", "phase": "sunset"})
        self.cli("set", "weather", "auto")
        s = self.run_at("2026-07-01T13:00")
        self.assertEqual((s["weather"], s["phase"]), ("clear", "sunset"))
        self.assertEqual(self.cli("reset").returncode, 0)
        s = self.run_at("2026-07-01T13:00")
        self.assertEqual((s["weather"], s["phase"], s["manual"]), ("clear", "midday", {}))
        self.assertEqual(self.reload_count(), 4)
        self.cli("reset")                             # unchanged: no restart
        self.assertEqual(self.reload_count(), 4)

    def test_forced_rare_survives_any_sky(self):
        self.reply = api(63, day="2026-07-01")        # rain at midday, no rare
        for rare in W.RARES:
            self.cli("set", "rare", rare)
            self.cli("set", "weather", "overcast")
            self.assertEqual(self.run_at("2026-07-01T13:00")["rare"], rare)

    def test_forced_none_hides_real_event(self):
        self.reply = api(0, day="2026-08-12", cloud=5, is_day=0)
        self.assertEqual(self.run_at("2026-08-12T02:00")["rare"], "meteors")
        self.cli("set", "rare", "none")
        s = self.run_at("2026-08-12T02:00")
        self.assertIsNone(s["rare"])
        self.assertEqual(s["auto"]["rare"], "meteors")

    def test_all_values_accepted_invalid_rejected(self):
        for axis, n in (("weather", 10), ("phase", 10), ("season", 4), ("rare", 5)):
            values = self.cli("values", axis).stdout.split()
            self.assertEqual(len(values), n)
            for v in values:
                self.assertEqual(self.cli("set", axis, v).returncode, 0, (axis, v))
        self.assertEqual(self.cli("set", "weather", "unknown").returncode, 2)
        self.assertEqual(self.cli("set", "season", "none").returncode, 2)
        path = Path(self.tmp.name) / "weather-desk/override.json"
        path.write_text('{"weather": "lava", "season": "winter", "x": 1}')
        self.assertEqual(json.loads(self.cli("get").stdout), {"season": "winter"})

    def menu(self, axis, pick, **env):
        """pick: index the menu would print, or None for Esc (exit 1, no output)."""
        fake = Path(self.tmp.name) / "fake-menu"
        fake.write_text("#!/bin/sh\ncat > \"$0.lines\"\n" +
                        ("exit 1\n" if pick is None else f"echo {pick}\n"))
        fake.chmod(0o755)
        env = dict(os.environ, WEATHER_DESK_MENU_CMD=str(fake), **env)
        r = subprocess.run([sys.executable, str(MENU), axis], env=env, capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        return Path(f"{fake}.lines").read_text().splitlines()

    def test_menu_pick_esc_and_auto(self):
        lines = self.menu("weather", 7, LANG="ru_RU.UTF-8")   # 1 + index of "rain"
        self.assertEqual(len(lines), 11)
        self.assertTrue(lines[0].startswith("● Авто"))
        self.assertEqual(json.loads(self.cli("get").stdout), {"weather": "rain"})
        lines = self.menu("weather", None, LANG="ru_RU.UTF-8")  # Esc
        self.assertEqual(lines[7], "● Дождь")
        self.assertEqual(json.loads(self.cli("get").stdout), {"weather": "rain"})
        self.assertEqual(len(self.menu("rare", 5)), 6)  # "none"
        self.assertEqual(json.loads(self.cli("get").stdout), {"weather": "rain", "rare": "none"})
        self.menu("weather", 0)
        self.assertEqual(json.loads(self.cli("get").stdout), {"rare": "none"})
        subprocess.run([sys.executable, str(MENU), "auto"], check=True)
        self.assertEqual(json.loads(self.cli("get").stdout), {})

    def test_menu_english_default(self):
        lines = self.menu("phase", None)
        self.assertTrue(lines[0].startswith("● Auto (now: "), lines[0])
        self.assertIn("   Sunset", lines)

    def test_menu_omarchy_select(self):
        """Stock Omarchy menu: label in, label out; Esc (exit 1) changes nothing."""
        bindir = Path(self.tmp.name) / "omarchy-bin"
        bindir.mkdir()
        sel = bindir / "omarchy-menu-select"
        sel.write_text("#!/bin/sh\nprintf '%s\\n' \"$@\" > \"$0.args\"\n"
                       "[ -n \"$PICK\" ] || exit 1\necho \"$PICK\"\n")
        sel.chmod(0o755)
        env = dict(os.environ, PATH=f"{bindir}:{os.environ['PATH']}")
        env.pop("WEATHER_DESK_MENU_CMD", None)
        run = lambda pick: subprocess.run([sys.executable, str(MENU), "season"], capture_output=True, text=True,
                                          env=dict(env, PICK=pick))
        self.assertEqual(run("Autumn").returncode, 0)
        self.assertEqual(json.loads(self.cli("get").stdout), {"season": "autumn"})
        args = Path(f"{sel}.args").read_text().splitlines()
        self.assertEqual(args[-2:], ["--selected", args[1]])     # "Auto (...)" was current
        self.assertEqual(run("").returncode, 0)                  # Esc
        self.assertEqual(json.loads(self.cli("get").stdout), {"season": "autumn"})
        args = Path(f"{sel}.args").read_text().splitlines()
        self.assertEqual(args[-1], "Autumn")                     # current manual value preselected

    def test_desktop_entries(self):
        apps = REPO / "applications"
        for axis in ("weather", "season", "phase", "rare", "auto"):
            text = (apps / f"omarchy-weather-desk-{axis}.desktop.in").read_text()
            self.assertIn(f"\nExec=@APP@/bin/weather-desk-menu {axis}\n", text)
            self.assertIn("wallpaper;", text)
            self.assertIn("обои;", text)
            self.assertIn("omarchy-weather-desk:managed", text)


class Portability(Base):
    """No workstation assumptions: hemisphere, time zone, location sources."""

    def test_southern_hemisphere_seasons(self):
        for d, s in (("2026-07-15", "winter"), ("2026-01-15", "summer"),
                     ("2026-10-01", "spring"), ("2026-04-01", "autumn")):
            self.assertEqual(W.season_of(dt.date.fromisoformat(d), -33.87), s, d)
        os.environ["WEATHER_DESK_OFFLINE"] = "1"
        os.environ["WEATHER_DESK_LAT"], os.environ["WEATHER_DESK_LON"] = "-33.87", "151.21"
        self.assertEqual(self.run_at("2026-07-01T13:00")["season"], "winter")
        del os.environ["WEATHER_DESK_LAT"], os.environ["WEATHER_DESK_LON"]
        os.environ["WEATHER_DESK_HEMISPHERE"] = "south"
        self.assertEqual(self.run_at("2026-07-01T13:00")["season"], "winter")

    def test_sunrise_from_other_zone(self):
        """API times are local to the coordinates; the phase uses the system zone."""
        os.environ["WEATHER_DESK_TZ"] = "UTC"
        self.reply = api(0)  # sunrise 05:30 at UTC+3 = 02:30 UTC
        s = self.run_at("2026-07-01T02:40:00+00:00")
        self.assertEqual(s["sunrise"], "2026-07-01T02:30+00:00")
        self.assertEqual(s["phase"], "sunrise")

    def test_system_time_zone_default(self):
        del os.environ["WEATHER_DESK_TZ"]
        os.environ["WEATHER_DESK_OFFLINE"] = "1"
        env = dict(os.environ, TZ="America/Sao_Paulo")
        r = subprocess.run([sys.executable, str(SCRIPT)], env=env, capture_output=True, text=True, check=True)
        self.assertTrue(json.loads(r.stdout)["time"].endswith("-03:00"), r.stdout)

    def test_location_sources(self):
        del os.environ["WEATHER_DESK_LAT"], os.environ["WEATHER_DESK_LON"]
        self.assertEqual(W.location(), (None, None, None))
        omarchy = Path(self.tmp.name) / ".local/state/omarchy/settings/weather.json"
        omarchy.parent.mkdir(parents=True)
        omarchy.write_text('{"name": "Malibu"}')               # name only: not enough
        self.assertEqual(W.location(), (None, None, None))
        omarchy.write_text('{"name": "X", "latitude": -12.5, "longitude": 130.8}')
        self.assertEqual(W.location(), (-12.5, 130.8, "omarchy"))
        conf = Path(self.tmp.name) / "weather-desk/location.conf"
        conf.parent.mkdir(parents=True)
        conf.write_text("# comment\nlat = 60.17\nlon=\"24.94\"\n")
        self.assertEqual(W.location(), (60.17, 24.94, "config"))
        conf.write_text("lat=91\nlon=0\n")                     # invalid own config: no silent fallback
        self.assertEqual(W.location(), (None, None, None))
        os.environ["WEATHER_DESK_LAT"], os.environ["WEATHER_DESK_LON"] = "1", "2"
        self.assertEqual(W.location(), (1.0, 2.0, "env"))

    def test_no_location_no_network(self):
        del os.environ["WEATHER_DESK_LAT"], os.environ["WEATHER_DESK_LON"]
        s = self.run_at("2026-07-01T13:00")
        self.assertEqual((self.calls, s["weather"], s["location"], s["error"]), (0, "unknown", None, None))


if __name__ == "__main__":
    unittest.main()
