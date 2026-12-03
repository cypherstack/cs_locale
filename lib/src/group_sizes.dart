import 'package:flutter/foundation.dart';

/// The sizes of the groups of digits a grouping separator divides, nearest
/// the decimal separator first: `[3]` for 1,234,567, and `[3, 2]` for the
/// Indian 12,34,567. The last size repeats, except a last 0, which puts all
/// the digits left over in one group: `[3, 0]` writes 1234,567. Empty where
/// numbers are written ungrouped.
///
/// They are read as a list is: by index, in a loop, with `length` and
/// `isEmpty`. Unlike two lists, two of these are equal when their sizes
/// are. Each read of the settings brings new ones, so that is what lets
/// them be compared, also where a record or another class holds them.
@immutable
final class GroupSizes extends Iterable<int> {
  /// [sizes] must not change afterwards. The settings read from a system
  /// have them in their shortest form: nothing after a 0, and no last size
  /// that repeats the one before it.
  const GroupSizes(List<int> sizes) : _sizes = sizes;

  final List<int> _sizes;

  /// The size of the group at [index], 0 being the one nearest the decimal
  /// separator.
  int operator [](int index) => _sizes[index];

  @override
  int get length => _sizes.length;

  @override
  Iterator<int> get iterator => _sizes.iterator;

  @override
  bool operator ==(Object other) =>
      other is GroupSizes && listEquals(other._sizes, _sizes);

  @override
  int get hashCode => Object.hashAll(_sizes);

  /// These sizes as the JSON list callers received before `GroupSizes` was
  /// introduced.
  List<int> toJson() => List.unmodifiable(_sizes);

  @override
  String toString() => '$_sizes';
}
