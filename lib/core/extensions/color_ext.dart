import 'package:flutter/material.dart';

extension ColorExt on Color {
  int toArgb32() => toARGB32();

  static Color fromArgb32(int value) => Color(value);
}
