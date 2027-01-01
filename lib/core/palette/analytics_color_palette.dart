/// Weighted album/track color clustering for "Your Colors" (`§10`) in Statistics.
///
/// Extracts and merges dominant + vibrant colors from the top listened albums
/// and tracks in a period (weighted by active listening duration) into 5–8
/// perceptually distinct swatches.
///
/// Ownership: `lib/core/palette/`. Pure Dart; zero Flutter imports.
library;

import 'dart:math' as math;

import 'package:ytmusic_client/core/palette/palette_models.dart';

final class WeightedPaletteSample {
  const WeightedPaletteSample({
    required this.palette,
    required this.sourceLabel,
    required this.weightMs,
  });

  final TrackPalette palette;
  final String sourceLabel;
  final int weightMs;
}

final class ListeningColorSwatch {
  const ListeningColorSwatch({
    required this.argb,
    required this.weightRatio,
    required this.sourceAlbums,
  });

  final int argb;
  final double weightRatio;
  final List<String> sourceAlbums;

  String get hex {
    final rgb = argb & 0x00FFFFFF;
    return '#${rgb.toRadixString(16).toUpperCase().padLeft(6, '0')}';
  }

  @override
  bool operator ==(Object other) =>
      other is ListeningColorSwatch &&
      other.argb == argb &&
      other.weightRatio == weightRatio &&
      other.sourceAlbums.length == sourceAlbums.length;

  @override
  int get hashCode => Object.hash(argb, weightRatio, sourceAlbums.length);
}

final class MonthlyColorPalette {
  const MonthlyColorPalette({
    required this.year,
    required this.month,
    required this.swatches,
  });

  final int year;
  final int month;
  final List<ListeningColorSwatch> swatches;

  String get key => '$year-${month.toString().padLeft(2, '0')}';
}

final class _ColorCluster {
  _ColorCluster({
    required this.rWeighted,
    required this.gWeighted,
    required this.bWeighted,
    required this.totalWeight,
    required this.sources,
  });

  double rWeighted;
  double gWeighted;
  double bWeighted;
  double totalWeight;
  final Map<String, double> sources;

  int get argb {
    if (totalWeight <= 0) return 0xFF6366F1;
    final r = (rWeighted / totalWeight).round().clamp(0, 255);
    final g = (gWeighted / totalWeight).round().clamp(0, 255);
    final b = (bWeighted / totalWeight).round().clamp(0, 255);
    return 0xFF000000 | (r << 16) | (g << 8) | b;
  }
}

/// Clusters [samples] into between [minSwatches] and [maxSwatches] distinct,
/// perceptually separated swatches weighted by listening duration.
List<ListeningColorSwatch> clusterListeningColors(
  List<WeightedPaletteSample> samples, {
  int minSwatches = 5,
  int maxSwatches = 8,
  double mergeDistanceThreshold = 46.0,
}) {
  if (samples.isEmpty) return const [];

  final candidates = <({int argb, double weight, String source})>[];
  for (final sample in samples) {
    if (sample.weightMs <= 0 || sample.palette.isFallback) continue;
    final w = sample.weightMs.toDouble();
    final label = sample.sourceLabel.trim();
    // Include vibrant (higher visual character) and dominant (overall mood).
    candidates.add((
      argb: sample.palette.vibrantArgb,
      weight: w * 0.65,
      source: label,
    ));
    if (_colorDistance(
          sample.palette.dominantArgb,
          sample.palette.vibrantArgb,
        ) >
        24.0) {
      candidates.add((
        argb: sample.palette.dominantArgb,
        weight: w * 0.35,
        source: label,
      ));
    }
    if (_colorDistance(
              sample.palette.lightAccentArgb,
              sample.palette.vibrantArgb,
            ) >
            30.0 &&
        _colorDistance(
              sample.palette.lightAccentArgb,
              sample.palette.dominantArgb,
            ) >
            30.0) {
      candidates.add((
        argb: sample.palette.lightAccentArgb,
        weight: w * 0.22,
        source: label,
      ));
    }
  }

  if (candidates.isEmpty) return const [];

  // Sort heaviest candidates first for deterministic seed clustering.
  candidates.sort((a, b) {
    final cmp = b.weight.compareTo(a.weight);
    return cmp != 0 ? cmp : a.argb.compareTo(b.argb);
  });

  final clusters = <_ColorCluster>[];
  for (final c in candidates) {
    final r = ((c.argb >> 16) & 0xFF).toDouble();
    final g = ((c.argb >> 8) & 0xFF).toDouble();
    final b = (c.argb & 0xFF).toDouble();

    _ColorCluster? bestMatch;
    var bestDist = double.infinity;
    for (final cluster in clusters) {
      final d = _colorDistance(c.argb, cluster.argb);
      if (d < mergeDistanceThreshold && d < bestDist) {
        bestDist = d;
        bestMatch = cluster;
      }
    }

    if (bestMatch != null) {
      bestMatch.rWeighted += r * c.weight;
      bestMatch.gWeighted += g * c.weight;
      bestMatch.bWeighted += b * c.weight;
      bestMatch.totalWeight += c.weight;
      if (c.source.isNotEmpty) {
        bestMatch.sources[c.source] =
            (bestMatch.sources[c.source] ?? 0) + c.weight;
      }
    } else {
      clusters.add(
        _ColorCluster(
          rWeighted: r * c.weight,
          gWeighted: g * c.weight,
          bWeighted: b * c.weight,
          totalWeight: c.weight,
          sources: c.source.isNotEmpty ? {c.source: c.weight} : {},
        ),
      );
    }
  }

  // Filter extreme near-black / near-white mud unless we would drop below min.
  final vibrantClusters = clusters.where((c) {
    final (s, l) = _satLight(c.argb);
    return l >= 0.10 &&
        l <= 0.92 &&
        (s >= 0.08 || clusters.length <= minSwatches);
  }).toList();
  final active =
      vibrantClusters.length >= math.min(minSwatches, clusters.length)
      ? vibrantClusters
      : clusters;

  active.sort((a, b) => b.totalWeight.compareTo(a.totalWeight));
  final trimmed = active.take(maxSwatches).toList(growable: false);
  final sumWeight = trimmed.fold<double>(0, (acc, c) => acc + c.totalWeight);
  if (sumWeight <= 0) return const [];

  return trimmed
      .map((c) {
        final topSources = c.sources.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        return ListeningColorSwatch(
          argb: c.argb,
          weightRatio: (c.totalWeight / sumWeight).clamp(0.0, 1.0),
          sourceAlbums: List<String>.unmodifiable(
            topSources.take(4).map((e) => e.key),
          ),
        );
      })
      .toList(growable: false);
}

/// Redmean perceptual RGB color distance (`0 .. ~765`), fast & accurate enough
/// for palette deduplication without extra dependencies.
double _colorDistance(int a, int b) {
  final r1 = (a >> 16) & 0xFF;
  final g1 = (a >> 8) & 0xFF;
  final b1 = a & 0xFF;
  final r2 = (b >> 16) & 0xFF;
  final g2 = (b >> 8) & 0xFF;
  final b2 = b & 0xFF;
  final rMean = (r1 + r2) * 0.5;
  final dr = r1 - r2;
  final dg = g1 - g2;
  final db = b1 - b2;
  return math.sqrt(
    ((2.0 + rMean / 256.0) * dr * dr) +
        (4.0 * dg * dg) +
        ((2.0 + (255.0 - rMean) / 256.0) * db * db),
  );
}

(double sat, double light) _satLight(int argb) {
  final r = ((argb >> 16) & 0xFF) / 255.0;
  final g = ((argb >> 8) & 0xFF) / 255.0;
  final b = (argb & 0xFF) / 255.0;
  final maxC = math.max(r, math.max(g, b));
  final minC = math.min(r, math.min(g, b));
  final l = (maxC + minC) * 0.5;
  final d = maxC - minC;
  if (d == 0) return (0.0, l);
  final s = l > 0.5 ? d / (2.0 - maxC - minC) : d / (maxC + minC);
  return (s, l);
}
