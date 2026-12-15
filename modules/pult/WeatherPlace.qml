import QtQuick
import Quickshell.Io
import qs.config

// Погода для ще одного міста (Налаштування → Пульт, Config.weatherCities): ті самі поля, що
// в services/Weather, і той самий Open-Meteo, але окремо -- віджет на столі не перемикається,
// поки дивишся інше місто в Пульті.
QtObject {
    id: root

    property string city: ""
    property string place: ""
    property bool known: false
    property real temperature: 0
    property int code: 0
    property bool day: true
    property var hours: []
    property real feels: 0
    property real wind: 0
    property int humidity: 0
    property var days: []
    property string failed: ""
    property date sunrise: new Date(new Date().setHours(6, 0, 0, 0))
    property date sunset: new Date(new Date().setHours(18, 0, 0, 0))

    onCityChanged: refresh()
    Component.onCompleted: refresh()

    function refresh() {
        known = false;
        failed = "";
        if (!city)
            return;
        fetch.command = ["sh", "-c", `
            where=$(curl -sf --max-time 15 -G https://geocoding-api.open-meteo.com/v1/search --data-urlencode "name=$1" -d count=1 -d "language=$2") || exit 2
            lat=$(printf '%s' "$where" | jq -r '.results[0].latitude // empty'); lon=$(printf '%s' "$where" | jq -r '.results[0].longitude // empty')
            [ -n "$lat" ] || exit 3
            printf '%s\\n' "$(printf '%s' "$where" | jq -r '.results[0].name')"
            curl -sf --max-time 15 "https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current=temperature_2m,weather_code,is_day,apparent_temperature,relative_humidity_2m,wind_speed_10m&hourly=temperature_2m,weather_code,is_day&forecast_hours=7&daily=sunrise,sunset,weather_code,temperature_2m_max,temperature_2m_min&forecast_days=7&timezone=auto" || exit 2`, "-", city, Lang.code];
        fetch.running = true;
    }

    property Process fetch: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                const cut = text.indexOf("\n");
                if (cut < 0)
                    return;
                try {
                    const answer = JSON.parse(text.slice(cut + 1));
                    root.place = text.slice(0, cut);
                    root.temperature = answer.current.temperature_2m;
                    root.code = answer.current.weather_code;
                    root.day = answer.current.is_day === 1;
                    root.feels = answer.current.apparent_temperature ?? root.temperature;
                    root.wind = answer.current.wind_speed_10m ?? 0;
                    root.humidity = answer.current.relative_humidity_2m ?? 0;
                    const hourly = answer.hourly;
                    root.hours = hourly.time.slice(1).map((time, i) => ({ time: new Date(time), temperature: hourly.temperature_2m[i + 1], code: hourly.weather_code[i + 1], day: hourly.is_day[i + 1] === 1 }));
                    const daily = answer.daily ?? {};
                    if (daily.sunrise?.[0]) {
                        root.sunrise = new Date(daily.sunrise[0]);
                        root.sunset = new Date(daily.sunset[0]);
                    }
                    root.days = (daily.time ?? []).map((date, i) => ({ date: new Date(date + "T12:00"), code: daily.weather_code?.[i] ?? 0, low: daily.temperature_2m_min?.[i] ?? 0, high: daily.temperature_2m_max?.[i] ?? 0 }));
                    root.known = true;
                } catch (error) {
                    root.failed = "Немає мережі.";
                }
            }
        }
        onExited: code => {
            if (code === 3)
                root.failed = "Такого міста не знайшлось.";
            else if (code !== 0)
                root.failed = "Немає мережі.";
        }
    }

    property Timer every: Timer {
        running: root.city !== ""
        repeat: true
        interval: 20 * 60 * 1000
        onTriggered: root.refresh()
    }
}
