import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:per_habit/features/missions/domain/mission.dart';
import 'package:per_habit/features/missions/presentation/controllers/missions_provider.dart';

class MissionsScreen extends ConsumerStatefulWidget {
  const MissionsScreen({super.key});

  @override
  ConsumerState<MissionsScreen> createState() => _MissionsScreenState();
}

class _MissionsScreenState extends ConsumerState<MissionsScreen> {
  /// Las que se están recogiendo, hasta que se ven recogidas.
  final _claiming = <Mission>{};

  Future<void> _claim(Mission mission) async {
    if (!_claiming.add(mission)) return;
    setState(() {});
    var claimed = false;
    String message;
    try {
      claimed = await ref.read(missionsControllerProvider).claim(mission);
      message =
          claimed
              ? '¡Premio recogido: ${mission.rewardText}!'
              : 'No se recogió: ya la recogiste, aún no consta como hecha o '
                  'ya no toca.';
    } catch (_) {
      message = 'No se pudo recoger. Revisa tu conexión.';
    }
    if (!mounted) return;
    if (!claimed) setState(() => _claiming.remove(mission));
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Misiones')),
      body: ref
          .watch(missionsProvider)
          .when(
            loading:
                () => const Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Cargando misiones',
                  ),
                ),
            error:
                (_, __) => Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        const Text(
                          'No se pudieron cargar las misiones. Revisa tu '
                          'conexión.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        ElevatedButton(
                          onPressed: ref.read(missionsControllerProvider).retry,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
                ),
            data: (missions) {
              bool isWeekly(MissionStatus m) =>
                  weeklyMissions.contains(m.mission);
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _header('Hoy', 'Cambian cada día a las 00:00.'),
                  for (final m in missions)
                    if (!isWeekly(m)) _card(m),
                  const SizedBox(height: 16),
                  _header('Esta semana', 'Se reinician el lunes a las 00:00.'),
                  for (final m in missions)
                    if (isWeekly(m)) _card(m),
                  const SizedBox(height: 8),
                  const Text(
                    'Los premios sin recoger se pierden al renovarse.',
                  ),
                ],
              );
            },
          ),
    );
  }

  Widget _header(String title, String subtitle) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        header: true,
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      Text(subtitle),
      const SizedBox(height: 8),
    ],
  );

  Widget _card(MissionStatus status) {
    final mission = status.mission;
    if (status.claimed) _claiming.remove(mission);
    final busy = _claiming.contains(mission);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(mission.text, style: Theme.of(context).textTheme.titleMedium),
            Text('Premio: ${mission.rewardText}'),
            Text(
              mission.total > 1
                  ? '${status.progress} de ${mission.total} ${mission.unit}'
                  : status.isDone || status.claimed
                  ? 'Hecha'
                  : 'Por hacer',
            ),
            const SizedBox(height: 8),
            if (status.claimed)
              const Text(
                'Recogida',
                style: TextStyle(fontWeight: FontWeight.bold),
              )
            else
              ElevatedButton(
                onPressed:
                    status.canClaim && !busy ? () => _claim(mission) : null,
                child: Text(
                  busy ? 'Recogiendo…' : 'Recoger',
                  semanticsLabel:
                      busy ? null : 'Recoger premio: ${mission.text}',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
