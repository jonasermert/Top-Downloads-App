import 'package:flutter/material.dart';
import 'package:top_downloads/src/features/charts/data/chart_cache.dart';

class RankHistory extends StatelessWidget {
  const RankHistory(
      {required this.history,
      required this.id,
      required this.limit,
      super.key});

  final List<ChartHistoryPoint> history;
  final String id;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final visible = history.any((point) => point.ranks[id] != null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Rank history', style: Theme.of(context).textTheme.titleMedium),
        if (!visible)
          const Text('No rank history available for this entry.')
        else ...[
          Text('Local successful fetches · Top $limit · gaps mean unknown'),
          const SizedBox(height: 12),
          Row(children: [
            SizedBox(
                height: 160,
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [Text('1'), Text('$limit')])),
            const SizedBox(width: 8),
            Expanded(
                child: Semantics(
              label: history
                  .map((p) =>
                      '${p.fetchedAt.toLocal()}: ${p.ranks[id] == null ? 'unknown' : 'rank ${p.ranks[id]}'}')
                  .join('; '),
              child: CustomPaint(
                key: const ValueKey('rank-history-graph'),
                size: const Size(double.infinity, 160),
                painter: _HistoryPainter(
                    history, id, limit, Theme.of(context).colorScheme.primary),
              ),
            )),
          ]),
          const SizedBox(height: 4),
          Text(
              '${_date(history.first.fetchedAt)} – ${_date(history.last.fetchedAt)} (local time)'),
        ],
      ],
    );
  }

  String _date(DateTime value) => value.toLocal().toString().substring(0, 16);
}

class _HistoryPainter extends CustomPainter {
  _HistoryPainter(this.history, this.id, this.limit, this.color);
  final List<ChartHistoryPoint> history;
  final String id;
  final int limit;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    Offset? previous;
    for (var i = 0; i < history.length; i++) {
      final rank = history[i].ranks[id];
      if (rank == null || rank < 1 || rank > limit) {
        previous = null;
        continue;
      }
      final x = history.length == 1
          ? size.width / 2
          : 4 + (size.width - 8) * i / (history.length - 1);
      final y =
          4 + (size.height - 8) * (rank - 1) / (limit > 1 ? limit - 1 : 1);
      final point = Offset(x, y);
      if (previous != null) canvas.drawLine(previous, point, paint);
      canvas.drawCircle(point, 4, paint);
      previous = point;
    }
  }

  @override
  bool shouldRepaint(covariant _HistoryPainter oldDelegate) =>
      history != oldDelegate.history ||
      id != oldDelegate.id ||
      limit != oldDelegate.limit ||
      color != oldDelegate.color;
}
