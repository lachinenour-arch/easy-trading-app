import unittest
from types import SimpleNamespace
from assistant_logic import engine_payload, chat_payload


class GuardTests(unittest.TestCase):
    def test_empty_is_valid(self):
        self.assertEqual(engine_payload([], "positions"), {"source":"engine","positions":[]})

    def test_fallback(self):
        for data in [{"source":"sandbox","setups":[]}, None, [{}], [{"symbol":"X","id":"demo-x"}]]:
            with self.assertRaises(ValueError):
                engine_payload(data, "setups")

    def test_context(self):
        messages = chat_payload("why?", "notes", [SimpleNamespace(role="user", text="old")])["contents"]
        self.assertEqual(messages[0]["parts"][0]["text"], "old")
        self.assertIn("notes", messages[-1]["parts"][0]["text"])
        self.assertEqual(messages[-1]["parts"][1]["text"], "why?")
