import 'package:material_ui/material_ui.dart';

DropdownButtonBuilder closedMenu<T>(
  List<DropdownMenuItem<T>> items,
  T? value,
) =>
    (_) => [
      for (final item in items)
        item.value == value ? item : const SizedBox.shrink(),
    ];
