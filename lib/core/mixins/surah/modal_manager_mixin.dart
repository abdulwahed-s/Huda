import 'package:material_ui/material_ui.dart';

mixin ModalManagerMixin<T extends StatefulWidget> on State<T> {
  StateSetter? modalStateSetter;
  BuildContext? _modalStateContext;
  bool isBottomSheetOpen = false;

  void bindModalState(BuildContext modalContext, StateSetter setter) {
    _modalStateContext = modalContext;
    modalStateSetter = setter;
  }

  void safeModalSetState() {
    final setter = modalStateSetter;
    if (!mounted || !isBottomSheetOpen || setter == null) return;
    if (_modalStateContext?.mounted != true) return;
    setter(() {});
  }

  void skipToPreviousAyah(int currentIndex) {
    if (currentIndex > 0) {
      stopAudioIfPlaying();

      modalStateSetter = null;
      isBottomSheetOpen = false;
      Navigator.pop(context);

      resetAudioState();

      Future.delayed(const Duration(milliseconds: 100), () {
        onAyahTap(currentIndex - 1);
      });
    }
  }

  void skipToNextAyah(int currentIndex, int totalAyahs) {
    if (currentIndex + 1 < totalAyahs) {
      stopAudioIfPlaying();

      modalStateSetter = null;
      isBottomSheetOpen = false;
      Navigator.pop(context);

      resetAudioState();

      Future.delayed(const Duration(milliseconds: 100), () {
        onAyahTap(currentIndex + 1);
      });
    }
  }

  void onBottomSheetClosed() {
    modalStateSetter = null;
    _modalStateContext = null;
    isBottomSheetOpen = false;
  }

  @override
  void dispose() {
    onBottomSheetClosed();
    super.dispose();
  }

  void onAyahTap(int index);
  void stopAudioIfPlaying();
  void resetAudioState();
}
