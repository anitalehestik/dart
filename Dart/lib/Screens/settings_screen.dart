import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme_provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.themeMode == ThemeMode.dark;

    return Scaffold(
      appBar: AppBar(title: Text('Настройки')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            SwitchListTile(
              title: Text('Тёмная тема'),
              value: isDark,
              onChanged: (value) {
                themeProvider.toggleTheme(value);
              },
            ),
            Divider(),
            ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('О приложении'),
              subtitle: Text('Версия 1.0'),
              onTap: () {
                showAboutDialog(
                  context: context,
                  applicationName: 'Мой день',
                  applicationVersion: '1.0',
                  children: [
                    Text('Приложение для задач, заметок и прогноза погоды.'),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
