import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

/// Affiche les durées d'image relevées par `integration_test/defilement_test.dart`.
Future<void> main() => integrationDriver(
      responseDataCallback: (donnees) async {
        for (final MapEntry(key: mode, value: m) in (donnees ?? {}).entries) {
          if (m is! Map) continue;
          stdout.writeln('$mode : ${[
            for (final cle in const [
              'frame_count',
              'average_frame_build_time_millis',
              '90th_percentile_frame_build_time_millis',
              'average_frame_rasterizer_time_millis',
              '90th_percentile_frame_rasterizer_time_millis',
              '99th_percentile_frame_rasterizer_time_millis',
              'missed_frame_build_budget_count',
              'missed_frame_rasterizer_budget_count',
            ])
              '$cle=${m[cle]}',
          ].join(', ')}');
        }
      },
    );
