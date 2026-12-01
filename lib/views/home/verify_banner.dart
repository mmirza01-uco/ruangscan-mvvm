import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'package:ruangscan/viewmodels/session_view_model.dart';
import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';
import 'package:ruangscan/views/widgets/rs_parts.dart';
import 'package:ruangscan/repositories/auth_repository.dart';

/// A03: reminder until the email is verified. The app stays usable; closing hides it until next launch.
class VerifyBanner extends StatefulWidget {
  const VerifyBanner({super.key});

  @override
  State<VerifyBanner> createState() => _VerifyBannerState();
}

class _VerifyBannerState extends State<VerifyBanner> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } on AuthException catch (e) {
      if (mounted) showToast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SessionViewModel>(
      builder: (context, sessionVm, _) {
        if (!sessionVm.showVerifyBanner) return const SizedBox.shrink();
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 10),
          decoration: const BoxDecoration(
            color: RsColors.warnSoft,
            border: Border(bottom: BorderSide(color: RsColors.warn)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(Icons.mail_outline, size: 20, color: RsColors.warn),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Verifikasi email kamu', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    Text('Link dikirim ke ${sessionVm.user!.email}.', style: const TextStyle(fontSize: 14, color: RsColors.ink2)),
                    Wrap(
                      spacing: 20,
                      children: [
                        RsLink(
                          'Kirim ulang',
                          size: 14,
                          onTap: _busy
                              ? null
                              : () => _run(() async {
                                  await sessionVm.resendVerification();
                                  if (mounted) showToast(this.context, 'Link verifikasi dikirim ulang.');
                                }),
                        ),
                        RsLink(
                          'Sudah, cek lagi',
                          size: 14,
                          onTap: _busy
                              ? null
                              : () => _run(() async {
                                  final ok = await sessionVm.checkVerified();
                                  if (mounted) showToast(this.context, ok ? 'Email sudah terverifikasi.' : 'Belum terverifikasi. Buka link di email dulu.');
                                }),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Tutup',
                onPressed: sessionVm.hideVerifyBanner,
                icon: const Icon(Icons.close, size: 20, color: RsColors.ink2),
              ),
            ],
          ),
        );
      },
    );
  }
}
