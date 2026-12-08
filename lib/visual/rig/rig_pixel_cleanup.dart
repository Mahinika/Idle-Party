import 'dart:typed_data';

/// One baked pose read back as RGBA, ready for [RigPixelCleanup.clean].
class RigCleanupJob {
  const RigCleanupJob(this.bytes, this.size);

  /// `size * size * 4` RGBA bytes. [RigPixelCleanup.clean] edits them in place.
  final Uint8List bytes;
  final int size;
}

/// Pixel cleanup for a baked rig pose: fill one-pixel cracks, then drop
/// small loose specks a rotation leaves behind.
///
/// Pure and top-level safe, so it runs on a background isolate via
/// `compute`. No per-pixel allocation: neighbor lists use a fixed scratch
/// buffer and the flood fill uses one preallocated queue.
abstract final class RigPixelCleanup {
  /// Cleans [job] in place. Returns the cleaned bytes, or null when nothing
  /// changed (the caller keeps the original image).
  static Uint8List? clean(RigCleanupJob job) {
    final bytes = job.bytes;
    final closed = closeCracks(bytes, job.size);
    final killed = dropSlivers(bytes, job.size);
    if (!closed && !killed) return null;
    return bytes;
  }

  /// Fills a one-pixel crack a rotation leaves inside the plate.
  ///
  /// A clear pixel is filled only when three neighbors on the cross are
  /// already solid, so the gap between an arm and the chest stays open.
  /// The fill color is the middle solid neighbor by `r + g + b`, ties kept
  /// in left, right, up, down order (a stable sort, as before).
  static bool closeCracks(Uint8List bytes, int size) {
    var changed = false;
    final prior = Uint8List(bytes.length);
    final cols = Int32List(4);
    final lumas = Int32List(4);
    final row = size * 4;
    for (var pass = 0; pass < 2; pass++) {
      prior.setAll(0, bytes);
      var step = false;
      for (var y = 1; y < size - 1; y++) {
        for (var x = 1; x < size - 1; x++) {
          final index = (y * size + x) * 4;
          if (prior[index + 3] > 40) continue;
          var n = 0;
          // Same order as the old list literal: left, right, up, down.
          for (var k = 0; k < 4; k++) {
            final next = switch (k) {
              0 => index - 4,
              1 => index + 4,
              2 => index - row,
              _ => index + row,
            };
            if (prior[next + 3] <= 40) continue;
            // Stable insertion by luma (matches List.sort on <= 32 items).
            final luma = prior[next] + prior[next + 1] + prior[next + 2];
            var j = n;
            while (j > 0 && lumas[j - 1] > luma) {
              cols[j] = cols[j - 1];
              lumas[j] = lumas[j - 1];
              j--;
            }
            cols[j] = next;
            lumas[j] = luma;
            n++;
          }
          if (n < 3) continue;
          final pick = cols[n ~/ 2];
          bytes[index] = prior[pick];
          bytes[index + 1] = prior[pick + 1];
          bytes[index + 2] = prior[pick + 2];
          bytes[index + 3] = 255;
          step = true;
        }
      }
      if (!step) break;
      changed = true;
    }
    return changed;
  }

  /// Clears connected specks a rotation leaves behind: a 4-connected solid
  /// island whose short side spans at most 4 pixels and that has fewer than
  /// 40 cells. The plate itself is never this small. Returns true when any
  /// pixel was cleared.
  static bool dropSlivers(Uint8List bytes, int size) {
    final count = size * size;
    final on = Uint8List(count);
    for (var i = 0; i < count; i++) {
      if (bytes[i * 4 + 3] > 40) on[i] = 1;
    }
    // 0 = not yet visited. Visited solid pixels are marked once.
    final seen = Uint8List(count);
    final queue = Int32List(count);
    var tail = 0;
    var killed = false;
    for (var i = 0; i < count; i++) {
      if (on[i] == 0 || seen[i] != 0) continue;
      final start = tail;
      queue[tail++] = i;
      seen[i] = 1;
      var cursor = start;
      var minX = size;
      var maxX = 0;
      var minY = size;
      var maxY = 0;
      while (cursor < tail) {
        final here = queue[cursor++];
        final x = here % size;
        final y = here ~/ size;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
        if (x > 0) {
          final next = here - 1;
          if (on[next] != 0 && seen[next] == 0) {
            seen[next] = 1;
            queue[tail++] = next;
          }
        }
        if (x < size - 1) {
          final next = here + 1;
          if (on[next] != 0 && seen[next] == 0) {
            seen[next] = 1;
            queue[tail++] = next;
          }
        }
        if (y > 0) {
          final next = here - size;
          if (on[next] != 0 && seen[next] == 0) {
            seen[next] = 1;
            queue[tail++] = next;
          }
        }
        if (y < size - 1) {
          final next = here + size;
          if (on[next] != 0 && seen[next] == 0) {
            seen[next] = 1;
            queue[tail++] = next;
          }
        }
      }
      final cells = tail - start;
      final spanX = maxX - minX;
      final spanY = maxY - minY;
      final span = spanX < spanY ? spanX : spanY;
      if (span <= 4 && cells < 40) {
        for (var c = start; c < tail; c++) {
          bytes[queue[c] * 4 + 3] = 0;
        }
        killed = true;
      }
    }
    return killed;
  }
}

/// Top-level entry for `compute`.
Uint8List? cleanRigPixels(RigCleanupJob job) => RigPixelCleanup.clean(job);
