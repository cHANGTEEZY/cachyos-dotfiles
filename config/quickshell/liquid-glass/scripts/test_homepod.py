import unittest

import homepod

LINE = '=;enp34s0;IPv4;{name};_airplay._tcp;local;{host}.local;{address};7000;"model={model}" "deviceid={mac}" "acl=0"'


def line(name, model, mac, address="192.168.0.9"):
    return LINE.format(name=name, host="host", address=address, model=model, mac=mac)


class ParseBrowse(unittest.TestCase):
    def test_keeps_only_homepods(self):
        output = "\n".join([
            '+;enp34s0;IPv4;Living\\032Room;_airplay._tcp;local',
            line("My\\032Mac", "MacBookAir10,1", "02:00:00:11:22:33"),
            line("Living\\032Room", "AudioAccessory5,1", "02:00:00:AB:CD:EF"),
        ])
        self.assertEqual(homepod.parse_browse(output), [
            {"id": "2199034514927", "name": "Living Room", "address": "192.168.0.9"}])

    def test_skips_ipv6_and_repeats(self):
        pod = line("Den", "AudioAccessory5,1", "02:00:00:AB:CD:EF")
        output = "\n".join([pod.replace("IPv4", "IPv6").replace("192.168.0.9", "fe80::1"), pod, pod])
        self.assertEqual([d["address"] for d in homepod.parse_browse(output)], ["192.168.0.9"])

    def test_decodes_names(self):
        self.assertEqual(homepod.unescape("Ana\\226\\128\\153s\\032room\\.1"), "Ana\u2019s room.1")


class Merge(unittest.TestCase):
    def test_only_the_last_volume_step_in_a_row_is_kept(self):
        steps = [{"do": "volume", "value": 1}, {"do": "volume", "value": 2}, {"do": "next"},
                 {"do": "volume", "value": 3}]
        self.assertEqual(homepod.merge(steps), steps[1:])


if __name__ == "__main__":
    unittest.main()
