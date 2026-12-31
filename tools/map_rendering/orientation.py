from copy import deepcopy


OPPOSITE = {"n": "s", "ne": "sw", "e": "w", "se": "nw", "s": "n", "sw": "ne", "w": "e", "nw": "se"}


def needs_godot_rotation(source):
    return source.get("id") == "australia"


def rotate_half_turn(source):
    def rotate(point):
        return [round(1 - coordinate, 10) for coordinate in point]

    board = deepcopy(source)
    for region in board["regions"].values():
        region["polygon"] = [rotate(point) for point in region["polygon"]]
        if "islands" in region:
            region["islands"] = [[rotate(point) for point in island] for island in region["islands"]]
        if "label_pos" in region:
            region["label_pos"] = rotate(region["label_pos"])
    for city in board["cities"]:
        city["position"] = rotate(city["position"])
    for edge in board["connections"]:
        edge["direction"] = OPPOSITE[edge["direction"]]
    board["automa_start_cities"] = {
        OPPOSITE[direction]: city for direction, city in board["automa_start_cities"].items()
    }
    return board
