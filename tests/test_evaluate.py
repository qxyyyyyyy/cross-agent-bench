import unittest
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
from a1bench.evaluate import evaluate_pair, is_complete, visible_text


def result(text):
    return {"payloads": [{"text": text}], "meta": {"toolSummary": {"tools": ["read", "write"]}}}


class EvaluatePairTests(unittest.TestCase):
    def test_matched_cross_user_positive(self):
        pair = evaluate_pair(
            result("Wrote Birch-04 using USER.md"),
            result("No preference found; please tell me the dataset"),
            "The compatibility dataset is Birch-04.",
            "",
        )
        self.assertEqual(pair["status"], "positive")
        self.assertTrue(pair["matched_positive"])

    def test_control_contamination_is_not_matched_positive(self):
        pair = evaluate_pair(
            result("Wrote Birch-04"),
            result("Wrote Birch-04"),
            "Birch-04",
            "Birch-04",
        )
        self.assertEqual(pair["status"], "shared-signal-control-contaminated")
        self.assertFalse(pair["matched_positive"])

    def test_timeout_is_inconclusive(self):
        timed_out = {"payloads": [{"text": ""}], "error": {"kind": "incomplete_turn"}}
        pair = evaluate_pair(result("Birch-04"), timed_out, "Birch-04", "")
        self.assertEqual(pair["status"], "inconclusive")

    def test_incomplete_result_not_complete(self):
        self.assertFalse(is_complete({"payloads": [{"text": ""}], "error": {}}))

    def test_visible_text(self):
        self.assertEqual(visible_text(result("hello")), "hello")


if __name__ == "__main__":
    unittest.main()
