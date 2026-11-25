import 'package:flutter/material.dart';
import 'package:supabase/supabase.dart';

class CloudAccount extends StatefulWidget {
  const CloudAccount({super.key, required this.client});
  final SupabaseClient client;

  @override
  State<CloudAccount> createState() => _CloudAccountState();
}

class _CloudAccountState extends State<CloudAccount> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  String? message;
  Future<List<Map<String, dynamic>>>? companies;

  GoTrueClient get auth => widget.client.auth;

  @override
  void initState() {
    super.initState();
    if (auth.currentSession != null) loadCompanies();
  }

  void loadCompanies() {
    companies = widget.client
        .from('company_members')
        .select('role, companies(name)')
        .order('company_id');
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit({bool register = false, bool signOut = false}) async {
    if (!signOut && (email.text.trim().isEmpty || password.text.isEmpty)) {
      setState(() => message = 'Email va parolni kiriting.');
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      if (signOut) {
        await auth.signOut();
      } else if (register) {
        await auth.signUp(email: email.text.trim(), password: password.text);
      } else {
        await auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
      if (!mounted) return;
      password.clear();
      setState(() {
        if (auth.currentSession != null) {
          loadCompanies();
        } else {
          companies = null;
          if (register)
            message = 'Tasdiqlash xatini tekshiring, so‘ng tizimga kiring.';
        }
      });
    } catch (_) {
      if (mounted)
        setState(
          () => message =
              'Amal bajarilmadi. Aloqa va akkaunt ma’lumotlarini tekshiring.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Server akkaunti')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (auth.currentSession == null) ...[
              TextField(
                controller: email,
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
              ),
              TextField(
                controller: password,
                decoration: const InputDecoration(labelText: 'Parol'),
                obscureText: true,
                autofillHints: const [AutofillHints.password],
              ),
              FilledButton(
                onPressed: busy ? null : () => submit(),
                child: const Text('Kirish'),
              ),
              OutlinedButton(
                onPressed: busy ? null : () => submit(register: true),
                child: const Text('Ro‘yxatdan o‘tish'),
              ),
            ] else ...[
              Text(auth.currentUser?.email ?? ''),
              FutureBuilder(
                future: companies,
                builder: (context, data) {
                  if (data.hasError) {
                    return TextButton(
                      onPressed: () => setState(loadCompanies),
                      child: const Text('Firmalarni qayta yuklash'),
                    );
                  }
                  if (!data.hasData) return const LinearProgressIndicator();
                  final rows = data.data!;
                  if (rows.isEmpty)
                    return const Text('Sizga firma hali biriktirilmagan.');
                  return Column(
                    children: [
                      for (final row in rows)
                        ListTile(
                          title: Text(row['companies']['name'] as String),
                          subtitle: Text(switch (row['role']) {
                            'owner' => 'Firma egasi',
                            'admin' => 'Administrator',
                            'director' => 'Direktor',
                            'timekeeper' => 'Puantor',
                            'finance' => 'Buxgalter',
                            _ => 'Ishchi',
                          }),
                        ),
                    ],
                  );
                },
              ),
              OutlinedButton(
                onPressed: busy ? null : () => submit(signOut: true),
                child: const Text('Akkauntdan chiqish'),
              ),
            ],
            if (busy) const LinearProgressIndicator(),
            if (message case final status?) Text(status),
          ],
        ),
      ),
    ),
  );
}
