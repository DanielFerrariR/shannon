import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../main.dart' show CmuxApp;
import '../services/notify_service.dart';
import '../services/platform.dart';
import '../theme.dart';
import 'bridge_help_screen.dart';
import 'theme_setting.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool? _notifications;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // The switch shows the saved choice, read at once. Asking whether the
  // service runs can take seconds while it starts, which flipped the switch
  // from off to on after opening Settings.
  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final on = !kIsWeb && (prefs.getBool('notifications_enabled') ?? true);
    if (mounted) setState(() => _notifications = on);
  }

  Future<void> _setNotifications(bool on) async {
    setState(() => _notifications = on);
    final prefs = await SharedPreferences.getInstance();
    if (on) {
      final granted = await NotifyService.requestPermissions();
      if (!granted) {
        if (mounted) {
          setState(() => _notifications = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Notification permission denied')),
          );
        }
        return;
      }
      await prefs.setBool('notifications_enabled', true);
      await NotifyService.requestBatteryExemption();
      await NotifyService.start();
    } else {
      await prefs.setBool('notifications_enabled', false);
      await NotifyService.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppStateScope.of(context);
    final t = CmuxTheme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          ListTile(
            leading: Icon(
              Icons.lan,
              color: app.connected ? t.success : t.danger,
            ),
            title: Text(app.connection.label),
            subtitle: Text(
              app.connected
                  ? 'Connected over Tailscale'
                  : (app.error ?? 'Not connected'),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.terminal),
            title: const Text('Mac bridge'),
            subtitle: const Text(
              'Commands to check it, pair again, update it or change the token',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const BridgeHelpScreen()),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_outlined),
            title: const Text('Agent notifications'),
            subtitle: Text(
              isIOS
                  ? 'Alerts "agent finished" and "needs input" while Shannon is open. In the background, iOS lets it check only every 15 minutes or more, so alerts can arrive late.'
                  : 'Keeps a quiet background connection so "agent finished" and "needs input" alerts reach this phone.',
            ),
            value: _notifications ?? false,
            onChanged: _notifications == null ? null : _setNotifications,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.forum_outlined),
            title: const Text('Agent conversations'),
            subtitle: const Text(
              'Show Claude Code tabs as a chat laid out for the phone. Off, '
              'they show the terminal itself; turn on Fit to phone in a '
              'tab\'s menu to size it to the phone.',
            ),
            value: app.agentConversations,
            onChanged: app.setAgentConversations,
          ),
          if (!isIOS)
            const ListTile(
              leading: Icon(Icons.battery_saver_outlined),
              title: Text('Allow running in background'),
              subtitle: Text(
                'Exempt Shannon from battery optimization so Android doesn\'t stop the connection.',
              ),
              onTap: NotifyService.requestBatteryExemption,
            ),
          const Divider(),
          const ThemeSetting(),
          const Divider(),
          ListTile(
            leading: Icon(Icons.logout, color: t.danger),
            title: const Text('Disconnect & forget this Mac'),
            onTap: () async {
              await NotifyService.stop();
              if (context.mounted) unawaited(CmuxApp.of(context).forget());
            },
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy policy'),
            subtitle: const Text('Shannon collects no data'),
            onTap: () => launchUrl(
              Uri.parse(
                'https://github.com/DanielFerrariR/shannon/blob/main/PRIVACY.md',
              ),
              mode: LaunchMode.externalApplication,
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Unofficial client. Not affiliated with manaflow / cmux.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
