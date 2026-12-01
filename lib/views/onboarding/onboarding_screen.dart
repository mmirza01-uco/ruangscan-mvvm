import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'package:ruangscan/viewmodels/app_view_model.dart';
import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/plan_view.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';

/// S01 Pengenalan: three short pages, shown once on first launch.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;

  static const _content = [
    ('Ukur ruangan, foto, unggah', 'Denah dibuat dari ukuranmu. Edit dan ekspor di komputer lewat web app.'),
    ('Tetap jalan tanpa sinyal', 'Ukuran dan foto tersimpan di HP. Unggah berjalan sendiri begitu ada sinyal.'),
    ('Rapikan di komputer', 'Admin membuka denah di web app, merapikannya, lalu mengekspor PDF untuk dibagikan.'),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _done() => context.read<AppViewModel>().finishOnboarding();

  @override
  Widget build(BuildContext context) {
    final last = _page == _content.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _done,
                child: const Text(
                  'Lewati',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: RsColors.primary,
                    decoration: TextDecoration.underline,
                    decorationColor: RsColors.primary,
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: _content.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 12),
                      Expanded(child: Center(child: _art(i))),
                      const SizedBox(height: 28),
                      Text(_content[i].$1, style: Theme.of(context).textTheme.headlineMedium),
                      const SizedBox(height: 10),
                      Text(_content[i].$2, style: const TextStyle(fontSize: 17, height: 1.5, color: RsColors.ink2)),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Row(
                children: [
                  for (var i = 0; i < _content.length; i++)
                    Container(
                      width: i == _page ? 24 : 8,
                      height: 8,
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(color: i == _page ? RsColors.primary : RsColors.divider, borderRadius: BorderRadius.circular(4)),
                    ),
                  const Spacer(),
                  Text('${_page + 1} dari ${_content.length}', style: const TextStyle(fontSize: 14, color: RsColors.ink2)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: RsButton(
                label: last ? 'Mulai' : 'Lanjut',
                onPressed: last ? _done : () => _pages.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _art(int i) {
    switch (i) {
      case 0:
        return PlanView(
          corners: ShapeFactory.build(ShapeKind.rect, [8000, 7200]),
          openings: const [
            Opening(type: OpeningType.pintu, wall: 2, offsetMm: 1000, widthMm: 900),
            Opening(type: OpeningType.jendela, wall: 0, offsetMm: 2800, widthMm: 1600),
          ],
          activeWall: 0,
          height: 260,
        );
      case 1:
        return const Icon(Icons.cloud_off_outlined, size: 120, color: RsColors.c300);
      default:
        return const Icon(Icons.desktop_windows_outlined, size: 120, color: RsColors.c300);
    }
  }
}
