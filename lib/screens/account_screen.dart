import 'package:flutter/material.dart';

import '../api.dart';
import '../backup.dart';
import '../main.dart';
import '../settings.dart';
import '../theme.dart';
import '../widgets/brand.dart';
import 'backup_screen.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  Map<String, dynamic>? _me;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final me = await Settings.api().me();
      setState(() => _me = me);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Uitloggen?'),
        content: const Text('De automatische back-up stopt tot je weer inlogt. Je foto\'s blijven gewoon in LeliCloud staan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuleren')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Uitloggen')),
        ],
      ),
    );
    if (ok != true) return;
    Backup.stop();
    await Settings.api().logout();
    await Settings.setToken(null);
    await Settings.setSetupDone(false);
    await Backup.schedule(); // zet de achtergrondtaak uit
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const Root()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final me = _me;
    final user = me == null ? null : Map<String, dynamic>.from(me['user'] as Map);
    final stats = me == null ? null : Map<String, dynamic>.from(me['stats'] as Map);
    final quota = me?['quota_bytes'] as num?;
    final used = (stats?['bytes'] as num?) ?? 0;
    final pct = quota == null || quota == 0 ? null : (used / quota).clamp(0.0, 1.0);
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: const TextStyle(color: LC.danger))),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: CircleAvatar(
                radius: 26,
                backgroundColor: LC.blue,
                child: Text((user?['display_name'] as String? ?? '?').substring(0, 1).toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
              ),
              title: Text(user?['display_name'] as String? ?? '…', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              subtitle: Text('@${user?['username'] ?? Settings.username}'),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Opslag', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(quota == null ? '${fmtBytes(used)} gebruikt · geen limiet' : '${fmtBytes(used)} van ${fmtBytes(quota)} gebruikt',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                if (pct != null) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: pct.toDouble(),
                      minHeight: 8,
                      color: pct >= .95 ? LC.danger : (pct >= .8 ? const Color(0xFFF59E0B) : LC.blue),
                      backgroundColor: LC.blue.withOpacity(.12),
                    ),
                  ),
                ],
                if (((stats?['trash'] as num?) ?? 0) > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text("Foto's in de prullenbak tellen mee tot je ze definitief verwijdert (via de website).",
                        style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.cloud_upload_outlined, color: LC.blue),
              title: const Text('Back-up van je telefoon'),
              subtitle: const Text("Instellingen en voortgang van de automatische back-up"),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BackupScreen())),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.verified_user_outlined),
                title: const Text('Tweestapsverificatie'),
                subtitle: Text(user == null
                    ? '…'
                    : user['mfa_enabled'] == true
                        ? 'Aan'
                        : 'Uit · instellen kan via de website (klik op je naam)'),
              ),
              ListTile(leading: const Icon(Icons.dns_outlined), title: const Text('Server'), subtitle: Text(Settings.server)),
              ListTile(leading: const Icon(Icons.info_outline), title: const Text('Versie'), subtitle: Text('App 0.3.1 · server ${me?['version'] ?? '…'}')),
            ]),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: LC.danger, minimumSize: const Size.fromHeight(48)),
            onPressed: _logout,
            icon: const Icon(Icons.logout),
            label: const Text('Uitloggen'),
          ),
          const SizedBox(height: 28),
          const Center(child: Opacity(opacity: .6, child: Brand(size: 16))),
        ]),
      ),
    );
  }
}
