.pragma library

// The world clock's offline place list: [name, country, IANA timezone,
// latitude, longitude]. Names are plain ASCII so typing matches them without
// accents. The coordinates are city centers, used only for the weather.
var places = [
    ["Honolulu", "United States", "Pacific/Honolulu", 21.31, -157.86],
    ["Anchorage", "United States", "America/Anchorage", 61.22, -149.90],
    ["Vancouver", "Canada", "America/Vancouver", 49.28, -123.12],
    ["Seattle", "United States", "America/Los_Angeles", 47.61, -122.33],
    ["San Francisco", "United States", "America/Los_Angeles", 37.77, -122.42],
    ["Los Angeles", "United States", "America/Los_Angeles", 34.05, -118.24],
    ["Las Vegas", "United States", "America/Los_Angeles", 36.17, -115.14],
    ["Phoenix", "United States", "America/Phoenix", 33.45, -112.07],
    ["Denver", "United States", "America/Denver", 39.74, -104.99],
    ["Calgary", "Canada", "America/Edmonton", 51.05, -114.07],
    ["Mexico City", "Mexico", "America/Mexico_City", 19.43, -99.13],
    ["Dallas", "United States", "America/Chicago", 32.78, -96.80],
    ["Houston", "United States", "America/Chicago", 29.76, -95.37],
    ["Austin", "United States", "America/Chicago", 30.27, -97.74],
    ["Chicago", "United States", "America/Chicago", 41.88, -87.63],
    ["Atlanta", "United States", "America/New_York", 33.75, -84.39],
    ["Miami", "United States", "America/New_York", 25.76, -80.19],
    ["Toronto", "Canada", "America/Toronto", 43.65, -79.38],
    ["Montreal", "Canada", "America/Toronto", 45.50, -73.57],
    ["Washington", "United States", "America/New_York", 38.91, -77.04],
    ["New York", "United States", "America/New_York", 40.71, -74.01],
    ["Boston", "United States", "America/New_York", 42.36, -71.06],
    ["Havana", "Cuba", "America/Havana", 23.11, -82.37],
    ["Panama City", "Panama", "America/Panama", 8.98, -79.52],
    ["Bogota", "Colombia", "America/Bogota", 4.71, -74.07],
    ["Lima", "Peru", "America/Lima", -12.05, -77.04],
    ["Santiago", "Chile", "America/Santiago", -33.45, -70.67],
    ["Caracas", "Venezuela", "America/Caracas", 10.48, -66.90],
    ["Buenos Aires", "Argentina", "America/Argentina/Buenos_Aires", -34.60, -58.38],
    ["Sao Paulo", "Brazil", "America/Sao_Paulo", -23.55, -46.63],
    ["Rio de Janeiro", "Brazil", "America/Sao_Paulo", -22.91, -43.17],

    ["Reykjavik", "Iceland", "Atlantic/Reykjavik", 64.15, -21.94],
    ["Lisbon", "Portugal", "Europe/Lisbon", 38.72, -9.14],
    ["Dublin", "Ireland", "Europe/Dublin", 53.35, -6.26],
    ["London", "United Kingdom", "Europe/London", 51.51, -0.13],
    ["Madrid", "Spain", "Europe/Madrid", 40.42, -3.70],
    ["Barcelona", "Spain", "Europe/Madrid", 41.39, 2.17],
    ["Paris", "France", "Europe/Paris", 48.86, 2.35],
    ["Brussels", "Belgium", "Europe/Brussels", 50.85, 4.35],
    ["Amsterdam", "Netherlands", "Europe/Amsterdam", 52.37, 4.90],
    ["Zurich", "Switzerland", "Europe/Zurich", 47.38, 8.54],
    ["Milan", "Italy", "Europe/Rome", 45.46, 9.19],
    ["Rome", "Italy", "Europe/Rome", 41.90, 12.50],
    ["Berlin", "Germany", "Europe/Berlin", 52.52, 13.41],
    ["Munich", "Germany", "Europe/Berlin", 48.14, 11.58],
    ["Frankfurt", "Germany", "Europe/Berlin", 50.11, 8.68],
    ["Copenhagen", "Denmark", "Europe/Copenhagen", 55.68, 12.57],
    ["Oslo", "Norway", "Europe/Oslo", 59.91, 10.75],
    ["Stockholm", "Sweden", "Europe/Stockholm", 59.33, 18.07],
    ["Vienna", "Austria", "Europe/Vienna", 48.21, 16.37],
    ["Prague", "Czechia", "Europe/Prague", 50.08, 14.44],
    ["Budapest", "Hungary", "Europe/Budapest", 47.50, 19.04],
    ["Warsaw", "Poland", "Europe/Warsaw", 52.23, 21.01],
    ["Athens", "Greece", "Europe/Athens", 37.98, 23.73],
    ["Helsinki", "Finland", "Europe/Helsinki", 60.17, 24.94],
    ["Kyiv", "Ukraine", "Europe/Kyiv", 50.45, 30.52],
    ["Bucharest", "Romania", "Europe/Bucharest", 44.43, 26.10],
    ["Istanbul", "Turkey", "Europe/Istanbul", 41.01, 28.98],
    ["Moscow", "Russia", "Europe/Moscow", 55.76, 37.62],

    ["Casablanca", "Morocco", "Africa/Casablanca", 33.57, -7.59],
    ["Accra", "Ghana", "Africa/Accra", 5.60, -0.19],
    ["Lagos", "Nigeria", "Africa/Lagos", 6.52, 3.38],
    ["Cairo", "Egypt", "Africa/Cairo", 30.04, 31.24],
    ["Cape Town", "South Africa", "Africa/Johannesburg", -33.92, 18.42],
    ["Johannesburg", "South Africa", "Africa/Johannesburg", -26.20, 28.05],
    ["Nairobi", "Kenya", "Africa/Nairobi", -1.29, 36.82],
    ["Addis Ababa", "Ethiopia", "Africa/Addis_Ababa", 9.03, 38.74],

    ["Tel Aviv", "Israel", "Asia/Jerusalem", 32.09, 34.78],
    ["Riyadh", "Saudi Arabia", "Asia/Riyadh", 24.71, 46.68],
    ["Doha", "Qatar", "Asia/Qatar", 25.29, 51.53],
    ["Dubai", "United Arab Emirates", "Asia/Dubai", 25.20, 55.27],
    ["Abu Dhabi", "United Arab Emirates", "Asia/Dubai", 24.45, 54.38],
    ["Tehran", "Iran", "Asia/Tehran", 35.69, 51.39],
    ["Kabul", "Afghanistan", "Asia/Kabul", 34.56, 69.21],
    ["Tashkent", "Uzbekistan", "Asia/Tashkent", 41.30, 69.24],
    ["Karachi", "Pakistan", "Asia/Karachi", 24.86, 67.00],
    ["Lahore", "Pakistan", "Asia/Karachi", 31.55, 74.34],
    ["Mumbai", "India", "Asia/Kolkata", 19.08, 72.88],
    ["Delhi", "India", "Asia/Kolkata", 28.61, 77.21],
    ["Bengaluru", "India", "Asia/Kolkata", 12.97, 77.59],
    ["Chennai", "India", "Asia/Kolkata", 13.08, 80.27],
    ["Kolkata", "India", "Asia/Kolkata", 22.57, 88.36],
    ["Colombo", "Sri Lanka", "Asia/Colombo", 6.93, 79.86],
    ["Kathmandu", "Nepal", "Asia/Kathmandu", 27.72, 85.32],
    ["Pokhara", "Nepal", "Asia/Kathmandu", 28.21, 83.99],
    ["Thimphu", "Bhutan", "Asia/Thimphu", 27.47, 89.64],
    ["Dhaka", "Bangladesh", "Asia/Dhaka", 23.81, 90.41],
    ["Yangon", "Myanmar", "Asia/Yangon", 16.87, 96.20],
    ["Bangkok", "Thailand", "Asia/Bangkok", 13.76, 100.50],
    ["Hanoi", "Vietnam", "Asia/Ho_Chi_Minh", 21.03, 105.85],
    ["Ho Chi Minh City", "Vietnam", "Asia/Ho_Chi_Minh", 10.82, 106.63],
    ["Jakarta", "Indonesia", "Asia/Jakarta", -6.21, 106.85],
    ["Kuala Lumpur", "Malaysia", "Asia/Kuala_Lumpur", 3.14, 101.69],
    ["Singapore", "Singapore", "Asia/Singapore", 1.35, 103.82],
    ["Hong Kong", "China", "Asia/Hong_Kong", 22.32, 114.17],
    ["Shenzhen", "China", "Asia/Shanghai", 22.54, 114.06],
    ["Shanghai", "China", "Asia/Shanghai", 31.23, 121.47],
    ["Beijing", "China", "Asia/Shanghai", 39.90, 116.41],
    ["Taipei", "Taiwan", "Asia/Taipei", 25.03, 121.57],
    ["Manila", "Philippines", "Asia/Manila", 14.60, 120.98],
    ["Seoul", "South Korea", "Asia/Seoul", 37.57, 126.98],
    ["Tokyo", "Japan", "Asia/Tokyo", 35.68, 139.69],
    ["Osaka", "Japan", "Asia/Tokyo", 34.69, 135.50],

    ["Perth", "Australia", "Australia/Perth", -31.95, 115.86],
    ["Adelaide", "Australia", "Australia/Adelaide", -34.93, 138.60],
    ["Brisbane", "Australia", "Australia/Brisbane", -27.47, 153.03],
    ["Sydney", "Australia", "Australia/Sydney", -33.87, 151.21],
    ["Melbourne", "Australia", "Australia/Melbourne", -37.81, 144.96],
    ["Auckland", "New Zealand", "Pacific/Auckland", -36.85, 174.76],
    ["Wellington", "New Zealand", "Pacific/Auckland", -41.29, 174.78],
    ["Suva", "Fiji", "Pacific/Fiji", -18.14, 178.44]
]

function place(row) {
    return { name: row[0], country: row[1], tz: row[2], lat: row[3], lon: row[4] }
}

function byName(name) {
    for (var i = 0; i < places.length; i++) {
        if (places[i][0] === name) return place(places[i])
    }
    return null
}

// Places whose name starts with the query come first, then places whose
// name or country contains it. Timezone names are left out on purpose: they
// made "new" match every city that shares New York's zone.
function search(query) {
    var q = String(query || "").trim().toLowerCase()
    if (q === "") return []
    var starts = []
    var contains = []
    for (var i = 0; i < places.length; i++) {
        var row = places[i]
        var name = row[0].toLowerCase()
        if (name.indexOf(q) === 0) {
            starts.push(place(row))
        } else if (name.indexOf(q) > 0 || row[1].toLowerCase().indexOf(q) >= 0) {
            contains.push(place(row))
        }
    }
    return starts.concat(contains)
}
