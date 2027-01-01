import 'package:flutter/foundation.dart';

/// What the films carry that others made, for the app's licences page.
Stream<LicenseEntry> videoCredits() async* {
  yield const LicenseEntryWithLineBreaks(
    ['Word times of the recitations'],
    '''
assets/json/card_recitations.json, made from:

quran-align. Copyright (c) 2016 Collin Fair.
https://github.com/cpfair/quran-align

QuranLab, Qur'an Recitation Audio: word timing. QuranLab, 2026.
https://huggingface.co/datasets/quranlab/quran-audio

Both are licensed under the Creative Commons Attribution 4.0 International License (CC BY 4.0) and come without any warranty.
https://creativecommons.org/licenses/by/4.0/

Changes: only the ayat of Huda's cards, checked against each recording, corrected where needed, and written in another form.''',
  );
  yield const LicenseEntryWithLineBreaks(
    ['Nature sounds'],
    '''
Parts of recordings that their makers gave to the public domain (CC0 1.0), joined and made into short loops.
https://creativecommons.org/publicdomain/zero/1.0/

assets/audio/nature_*.mp3, from:

"Calm Sea" by HarryPeeks, https://freesound.org/s/243665/
"bubble lapping wave on concrete pier" by bruno.auzet, https://freesound.org/s/838025/
"Blackbird singing in garden with rustling trees in background" by Cinetony, https://freesound.org/s/565058/
"wind in the trees" by deleted_user_229898, https://freesound.org/s/150174/
"Gentle Stream Natural Stream Sound" by BurghRecords, https://freesound.org/s/446019/
"Morning Birds in a Quiet Urban Garden" by WhisperingEarth, https://freesound.org/s/798842/
"Crickets At Night - Raw sound" by Defelozedd94, https://freesound.org/s/522299/
"WATER_INTO_GLASS_CLOSE_01.wav" by justingregoire, https://freesound.org/s/205589/
"Small waterfall, creek running over rocks - Waiheke Island, Aotearoa / New Zealand" by brentsimpson, https://freesound.org/s/727804/
"Rain sound effect - Gentle rain on window" by Legnalegna55, https://freesound.org/s/553390/
"Looping Gentle Wind Ambience on an Open Desert Plain.wav" by dhallcomposer, https://freesound.org/s/697217/
"Calm ocean waves" by SamsterBirdies, https://freesound.org/s/578524/
"Rain on leaves.m4a" by Damascus8, https://freesound.org/s/671244/
"raindrops falling on leaves.mp3" by J_Bond, https://freesound.org/s/201811/
"Forest, close up of trees rustling in the wind.wav" by Anya_Media, https://freesound.org/s/523389/
"Page Turn (2)" by OwlStorm, https://freesound.org/s/151221/''',
  );
}
