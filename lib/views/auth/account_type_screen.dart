import 'package:flutter/material.dart';

import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/option_card.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';
import 'package:ruangscan/views/widgets/rs_text_field.dart';
import 'package:provider/provider.dart';
import 'package:ruangscan/viewmodels/session_view_model.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/repositories/auth_repository.dart';

enum AccountType { pribadi, organisasi }

/// M03 Jenis akun: the last step of sign-up.
class AccountTypeScreen extends StatefulWidget {
  const AccountTypeScreen({super.key, required this.user});

  final AppUser user;

  @override
  State<AccountTypeScreen> createState() => _AccountTypeScreenState();
}

class _AccountTypeScreenState extends State<AccountTypeScreen> {
  final _orgName = TextEditingController();
  AccountType? _type;
  String? _orgError;
  bool _typeError = false;

  @override
  void dispose() {
    _orgName.dispose();
    super.dispose();
  }

  bool _saving = false;

  Future<void> _next() async {
    setState(() {
      _typeError = _type == null;
      _orgError = _type == AccountType.organisasi && _orgName.text.trim().isEmpty ? 'Nama organisasi wajib diisi.' : null;
    });
    if (_typeError || _orgError != null) return;

    setState(() => _saving = true);
    final org = _type == AccountType.organisasi;
    await context.read<SessionViewModel>().startWith(
      widget.user,
      type: org ? WorkspaceType.org : WorkspaceType.personal,
      orgName: org ? _orgName.text.trim() : null,
    );
    if (!mounted) return;
    // Back to the root, which now shows the home shell.
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  void _pick(AccountType t) => setState(() {
    _type = t;
    _typeError = false;
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Jenis akun')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Mau dipakai untuk apa?', style: t.headlineMedium),
                    const SizedBox(height: 6),
                    Text('Satu akun boleh punya keduanya.', style: t.bodyLarge?.copyWith(color: RsColors.ink2)),
                    const SizedBox(height: 24),
                    OptionCard(
                      title: 'Pribadi',
                      description: 'Ukur rumah atau kontrakan sendiri. 1 properti, ekspor denah PDF. Gratis.',
                      selected: _type == AccountType.pribadi,
                      onTap: () => _pick(AccountType.pribadi),
                    ),
                    const SizedBox(height: 16),
                    OptionCard(
                      title: 'Organisasi',
                      description: 'Yayasan, sekolah, kontraktor, pengelola gedung. Banyak properti dan petugas.',
                      selected: _type == AccountType.organisasi,
                      onTap: () => _pick(AccountType.organisasi),
                    ),
                    if (_typeError)
                      const Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: Text(
                          'Pilih salah satu dulu.',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: RsColors.danger),
                        ),
                      ),
                    if (_type == AccountType.organisasi) ...[
                      const SizedBox(height: 28),
                      RsTextField(
                        label: 'Nama organisasi',
                        controller: _orgName,
                        hint: 'Contoh: SMA Averos',
                        errorText: _orgError,
                        autofocus: true,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _next(),
                        onChanged: (_) => _orgError == null ? null : setState(() => _orgError = null),
                      ),
                    ],
                    const SizedBox(height: 28),
                    Text('Punya undangan dari organisasi?', style: t.bodyLarge?.copyWith(color: RsColors.ink2)),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: RsLink(
                        'Buka link di email undangan',
                        onTap: () {
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(const SnackBar(content: Text('Buka email undangan, lalu ketuk link di dalamnya.')));
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Footer pinned to the bottom, as in the hi-fi
            Container(
              decoration: const BoxDecoration(
                color: RsColors.page,
                border: Border(top: BorderSide(color: RsColors.divider)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: RsButton(label: 'Lanjut', loading: _saving, onPressed: _next),
            ),
          ],
        ),
      ),
    );
  }
}
