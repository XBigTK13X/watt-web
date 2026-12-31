# Watt Web

A unofficial reimplementation of the board game Power Grid.

# Why?

I kicked around the idea of making Power Grid on Board Game Arena, but the publisher told me no because they were making a standalone digital implementation. Then that game released on Steam and was perhaps one of the worst board game apps I have ever used. So here we are, making our own little unofficial way to play.

# Credits

Controller icons from kenney.nl

# Adding a New Map

## If I want to fill in map data, is the place to do that data/maps/*.json? I want to one map at a time add the connection costs, city names, region assignments, etc.

Yes. data/maps/*.json is the source of truth for map data. The game automatically loads every JSON file in that directory.

Use germany.json or united_states.json as your reference.

- regions defines region names, colors and boundaries.
- region_connections defines neighboring regions.
- cities defines city IDs, names, region assignments and positions.
- connections defines city pairs, directions and connection costs. Enter each connection once. The game automatically creates the reverse connection.
- automa_start_cities defines AI starting cities.
- player_count_info and start_resources define map-specific setup rules.

The other maps already have placeholder files. You can fill them in one at a time and change "enabled": false to "enabled": true when each is ready to play.

## Does Frida use the automa start cities?

Yes. Frida’s building logic uses automa_start_cities for her first city, keyed by her card’s compass direction.

If the entry is missing or the city is unavailable, she automatically selects the legal city farthest in the opposite direction. For example, a north card starts her at the southernmost available city.