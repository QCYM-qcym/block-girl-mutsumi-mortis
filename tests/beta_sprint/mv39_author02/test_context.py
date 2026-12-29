import json
import struct
import unittest

import context_review as review
from test_privacy import pack, rscc


def mesh_bytes(last, vertices=128):
    def key(name):
        return struct.pack("<II", 5, len(name)+1) + name + b"\0"

    prefix = (b"ArrayMesh\0" + key(b"vertex_count") + struct.pack("<II", 3, vertices)
              + key(b"index_data") + struct.pack("<II", 31, 12))
    data = "a@b.co".encode("utf-16le")[:-2] + struct.pack("<H", last)
    return prefix + data + key(b"index_count") + struct.pack("<II", 3, 6)


class ContextTests(unittest.TestCase):
    def test_mapping(self):
        data = b"\0a\0\0bc\0d\0"
        self.assertEqual([review.original(data, i) for i in range(4)], [1, 4, 5, 7])
        with self.assertRaises(ValueError):
            review.original(data, 4)

    def test_mesh(self):
        hit, = review.locations(mesh_bytes(111), "scene")
        self.assertEqual(hit["views"], ["compact"])
        self.assertEqual(hit["evidence"]["max_index"], 111)
        self.assertEqual(hit["zero_bytes"], 5)

    def test_bad_vertex_and_truncated_data(self):
        for data in (mesh_bytes(111, 111), mesh_bytes(111)[:-1]):
            hit, = review.locations(data, "scene")
            self.assertIsNone(hit["evidence"])

    def test_real_text_outside_mesh_stays_unclassified(self):
        data = mesh_bytes(111) + b"\0/user@example.invalid"
        hits = list(review.locations(data, "scene"))
        self.assertIsNone(hits[-1]["evidence"])
        self.assertIn("decoded", hits[-1]["views"])

    def test_reorder_and_redaction(self):
        hit = ("NeverEcho.scn", rscc(b"NeverEcho@example.invalid"))
        other = ("b", b"clean")
        for index, raw in enumerate((pack(hit, other), pack(other, hit))):
            result = review.explain(raw, review.sha256(raw).hexdigest())
            self.assertEqual(result["status"], "REVIEW")
            self.assertEqual(result["findings"][0]["index"], index)
            self.assertNotIn("NeverEcho", json.dumps(result))

    def test_flagged_not_downgraded(self):
        raw = pack(("a.scn", rscc(mesh_bytes(111) + b"\0C:/Users/Example/file")))
        self.assertEqual(review.explain(raw, None)["status"], "FLAGGED")

    def test_unknown_font(self):
        hit, = review.locations(b"private@example.invalid", "font")
        self.assertIsNone(hit["evidence"])


if __name__ == "__main__":
    unittest.main()
