import 'package:meta/meta.dart';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/services/geolocator.dart';
import 'package:huda/core/mixins/safe_emit.dart';

part 'qiblah_state.dart';

class QiblahCubit extends Cubit<QiblahState>
    with SafeEmit<QiblahState> {
  QiblahCubit() : super(QiblahInitial());

  /// Set once Qiblah has shown the system's location prompt.
  static const askedKey = 'qiblah_location_asked';

  /// Checks location and loads the compass. The system prompt shows on the
  /// first visit only; after that, only when the person taps "Allow
  /// location" ([ask]), so opening Qiblah never nags.
  Future<void> loadQiblah({bool ask = false}) async {
    emit(QiblahLoading());

    try {
      // Permission first: the prompt works with location off, so the user
      // isn't sent to Settings before being asked.
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        final prefs = CacheHelper.sharedPreferences;
        if (ask || !(prefs.getBool(askedKey) ?? false)) {
          await prefs.setBool(askedKey, true);
          permission = await Geolocator.requestPermission();
        }
      }
      if (permission == LocationPermission.deniedForever) {
        emit(QiblahPermissionDeniedForever(
            "Location permission permanently denied. Please enable it from app settings."));
        return;
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        emit(QiblahPermissionDenied("Location permission denied"));
        return;
      }

      if (!await Geolocator.isLocationServiceEnabled()) {
        emit(QiblahLocationServiceOff("Location service is disabled"));
        return;
      }

      emit(QiblahReady());
    } catch (e) {
      emit(QiblahError(e.toString()));
    }
  }
}
