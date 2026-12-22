#!/usr/bin/env bash
# Waybar weather module using wttr.in's JSON endpoint.
# Prints one JSON object: current conditions for the bar and a 3-day,
# 4-part forecast grid for the tooltip.
# Override the location with: LOCATION="Amsterdam" ./weather.sh

set -u

LOCATION_ENCODED="$(jq -rn --arg value "$LOCATION" '$value | @uri')"
URL="https://wttr.in/${LOCATION_ENCODED}?format=j1"

fallback() {
    jq -cn --arg location "$LOCATION" \
        '{text:"Weather unavailable", tooltip:($location + "\nWeather data unavailable")}'
}

fetch_weather() {
    local weather_json
    weather_json="$(curl -fsSL \
        --connect-timeout 3 \
        --max-time 12 \
        "$URL" 2>/dev/null)" || return 1

    jq -ce --arg location "$LOCATION" '
    def repeat($char; $count):
        if $count <= 0 then ""
        else reduce range(0; $count) as $_ (""; . + $char)
        end;

    def clip($value; $width):
        ($value | tostring) as $text
        | if ($text | length) <= $width then $text
          elif $width <= 1 then "…"
          else $text[0:($width - 1)] + "…"
          end;

    def pad_right($value; $width):
        clip($value; $width) as $text
        | $text + repeat(" "; ($width - ($text | length)));

    def pad_center($value; $width):
        clip($value; $width) as $text
        | (($width - ($text | length)) / 2 | floor) as $left
        | repeat(" "; $left) + $text
          + repeat(" "; ($width - ($text | length) - $left));

    def border($left; $joint; $right):
        repeat("─"; 20) as $segment
        | $left + ([$segment, $segment, $segment, $segment] | join($joint)) + $right;

    def gridrow($values):
        "│" + ($values | map(" " + pad_right(.; 18) + " ") | join("│")) + "│";

    def headerrow($values):
        "│" + ($values | map(" " + pad_center(.; 18) + " ") | join("│")) + "│";

    def value($item; $fallback):
        if $item == null or $item == "" then $fallback
        else ($item | tostring)
        end;

    def signed($item):
        ($item | tonumber?) as $number
        | if $number == null then "?"
          elif $number > 0 then "+" + ($number | tostring)
          else ($number | tostring)
          end;

    def wind_arrow($direction):
        ({
            N:"↑", NNE:"↗", NE:"↗", ENE:"↗",
            E:"→", ESE:"↘", SE:"↘", SSE:"↘",
            S:"↓", SSW:"↙", SW:"↙", WSW:"↙",
            W:"←", WNW:"↖", NW:"↖", NNW:"↖"
        }[($direction // "")] // "·");

    # The wttr.in j1 endpoint normally supplies 3-hour slots. Pick the
    # closest slot to 09:00, 12:00, 18:00 and 21:00 for each day part.
    def hour_for($day; $target):
        [($day.hourly // [])[]
            | . as $hour
            | (((($hour.time // "0") | tonumber?) // 0) - $target) as $delta
            | {hour: $hour, distance: (if $delta < 0 then -$delta else $delta end)}
        ]
        | sort_by(.distance)
        | (.[0].hour // {});

    def cell($hour):
        [
            value($hour.weatherDesc[0].value; "Unknown"),
            (signed($hour.tempC) + "°C / " + signed($hour.FeelsLikeC) + "°"),
            (wind_arrow($hour.winddir16Point) + " " + value($hour.windspeedKmph; "?") + " km/h"),
            (value($hour.visibility; "?") + "km · "
             + value($hour.precipMM; "?") + "mm · "
             + value($hour.chanceofrain; "?") + "%")
        ] | map(clip(.; 18));

    def day_heading($day):
        (try ($day.date | strptime("%Y-%m-%d") | strftime("%a %d %b"))
         catch ($day.date // "Forecast")) as $date
        | $date + "   High " + signed($day.maxtempC) + "°C"
          + "   Low " + signed($day.mintempC) + "°C";

    def day_block($day):
        cell(hour_for($day; 900)) as $morning
        | cell(hour_for($day; 1200)) as $noon
        | cell(hour_for($day; 1800)) as $evening
        | cell(hour_for($day; 2100)) as $night
        | [
            day_heading($day),
            border("┌"; "┬"; "┐"),
            gridrow(["Morning", "Noon", "Evening", "Night"]),
            border("├"; "┼"; "┤"),
            gridrow([$morning[0], $noon[0], $evening[0], $night[0]]),
            gridrow([$morning[1], $noon[1], $evening[1], $night[1]]),
            gridrow([$morning[2], $noon[2], $evening[2], $night[2]]),
            gridrow([$morning[3], $noon[3], $evening[3], $night[3]]),
            border("└"; "┴"; "┘"),
            ""
        ];

    def xml_escape:
        gsub("&"; "&amp;")
        | gsub("<"; "&lt;")
        | gsub(">"; "&gt;");

    if ((.weather // []) | length) == 0 then
        error("missing forecast")
    else
        (.current_condition[0] // {}) as $current
        | .weather[0:3] as $days
        | value($current.weatherDesc[0].value; "Unknown") as $condition
        | signed($current.temp_C) as $temperature
        | signed($current.FeelsLikeC) as $feels
        | (
            [$current.winddir16Point // "", value($current.windspeedKmph; "?") + " km/h"]
            | join(" ")
          ) as $current_wind
        | (
            [
                $location + "  ·  Current weather",
                ($condition + "  " + $temperature + "°C  (feels " + $feels + "°C)"),
                ("Wind: " + $current_wind
                 + "  ·  Humidity: " + value($current.humidity; "?") + "%"
                 + "  ·  Precipitation: " + value($current.precipMM; "?") + " mm"),
                "",
                ($days | map(day_block(.)) | add | .[])
            ] | join("\r")
          ) as $tooltip
        | {
            text: ($temperature + "°C " + $condition),
            tooltip: ("<tt>" + ($tooltip | xml_escape) + "</tt>")
          }
    end
' <<< "$weather_json" 2>/dev/null
}

# Retry at these offsets from the start of this Waybar refresh.
start=$SECONDS
for offset in 0 15 30 60 360; do
    delay=$((start + offset - SECONDS))
    if (( delay > 0 )); then
        sleep "$delay"
    fi
    if output="$(fetch_weather)"; then
        printf '%s\n' "$output"
        exit 0
    fi
done

fallback
