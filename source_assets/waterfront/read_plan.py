"""Extract the waterfront's fixed parcels and features from the master plan."""

import json
import re
from pathlib import Path

DIRECTORY = Path(__file__).resolve().parent
MASTER_PLAN = (
    DIRECTORY.parent
    / "design_references"
    / "Bayside_Waterfront_District_Architecture.md"
)
SECTION = re.compile(r"^### (F[1-4]|D[24]|M[34]|N[34])\b")
RANGE = re.compile(r"(\d[\d,]*)–(\d[\d,]*)")
FEATURE = re.compile(r"([A-Z]\d{2}) (.+)")


def range_meters(value):
    match = RANGE.fullmatch(value)
    if match is None:
        raise ValueError(f"Expected two coordinates, found {value}")
    return [int(number.replace(",", "")) for number in match.groups()]


def bounds(x, y):
    west, east = range_meters(x)
    south, north = range_meters(y)
    return [west, south, east - west, north - south]


def contains(outer, inner):
    return all(
        outer[i] <= inner[i] and inner[i] + inner[i + 2] <= outer[i] + outer[i + 2]
        for i in range(2)
    )


def read():
    blocks = {}
    features = {}
    block = None
    for line in MASTER_PLAN.read_text().splitlines():
        if line.startswith("#"):
            section = SECTION.match(line)
            block = section[1] if section else None
        if not line.startswith("|"):
            continue
        cells = [value.strip() for value in line.strip("|").split("|")]
        name = cells[0]
        if re.fullmatch(r"[FDMN][1-4]", name) and RANGE.fullmatch(cells[2]):
            blocks[name] = {"label": cells[1], "bounds": bounds(cells[2], cells[3])}
        elif (
            block and (feature := FEATURE.fullmatch(name)) and RANGE.fullmatch(cells[1])
        ):
            height = int(cells[4]) if cells[4].isdigit() else 0
            features[feature[1]] = {
                "label": feature[2],
                "block": block,
                "bounds": bounds(cells[1], cells[2]),
                "height": height,
            }
    assert len(blocks) == 16
    for feature in features.values():
        assert contains(blocks[feature["block"]]["bounds"], feature["bounds"]), feature
    assert len(features) == 76, len(features)
    return {"blocks": blocks, "features": features}


if __name__ == "__main__":
    (DIRECTORY / "plan_geometry.json").write_text(
        json.dumps(read(), ensure_ascii=False, indent=2) + "\n"
    )
