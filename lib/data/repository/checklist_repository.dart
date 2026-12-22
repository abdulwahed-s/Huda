import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:huda/l10n/app_localizations.dart';
import '../models/checklist_item.dart';

/// Whether [date]'s checks can still change: today, or yesterday until
/// today ends, for a check forgotten the day before.
bool checklistDayIsEditable(DateTime date, [DateTime? now]) {
  now ??= DateTime.now();
  final day = DateTime(date.year, date.month, date.day);
  final today = DateTime(now.year, now.month, now.day);
  return day == today ||
      day == DateTime(today.year, today.month, today.day - 1);
}

class ChecklistRepository {
  static const String _checklistItemsKey = 'checklist_items';
  static const String _dailyChecklistsKey = 'daily_checklists';

  static final Map<String, DailyChecklist> _dailyChecklistCache = {};

  void _clearCache() {
    _dailyChecklistCache.clear();
  }

  @visibleForTesting
  static void resetCache() => _dailyChecklistCache.clear();

  static List<ChecklistItem> getLocalizedDefaultItems(
          AppLocalizations localizations) =>
      [
        ChecklistItem(
          id: 'fajr',
          title: localizations.fajrPrayer,
          type: ChecklistItemType.prayer,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ),
        ChecklistItem(
          id: 'dhuhr',
          title: localizations.dhuhrPrayer,
          type: ChecklistItemType.prayer,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ),
        ChecklistItem(
          id: 'asr',
          title: localizations.asrPrayer,
          type: ChecklistItemType.prayer,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ),
        ChecklistItem(
          id: 'maghrib',
          title: localizations.maghribPrayer,
          type: ChecklistItemType.prayer,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ),
        ChecklistItem(
          id: 'isha',
          title: localizations.ishaPrayer,
          type: ChecklistItemType.prayer,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ),
        ChecklistItem(
          id: 'quran',
          title: localizations.readingQuran,
          type: ChecklistItemType.quran,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ),
        ChecklistItem(
          id: 'athkar_sabah',
          title: localizations.athkarSabah,
          type: ChecklistItemType.athkar,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ),
        ChecklistItem(
          id: 'athkar_masaa',
          title: localizations.athkarMasaa,
          type: ChecklistItemType.athkar,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ),
      ];

  static List<ChecklistItem> get defaultItems => [
        ChecklistItem(
          id: 'fajr',
          title: 'Fajr Prayer',
          type: ChecklistItemType.prayer,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ),
        ChecklistItem(
          id: 'dhuhr',
          title: 'Dhuhr Prayer',
          type: ChecklistItemType.prayer,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ),
        ChecklistItem(
          id: 'asr',
          title: 'Asr Prayer',
          type: ChecklistItemType.prayer,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ),
        ChecklistItem(
          id: 'maghrib',
          title: 'Maghrib Prayer',
          type: ChecklistItemType.prayer,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ),
        ChecklistItem(
          id: 'isha',
          title: 'Isha Prayer',
          type: ChecklistItemType.prayer,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ),
        ChecklistItem(
          id: 'quran',
          title: 'Reading Quran',
          type: ChecklistItemType.quran,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ),
        ChecklistItem(
          id: 'athkar_sabah',
          title: 'Athkar Sabah',
          type: ChecklistItemType.athkar,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ),
        ChecklistItem(
          id: 'athkar_masaa',
          title: 'Athkar Masaa',
          type: ChecklistItemType.athkar,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ),
      ];

  Future<List<ChecklistItem>> getAllChecklistItems() async {
    final prefs = await SharedPreferences.getInstance();
    final itemsJson = prefs.getString(_checklistItemsKey);

    if (itemsJson == null) {
      await saveChecklistItems(defaultItems);
      return defaultItems;
    }

    final itemsList = jsonDecode(itemsJson) as List;
    final items =
        itemsList.map((item) => ChecklistItem.fromJson(item)).toList();

    final migratedItems = await _migrateAthkarItems(items);

    return migratedItems;
  }

  Future<void> updateDefaultItemTitles(AppLocalizations localizations) async {
    final items = await getAllChecklistItems();
    bool hasChanges = false;

    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      if (item.isDefault) {
        String? newTitle;

        switch (item.id) {
          case 'fajr':
            newTitle = localizations.fajrPrayer;
            break;
          case 'dhuhr':
            newTitle = localizations.dhuhrPrayer;
            break;
          case 'asr':
            newTitle = localizations.asrPrayer;
            break;
          case 'maghrib':
            newTitle = localizations.maghribPrayer;
            break;
          case 'isha':
            newTitle = localizations.ishaPrayer;
            break;
          case 'quran':
            newTitle = localizations.readingQuran;
            break;
          case 'athkar_sabah':
            newTitle = localizations.athkarSabah;
            break;
          case 'athkar_masaa':
            newTitle = localizations.athkarMasaa;
            break;
        }

        if (newTitle != null && newTitle != item.title) {
          items[i] = item.copyWith(title: newTitle);
          hasChanges = true;
        }
      }
    }

    if (hasChanges) {
      await saveChecklistItems(items);
      _clearCache();
    }
  }

  Future<List<ChecklistItem>> _migrateAthkarItems(
      List<ChecklistItem> items) async {
    final oldAthkarIndex = items.indexWhere((item) => item.id == 'athkar');

    if (oldAthkarIndex != -1) {
      final updatedItems = List<ChecklistItem>.from(items);
      updatedItems.removeAt(oldAthkarIndex);

      final hasAthkarSabah =
          updatedItems.any((item) => item.id == 'athkar_sabah');
      final hasAthkarMasaa =
          updatedItems.any((item) => item.id == 'athkar_masaa');

      if (!hasAthkarSabah) {
        updatedItems.add(ChecklistItem(
          id: 'athkar_sabah',
          title: 'Morning Athkar',
          type: ChecklistItemType.athkar,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ));
      }

      if (!hasAthkarMasaa) {
        updatedItems.add(ChecklistItem(
          id: 'athkar_masaa',
          title: 'Evening Athkar',
          type: ChecklistItemType.athkar,
          frequency: RepetitionFrequency.daily,
          createdAt: DateTime.now(),
          isDefault: true,
        ));
      }

      await saveChecklistItems(updatedItems);
      return updatedItems;
    }

    return items;
  }

  Future<void> saveChecklistItems(List<ChecklistItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final itemsJson = jsonEncode(items.map((item) => item.toJson()).toList());
    await prefs.setString(_checklistItemsKey, itemsJson);
  }

  Future<void> addChecklistItem(ChecklistItem item) async {
    final items = await getAllChecklistItems();

    final today = DateTime.now();
    final creationDate = item.createdAt.isAfter(today) ? today : item.createdAt;

    final adjustedItem = item.copyWith(
      createdAt: creationDate,
    );

    items.add(adjustedItem);
    await saveChecklistItems(items);

    _clearCache();
  }

  Future<void> removeChecklistItem(String itemId) async {
    final items = await getAllChecklistItems();

    items.removeWhere((item) => item.id == itemId);
    await saveChecklistItems(items);

    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now();
    await prefs.setString('removed_item_${itemId}_date', _formatDateKey(today));

    _clearCache();
  }

  Future<DailyChecklist> getDailyChecklist(DateTime date) async {
    final dateKey = _formatDateKey(date);

    if (_dailyChecklistCache.containsKey(dateKey)) {
      return _dailyChecklistCache[dateKey]!;
    }

    final prefs = await SharedPreferences.getInstance();
    final checklistJson = prefs.getString('${_dailyChecklistsKey}_$dateKey');

    if (checklistJson == null) {
      final allItems = await getAllChecklistItems();
      final applicableItems =
          await _getApplicableItemsForDateAsync(allItems, date);

      final dailyChecklist = DailyChecklist(
        date: date,
        items: applicableItems,
        completedItems: {},
      );

      await saveDailyChecklist(dailyChecklist);

      _dailyChecklistCache[dateKey] = dailyChecklist;
      return dailyChecklist;
    }

    final existingChecklist =
        DailyChecklist.fromJson(jsonDecode(checklistJson));

    final migratedChecklist = _migrateAthkarCompletions(existingChecklist);

    final today = DateTime.now();
    final dateOnly = DateTime(date.year, date.month, date.day);
    final todayOnly = DateTime(today.year, today.month, today.day);

    if (dateOnly.isBefore(todayOnly)) {
      final allItems = await getAllChecklistItems();
      final shouldHaveItems =
          await _getApplicableItemsForDateAsync(allItems, date);

      final newItems = shouldHaveItems
          .where((item) => !migratedChecklist.items
              .any((existing) => existing.id == item.id))
          .toList();

      if (newItems.isNotEmpty) {
        final updatedItems = [...migratedChecklist.items, ...newItems];
        final updatedChecklist =
            existingChecklist.copyWith(items: updatedItems);
        await saveDailyChecklist(updatedChecklist);

        _dailyChecklistCache[dateKey] = updatedChecklist;
        return updatedChecklist;
      }

      _dailyChecklistCache[dateKey] = migratedChecklist;
      return migratedChecklist;
    }

    final allItems = await getAllChecklistItems();
    final currentApplicableItems =
        await _getApplicableItemsForDateAsync(allItems, date);

    final preservedCompletions = <String, bool>{};
    for (final item in currentApplicableItems) {
      if (migratedChecklist.completedItems.containsKey(item.id)) {
        preservedCompletions[item.id] =
            migratedChecklist.completedItems[item.id]!;
      }
    }

    final updatedChecklist = migratedChecklist.copyWith(
      items: currentApplicableItems,
      completedItems: preservedCompletions,
    );

    await saveDailyChecklist(updatedChecklist);

    _dailyChecklistCache[dateKey] = updatedChecklist;
    return updatedChecklist;
  }

  Future<List<ChecklistItem>> _getApplicableItemsForDateAsync(
      List<ChecklistItem> allItems, DateTime date) async {
    final prefs = await SharedPreferences.getInstance();
    final dateOnly = DateTime(date.year, date.month, date.day);

    final applicableItems = <ChecklistItem>[];

    for (final item in allItems) {
      if (!item.isDefault) {
        final removalDateStr = prefs.getString('removed_item_${item.id}_date');
        if (removalDateStr != null) {
          final removalDate = DateTime.parse(removalDateStr);
          final removalDateOnly =
              DateTime(removalDate.year, removalDate.month, removalDate.day);

          if (dateOnly.isAtSameMomentAs(removalDateOnly) ||
              dateOnly.isAfter(removalDateOnly)) {
            continue;
          }
        }
      }

      if (item.frequency == RepetitionFrequency.daily) {
        final itemCreationDate = DateTime(
            item.createdAt.year, item.createdAt.month, item.createdAt.day);

        if (!item.isDefault && dateOnly.isBefore(itemCreationDate)) {
          continue;
        }

        applicableItems.add(item);
        continue;
      }

      final itemCreationDate = DateTime(
          item.createdAt.year, item.createdAt.month, item.createdAt.day);

      if (!item.isDefault && dateOnly.isBefore(itemCreationDate)) {
        continue;
      }

      final daysSinceCreation = dateOnly.difference(itemCreationDate).inDays;

      if (daysSinceCreation >= 0 &&
          daysSinceCreation % item.frequency.days == 0) {
        applicableItems.add(item);
      }
    }

    return applicableItems;
  }

  Future<void> saveDailyChecklist(DailyChecklist checklist) async {
    final prefs = await SharedPreferences.getInstance();
    final dateKey = _formatDateKey(checklist.date);
    final checklistJson = jsonEncode(checklist.toJson());
    await prefs.setString('${_dailyChecklistsKey}_$dateKey', checklistJson);

    _dailyChecklistCache[dateKey] = checklist;
  }

  Future<void> updateItemCompletion(
      DateTime date, String itemId, bool completed) async {
    final checklist = await getDailyChecklist(date);
    final updatedCompletedItems =
        Map<String, bool>.from(checklist.completedItems);
    updatedCompletedItems[itemId] = completed;

    final updatedChecklist =
        checklist.copyWith(completedItems: updatedCompletedItems);
    await saveDailyChecklist(updatedChecklist);
  }

  /// Consecutive complete days, ending today once today is complete and
  /// otherwise yesterday. Yesterday stays editable until today ends, so a
  /// check forgotten there can still restore the streak.
  Future<int> getStreakCount() async {
    final now = DateTime.now();
    var day = DateTime(now.year, now.month, now.day);
    if (!(await getDailyChecklist(day)).isCompleted) {
      day = DateTime(day.year, day.month, day.day - 1);
    }
    var streak = 0;
    while ((await getDailyChecklist(day)).isCompleted) {
      streak++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return streak;
  }

  DailyChecklist _migrateAthkarCompletions(DailyChecklist checklist) {
    final hasOldAthkar = checklist.completedItems.containsKey('athkar');

    if (hasOldAthkar) {
      final oldAthkarCompleted = checklist.completedItems['athkar'] ?? false;
      final updatedCompletions =
          Map<String, bool>.from(checklist.completedItems);

      updatedCompletions.remove('athkar');

      if (oldAthkarCompleted) {
        updatedCompletions['athkar_sabah'] = true;
        updatedCompletions['athkar_masaa'] = true;
      }

      return checklist.copyWith(completedItems: updatedCompletions);
    }

    return checklist;
  }

  String _formatDateKey(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}
