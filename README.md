# OSRM on Railway

Your own routing server: driving, cycling or walking routes, travel-time tables, and matching GPS tracks to roads.

Pick a region. The server downloads its [OpenStreetMap](https://www.openstreetmap.org) data, prepares it, answers requests with [OSRM](https://github.com/Project-OSRM/osrm-backend) behind your API key, and fetches a fresh map every month.

[![Deploy on Railway](https://railway.com/button.svg)](https://railway.com/deploy/-7HUlM?referralCode=x2gY4d&utm_medium=integration&utm_source=template&utm_campaign=osrm)

New Railway accounts get $20 in credit. This is a referral link, so we earn a share. [Link without referral](https://railway.com/deploy/-7HUlM).

## Choose the map

Set `MAP` to one of these, then redeploy:

- a city from [BBBike's list](https://download.bbbike.org/osm/bbbike/), such as `Cambridge`, `Berlin` or `NewYork`
- a region from [Geofabrik](https://download.geofabrik.de/), such as `north-america/us/delaware` or `europe/switzerland`: the part of the file's address between the site name and `-latest.osm.pbf`
- the address of any `.osm.pbf` file

Geofabrik refuses connections from some hosting addresses, Railway's Amsterdam region among them. If the log says so, move the service to another region.

Memory decides how large a map you can use:

| Region | Download | Memory while preparing | Memory while serving | Volume |
| --- | --- | --- | --- | --- |
| Liechtenstein | 3.5 MB | under 1 GB | 30 MB | under 0.1 GB |
| Delaware | 22 MB | 0.7 GB | 105 MB | 0.15 GB |
| Indiana | 205 MB | 4.2 GB | 1.3 GB | 1.8 GB |

## Ask for a route

Open your Railway domain to see whether the map is ready and to try a route. Coordinates are longitude first.

```sh
curl "https://your-domain/route/v1/driving/0.1218,52.2053;0.1373,52.1943?key=$API_KEY"
```

The key can go in the address as `key`, or in a header: `Authorization: Bearer YOUR_API_KEY`. Requests from a web page are allowed from any site, so a key used in a public page can be copied by its visitors.

All services (`route`, `table`, `match`, `trip`, `nearest`, `tile`) are in the [OSRM API documentation](https://github.com/Project-OSRM/osrm-backend/blob/v26.11.0/docs/http.md).

## Settings

| Variable | Default | What it does |
| --- | --- | --- |
| `MAP` | `Cambridge` | A city, a region, or the address of an `.osm.pbf` file |
| `PROFILE` | `car` | `car`, `bicycle` or `foot` |
| `API_KEY` | generated | Needed for every request. Empty means open to everyone. |
| `REFRESH_DAYS` | `30` | Fetch a fresh map when this one is older. `0` means never. |
| `THREADS` | `4` | More threads prepare the map faster and use more memory |
| `OSRM_OPTIONS` | empty | Extra options for `osrm-routed`, for example `--max-table-size 500` |

## Good to know

- The old map keeps answering while a fresh one is prepared, so leave room for the memory above and twice the volume. A request at the moment of the change can fail; send it again.
- After a restart the server is ready in about a second, because the prepared map stays on the volume.
- If the service stops while preparing, it probably ran out of memory. Raise the limit or choose a smaller region.
- Routes use normal speeds. There is no live traffic.

## Run it anywhere else

```sh
docker build -t osrm-server .
docker run -e MAP=Cambridge -e API_KEY=choose-one -p 8080:8080 -v osrm:/data osrm-server
```

## Licenses

[MIT](LICENSE). Includes [OSRM](https://github.com/Project-OSRM/osrm-backend) (BSD-2-Clause) and [Caddy](https://github.com/caddyserver/caddy) (Apache-2.0). Map data is © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) under the ODbL: show that credit wherever you show the routes. Not affiliated with the OSRM project.

Questions: open an issue.
