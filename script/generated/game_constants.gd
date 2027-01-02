extends RefCounted

const PLAYER_COLORS = {
	"red": Color(0.8392, 0.2196, 0.2000, 1.0000),
	"blue": Color(0.2000, 0.4784, 0.8588, 1.0000),
	"green": Color(0.2196, 0.6784, 0.3412, 1.0000),
	"yellow": Color(0.9216, 0.7608, 0.1804, 1.0000),
	"purple": Color(0.6196, 0.3216, 0.7804, 1.0000),
	"black": Color(0.1647, 0.1804, 0.2118, 1.0000)
}

const RESOURCE_COLORS = {
	"coal": Color(0.4392, 0.2745, 0.1725, 1.0000),
	"oil": Color(0.1255, 0.1412, 0.1804, 1.0000),
	"garbage": Color(0.7608, 0.6784, 0.2000, 1.0000),
	"uranium": Color(0.8392, 0.2000, 0.2392, 1.0000),
	"ecological": Color(0.2118, 0.6863, 0.4235, 1.0000),
	"hybrid_oil_coal": Color(0.2902, 0.2196, 0.1961, 1.0000),
	"hybrid_oil_garbage": Color(0.4314, 0.4078, 0.1882, 1.0000),
	"step3": Color(0.6980, 0.7373, 0.7961, 1.0000)
}

const UI_COLORS = {
	"bg_deep": Color(0.0706, 0.0627, 0.0549, 1.0000),
	"bg_panel": Color(0.1059, 0.0941, 0.0824, 1.0000),
	"bg_panel_alt": Color(0.1412, 0.1255, 0.1059, 1.0000),
	"bg_button_normal": Color(0.1686, 0.1490, 0.1255, 1.0000),
	"bg_button_hover": Color(0.2275, 0.2000, 0.1647, 1.0000),
	"bg_button_pressed": Color(0.1020, 0.0902, 0.0745, 1.0000),
	"bg_button_disabled": Color(0.1176, 0.1098, 0.0980, 1.0000),
	"border_brass": Color(0.7608, 0.6000, 0.2824, 1.0000),
	"border_brass_bright": Color(0.9255, 0.7804, 0.4196, 1.0000),
	"border_brass_dark": Color(0.4314, 0.3255, 0.1255, 1.0000),
	"border_steel": Color(0.4863, 0.5294, 0.5804, 1.0000),
	"border_muted": Color(0.3216, 0.2980, 0.2667, 1.0000),
	"text_primary": Color(0.9490, 0.9176, 0.8471, 1.0000),
	"text_secondary": Color(0.7490, 0.7098, 0.6196, 1.0000),
	"text_accent": Color(0.9412, 0.8000, 0.4314, 1.0000),
	"text_dark": Color(0.0941, 0.0824, 0.0627, 1.0000),
	"card_bg": Color(0.1020, 0.1216, 0.1569, 1.0000),
	"card_step3_bg": Color(0.1961, 0.1490, 0.0863, 1.0000),
	"parchment_light": Color(0.8745, 0.8235, 0.7098, 1.0000),
	"parchment_mid": Color(0.7961, 0.7255, 0.5804, 1.0000),
	"parchment_dark": Color(0.6510, 0.5725, 0.4235, 1.0000),
	"ink_dark": Color(0.1373, 0.1098, 0.0784, 1.0000),
	"map_ocean": Color(0.0627, 0.1176, 0.1686, 1.0000),
	"map_ocean_deep": Color(0.0353, 0.0706, 0.1020, 1.0000),
	"map_ocean_shallow": Color(0.1137, 0.2078, 0.2824, 1.0000),
	"map_grid": Color(0.1412, 0.2235, 0.3020, 1.0000),
	"map_edge_casing": Color(0.1020, 0.0824, 0.0627, 1.0000),
	"map_edge_line": Color(0.8392, 0.7451, 0.5412, 1.0000)
}

const SHOW_REGION_LABELS = false
const MAP_RENDER_SIZES = {
	"australia": Vector2i(3640, 2734),
	"baden_wurttemberg": Vector2i(2616, 3600),
	"benelux": Vector2i(2600, 3600),
	"brazil": Vector2i(2660, 3650),
	"bremen": Vector2i(1600, 1180),
	"central_europe": Vector2i(2592, 3600),
	"china": Vector2i(3600, 2590),
	"europe": Vector2i(3600, 2420),
	"france": Vector2i(2680, 3600),
	"germany": Vector2i(1700, 2100),
	"india": Vector2i(2565, 3600),
	"italy": Vector2i(2600, 3650),
	"japan": Vector2i(4480, 1920),
	"korea": Vector2i(2988, 3600),
	"manhattan": Vector2i(1600, 1180),
	"middle_east": Vector2i(3600, 3600),
	"north_america": Vector2i(3600, 2464),
	"northern_europe": Vector2i(2606, 3600),
	"quebec": Vector2i(4480, 3221),
	"russia": Vector2i(3920, 2940),
	"sample_map": Vector2i(1200, 820),
	"south_africa": Vector2i(3600, 2590),
	"spain_portugal": Vector2i(3600, 2597),
	"uk_ireland": Vector2i(2636, 3600),
	"united_states": Vector2i(2200, 1450)
}

const DECK_IDS = ["base_game", "new_plants_1", "new_plants_2"]
const HOUSES_PER_PLAYER = 22
const STARTING_ELEKTRO = 50
const CARD_DIMENSIONS = Vector2i(160, 210)
