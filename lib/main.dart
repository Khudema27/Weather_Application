import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(WeatherApp());
}

class WeatherApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Weather App',
      home: WeatherHomePage(),
    );
  }
}

class WeatherHomePage extends StatefulWidget {
  @override
  _WeatherHomePageState createState() => _WeatherHomePageState();
}

class _WeatherHomePageState extends State<WeatherHomePage> {
  final String apiKey = '6a9937bc1aa7ba6d418a51e545855636';
  final TextEditingController cityController =
      TextEditingController(text: 'London');

  Map<String, dynamic>? currentWeather;
  List<Map<String, dynamic>> dailyForecast = [];
  bool isLoading = false;
  String? errorMessage;
  List<String> searchHistory = [];
  bool isDarkBackground = false;

  @override
  void initState() {
    super.initState();
    loadSettings();
  }

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    String lastCity = prefs.getString('last_city') ?? 'London';
    List<String> history = prefs.getStringList('search_history') ?? [];
    bool darkBg = prefs.getBool('is_dark_bg') ?? false;

    setState(() {
      cityController.text = lastCity;
      searchHistory = history;
      isDarkBackground = darkBg;
    });

    fetchWeather(lastCity);
  }

  Future<void> fetchWeather(String city) async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final currentRes = await http.get(Uri.parse(
          'https://api.openweathermap.org/data/2.5/weather?q=$city&units=metric&appid=$apiKey'));

      if (currentRes.statusCode != 200) {
        throw Exception('City not found!');
      }

      final currentData = json.decode(currentRes.body);
      final lat = currentData['coord']['lat'];
      final lon = currentData['coord']['lon'];

      final forecastRes = await http.get(Uri.parse(
          'https://api.openweathermap.org/data/2.5/forecast?lat=$lat&lon=$lon&units=metric&appid=$apiKey'));
      final forecastData = json.decode(forecastRes.body);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_city', city);

      if (!searchHistory.contains(city)) {
        searchHistory.add(city);
        await prefs.setStringList('search_history', searchHistory);
      }

      setState(() {
        currentWeather = currentData;
        dailyForecast = getDailyForecast(forecastData['list']);
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        isLoading = false;
        errorMessage = e.toString();
      });
    }
  }

  List<Map<String, dynamic>> getDailyForecast(List forecastList) {
    Map<String, Map<String, dynamic>> days = {};
    for (var item in forecastList) {
      final date = DateTime.fromMillisecondsSinceEpoch(item['dt'] * 1000);
      final dateStr = date.toIso8601String().split('T')[0];
      final hour = date.hour;

      if (!days.containsKey(dateStr) ||
          (hour - 12).abs() < (days[dateStr]!['hour'] - 12).abs()) {
        days[dateStr] = {
          'date': date,
          'hour': hour,
          'temp': item['main']['temp'],
          'description': item['weather'][0]['description'],
          'icon': item['weather'][0]['icon'],
        };
      }
    }

    List<Map<String, dynamic>> daily = [];
    int index = 0;
    for (var value in days.values.take(7)) {
      daily.add({
        'dayName': index == 0 ? 'Today' : getDayName(value['date'].weekday),
        'temp': value['temp'],
        'description': value['description'],
        'icon': value['icon'],
      });
      index++;
    }

    return daily;
  }

  String getDayName(int dayIndex) {
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday'
    ];
    return days[dayIndex - 1];
  }

  Color getCardColor() {
    return isDarkBackground
        ? const Color.fromARGB(255, 73, 84, 151)!.withOpacity(0.6)
        : Colors.cyan[100]!.withOpacity(0.6);
  }

  void showHistoryDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor:
              isDarkBackground ? Colors.indigo[900] : Colors.cyan[50],
          title: Text(
            "Search History",
            style: TextStyle(
              color: isDarkBackground ? Colors.white : Colors.black,
            ),
          ),
          content: Container(
            width: double.maxFinite,
            child: searchHistory.isEmpty
                ? Text(
                    "No history available",
                    style: TextStyle(
                        color:
                            isDarkBackground ? Colors.white70 : Colors.black54),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        height: 200,
                        child: ListView.builder(
                          itemCount: searchHistory.length,
                          itemBuilder: (context, index) {
                            final city = searchHistory[index];
                            return ListTile(
                              title: Text(
                                city,
                                style: TextStyle(
                                    color: isDarkBackground
                                        ? Colors.white
                                        : Colors.black),
                              ),
                              trailing: IconButton(
                                icon: Icon(Icons.delete,
                                    color: isDarkBackground
                                        ? Colors.orangeAccent
                                        : Colors.red),
                                onPressed: () async {
                                  setState(() {
                                    searchHistory.removeAt(index);
                                  });
                                  final prefs =
                                      await SharedPreferences.getInstance();
                                  await prefs.setStringList(
                                      'search_history', searchHistory);
                                  Navigator.pop(context);
                                  showHistoryDialog();
                                },
                              ),
                              onTap: () {
                                Navigator.pop(context);
                                cityController.text = city;
                                fetchWeather(city);
                              },
                            );
                          },
                        ),
                      ),
                      SizedBox(height: 10),
                      ElevatedButton(
                        onPressed: () async {
                          setState(() {
                            searchHistory.clear();
                          });
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setStringList('search_history', []);
                          Navigator.pop(context);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isDarkBackground
                              ? Colors.orangeAccent
                              : Colors.cyan[300],
                        ),
                        child: Text("Clear History"),
                      ),
                    ],
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                "Close",
                style: TextStyle(
                    color:
                        isDarkBackground ? Colors.orangeAccent : Colors.blue),
              ),
            ),
          ],
        );
      },
    );
  }

  void toggleBackground() async {
    setState(() {
      isDarkBackground = !isDarkBackground;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_dark_bg', isDarkBackground);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: isDarkBackground ? Colors.indigo[900] : Colors.cyan[200],
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '🌤️ Weather Forecast',
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.white),
                  ),
                  IconButton(
                    onPressed: toggleBackground,
                    icon: Icon(
                      isDarkBackground ? Icons.light_mode : Icons.dark_mode,
                      color: Colors.orangeAccent,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: HoverButton(
                      onTap: () => fetchWeather(cityController.text),
                      child: TextField(
                        controller: cityController,
                        decoration: InputDecoration(
                          hintText: 'Enter city name...',
                          filled: true,
                          fillColor: isDarkBackground
                              ? Colors.indigo[700]
                              : Colors.cyan[100],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onSubmitted: (value) => fetchWeather(value),
                      ),
                    ),
                  ),
                  SizedBox(width: 10),
                  HoverButton(
                    onTap: () => fetchWeather(cityController.text),
                    child: Container(
                      padding:
                          EdgeInsets.symmetric(vertical: 12, horizontal: 20),
                      decoration: BoxDecoration(
                          color: Colors.blue,
                          borderRadius: BorderRadius.circular(10)),
                      child: Text('Search',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                  SizedBox(width: 10),
                  HoverButton(
                    onTap: showHistoryDialog,
                    child: Container(
                      padding:
                          EdgeInsets.symmetric(vertical: 12, horizontal: 20),
                      decoration: BoxDecoration(
                          color: Colors.orange,
                          borderRadius: BorderRadius.circular(10)),
                      child: Text('History',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 20),
              if (isLoading)
                Center(child: CircularProgressIndicator())
              else if (errorMessage != null)
                Center(
                  child: Text(
                    errorMessage!,
                    style: TextStyle(color: Colors.red, fontSize: 16),
                  ),
                )
              else if (currentWeather != null)
                Expanded(
                  child: ListView(
                    children: [
                      AnimatedOpacity(
                        duration: Duration(milliseconds: 800),
                        opacity: currentWeather != null ? 1 : 0,
                        child: buildCurrentWeatherCard(),
                      ),
                      SizedBox(height: 20),
                      buildForecastSection(),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildCurrentWeatherCard() {
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 800),
      tween: Tween<double>(begin: 0, end: 1),
      builder: (context, opacity, child) {
        return Opacity(
          opacity: opacity,
          child: Container(
            padding: EdgeInsets.all(30),
            decoration: BoxDecoration(
              color: getCardColor(),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Text(
                  currentWeather!['name'],
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),
                Image.network(
                  'https://openweathermap.org/img/wn/${currentWeather!['weather'][0]['icon']}@4x.png',
                  width: 150,
                  height: 150,
                ),
                Text(
                  '${currentWeather!['main']['temp'].round()}°C',
                  style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold),
                ),
                Text(
                  currentWeather!['weather'][0]['description'],
                  style: TextStyle(fontSize: 18),
                ),
                SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    buildDetailItem(
                        'Humidity', '${currentWeather!['main']['humidity']}%'),
                    buildDetailItem(
                        'Wind', '${currentWeather!['wind']['speed']} m/s'),
                    buildDetailItem('Feels Like',
                        '${currentWeather!['main']['feels_like'].round()}°C'),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget buildDetailItem(String label, String value) {
    return Column(
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 14,
                color: isDarkBackground ? Colors.white70 : Colors.black87)),
        Text(value,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget buildForecastSection() {
    return Column(
      children: [
        Text(
          '7-Day Forecast',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 10),
        Column(
          children: dailyForecast
              .asMap()
              .entries
              .map(
                (entry) => Container(
                  margin: EdgeInsets.symmetric(vertical: 5),
                  padding: EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: getCardColor(),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(entry.value['dayName'],
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      Image.network(
                        'https://openweathermap.org/img/wn/${entry.value['icon']}@2x.png',
                        width: 50,
                        height: 50,
                      ),
                      Expanded(
                        child: Text(
                          entry.value['description'],
                          textAlign: TextAlign.center,
                        ),
                      ),
                      Text('${entry.value['temp'].round()}°C',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              )
              .toList(),
        )
      ],
    );
  }
}

class HoverButton extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  HoverButton({required this.child, required this.onTap});

  @override
  _HoverButtonState createState() => _HoverButtonState();
}

class _HoverButtonState extends State<HoverButton> {
  bool hovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => hovering = true),
      onExit: (_) => setState(() => hovering = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: hovering ? 1.05 : 1.0,
          duration: Duration(milliseconds: 200),
          child: widget.child,
        ),
      ),
    );
  }
}
