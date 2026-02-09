import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:intl/date_symbol_data_local.dart';

import 'storage/local_db.dart';
import 'notifications/notif_service.dart';
import 'notifications/notif_permissions.dart';
import 'notifications/notif_bootstrap.dart';
import 'screens/chat_screen.dart';
import 'screens/calendar_screen.dart';

Future<void> _initTimeZone() async {
  tzdata.initializeTimeZones();
  // Usamos tz.local directamente (sistema)
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Orientación vertical
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Inicializaciones
  await _initTimeZone();
  await initializeDateFormatting('es_ES', null);

  await Hive.initFlutter();
  await LocalDB.init();

  await NotifPermissions.ensure();
  await NotifService.init();

  // Reprogramar notificaciones futuras
  await NotifBootstrap.rescheduleFutureActivities();

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      const ChatScreen(),
      const CalendarScreen(),
    ];

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Mi IA Personal',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0A0E27),
      ),
      home: Scaffold(
        body: pages[index],
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: BottomNavigationBar(
            currentIndex: index,
            onTap: (i) => setState(() => index = i),
            backgroundColor: const Color(0xFF1A1F3A),
            selectedItemColor: Colors.blue,
            unselectedItemColor: Colors.grey,
            type: BottomNavigationBarType.fixed,
            elevation: 0,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.chat_bubble_outline),
                activeIcon: Icon(Icons.chat_bubble),
                label: "Chat",
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.calendar_month_outlined),
                activeIcon: Icon(Icons.calendar_month),
                label: "Calendario",
              ),
            ],
          ),
        ),
      ),
    );
  }
}
