// Extracted from cards-texts.md and the bundled Uthmani text.
import 'card_wording.dart';

const cardWordings = <CardWording>[
  CardWording(
    id: "01",
    arabic:
        "إِنَّ مِنْ أَفْضَلِ أَيَّامِكُمْ يَوْمَ الْجُمُعَةِ، فَأَكْثِرُوا عَلَيَّ مِنَ الصَّلَاةِ فِيهِ، فَإِنَّ صَلَاتَكُمْ مَعْرُوضَةٌ عَلَيَّ",
    sourceLineAr: "رواه أبو داود ١٥٣١",
    sourceLineEn: "Abu Dawud 1531",
    kind: WordingKind.hadith,
    grading: "Sahih (al-Albani); sahih li-ghayrihi (Arna'ut)",
    meanings: {
      "en": CardMeaning(
        "Among the most excellent of your days is Friday; so invoke many blessings on me on that day, for your blessing will be submitted to me.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "তোমাদের দিনগুলোর মধ্যে সর্বোত্তম দিনগুলোর একটি হলো জুমুআর দিন। সুতরাং এ দিনে তোমরা আমার উপর বেশি বেশি দরূদ পাঠ করো, কেননা তোমাদের দরূদ আমার কাছে পেশ করা হয়।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Zu den besten eurer Tage gehört der Freitag. So sprecht an ihm viel Segensgebet über mich, denn euer Segensgebet wird mir vorgelegt.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Entre los mejores de vuestros días está el viernes; así que pedid mucho por mí (la oración de bendiciones) en él, pues vuestras bendiciones me son presentadas.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Parmi les meilleurs de vos jours, il y a le vendredi : multipliez donc en ce jour les prières sur moi, car vos prières me sont présentées.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Antara hari kamu yang paling utama ialah hari Jumaat, maka perbanyakkanlah selawat ke atasku padanya, kerana selawat kamu dipersembahkan kepadaku.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Поистине, к лучшим из ваших дней относится пятница, так призывайте же на меня побольше благословений в этот день, ибо ваши благословения представляются мне.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Günlerinizin en faziletlilerinden biri cuma günüdür. O gün bana çokça salavat getirin; çünkü salavatınız bana arz olunur.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "تمہارے دنوں میں سب سے افضل دنوں میں سے جمعہ کا دن ہے، لہٰذا اس دن مجھ پر کثرت سے درود بھیجا کرو، کیونکہ تمہارا درود مجھ پر پیش کیا جاتا ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "02",
    arabic:
        "مَنْ قَرَأَ سُورَةَ الْكَهْفِ فِي يَوْمِ الْجُمُعَةِ، أَضَاءَ لَهُ مِنَ النُّورِ مَا بَيْنَ الْجُمُعَتَيْنِ",
    sourceLineAr: "رواه الحاكم والبيهقي، وصححه الألباني",
    sourceLineEn: "al-Hakim and al-Bayhaqi; graded sahih by al-Albani",
    kind: WordingKind.hadith,
    grading: "Sahih (al-Albani, Sahih al-Jami' 6470); hasan (others)",
    meanings: {
      "en": CardMeaning(
        "Whoever recites Surat al-Kahf on Friday, a light will shine for him between the two Fridays.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "যে ব্যক্তি জুমুআর দিন সূরা কাহফ পাঠ করবে, তার জন্য দুই জুমুআর মধ্যবর্তী সময় নূর (আলো) দ্বারা আলোকিত করা হবে।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Wer am Freitag die Sura al-Kahf rezitiert, dem leuchtet ein Licht zwischen den beiden Freitagen.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Quien recite la sura Al-Kahf el viernes, tendrá una luz que brillará para él entre los dos viernes.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Celui qui récite la sourate Al-Kahf le vendredi, une lumière brillera pour lui entre les deux vendredis.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Sesiapa yang membaca surah al-Kahfi pada hari Jumaat, akan bersinar baginya cahaya di antara dua Jumaat.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Тому, кто прочитает суру «аль-Кахф» в пятницу, будет светить свет от одной пятницы до другой.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Kim cuma günü Kehf sûresini okursa, iki cuma arası onun için nur ile aydınlanır.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "جس نے جمعہ کے دن سورۂ کہف پڑھی، اس کے لیے دونوں جمعوں کے درمیان نور روشن کر دیا جاتا ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "03",
    arabic:
        "فِيهِ سَاعَةٌ لَا يُوَافِقُهَا عَبْدٌ مُسْلِمٌ وَهُوَ قَائِمٌ يُصَلِّي، يَسْأَلُ اللَّهَ تَعَالَى شَيْئًا، إِلَّا أَعْطَاهُ إِيَّاهُ",
    sourceLineAr: "متفق عليه",
    sourceLineEn: "al-Bukhari and Muslim",
    kind: WordingKind.hadith,
    grading: "Sahih (agreed upon)",
    meanings: {
      "bn": CardMeaning(
        "জুমার দিনে এমন একটি সময় আছে, যখন কোনো মুসলিম সালাতরত অবস্থায় আল্লাহর কাছে কিছু চাইলে আল্লাহ অবশ্যই তাকে তা দান করেন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Am Freitag gibt es eine Stunde, in der Allah einem Muslim, der gerade betet und Ihn um etwas bittet, seine Bitte gewiss erfüllt.",
        Review.draft,
      ),
      "es": CardMeaning(
        "El viernes hay una hora en la que, si un musulmán está rezando y pide algo a Al-lah, Él se lo concede sin falta.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Le vendredi, il est une heure où, si un musulman en prière demande quelque chose à Allah, Il le lui accorde assurément.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Pada hari Jumaat ada suatu waktu yang jika seorang Muslim sedang solat lalu memohon sesuatu kepada Allah pada waktu itu, pasti Allah mengabulkan permohonannya.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "В пятницу есть такой час, когда, если мусульманин во время молитвы попросит Аллаха о чём-либо, Аллах непременно дарует ему это.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Cuma günü öyle bir saat vardır ki bir Müslüman namaz kılarken o saate denk gelir de Allah’tan bir şey isterse Allah ona istediğini mutlaka verir.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "جمعے کے دن ایک ایسی گھڑی ہے کہ اگر کوئی مسلمان اس گھڑی میں نماز پڑھتے ہوئے اللہ سے کچھ مانگے تو اللہ اسے وہ ضرور عطا فرماتا ہے۔",
        Review.draft,
      ),
      "en": CardMeaning(
        "There is an hour (opportune time) on Friday and if a Muslim gets it while praying and asks something from Allah, then Allah will definitely meet his demand.",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "03b",
    arabic:
        "يَوْمُ الْجُمُعَةِ اثْنَتَا عَشْرَةَ سَاعَةً، لَا يُوجَدُ فِيهَا عَبْدٌ مُسْلِمٌ يَسْأَلُ اللَّهَ شَيْئًا إِلَّا آتَاهُ إِيَّاهُ، فَالْتَمِسُوهَا آخِرَ سَاعَةٍ بَعْدَ الْعَصْرِ",
    sourceLineAr: "رواه أبو داود ١٠٤٨ والنسائي ١٣٨٩",
    sourceLineEn: "Abu Dawud 1048, an-Nasa'i 1389",
    kind: WordingKind.hadith,
    grading: "AD 1048 sahih (al-Albani)",
    meanings: {
      "en": CardMeaning(
        "Friday is divided into twelve hours. Amongst them there is an hour in which a Muslim does not ask Allah for anything but He gives it to him. So seek it in the last hour after the afternoon prayer.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "জুমুআর দিন বারো ঘণ্টা (প্রহর)। এর মধ্যে এমন একটি সময় আছে, তখন কোনো মুসলিম আল্লাহর কাছে কিছু চাইলে আল্লাহ তাকে তা দান করেন। অতএব তোমরা তা আসরের পরের শেষ সময়ে অনুসন্ধান করো।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Der Freitag hat zwölf Stunden. Darin gibt es eine Stunde, in der kein Muslim Allah um etwas bittet, ohne dass Er es ihm gibt. So sucht sie in der letzten Stunde nach dem 'Asr.",
        Review.draft,
      ),
      "es": CardMeaning(
        "El viernes tiene doce horas; en él hay una hora en la que ningún musulmán pide algo a Al-lah sin que Él se lo conceda. Buscadla, pues, en la última hora después del 'asr.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Le vendredi compte douze heures ; il y a parmi elles une heure où aucun musulman ne demande quelque chose à Allah sans qu'Il le lui accorde. Recherchez-la donc dans la dernière heure après le 'asr.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Hari Jumaat itu dua belas saat. Padanya ada satu saat yang tidaklah seorang Muslim memohon sesuatu kepada Allah melainkan Dia memberikannya. Maka carilah ia pada saat terakhir selepas Asar.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "В пятнице двенадцать часов, и есть [среди них] час, когда любой мусульманин, попросивший Аллаха о чём-либо, непременно получит это. Ищите же его в последний час после ‘асра.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Cuma günü on iki saattir. Onda öyle bir saat vardır ki, Müslüman bir kul o saatte Allah'tan bir şey isterse Allah onu mutlaka verir. Onu ikindiden sonraki son saatte arayın.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "جمعہ کا دن بارہ گھڑیوں کا ہے، اس میں ایک ایسی گھڑی ہے کہ کوئی مسلمان اس میں اللہ سے جو کچھ مانگے، اللہ اسے عطا فرما دیتا ہے، لہٰذا اسے عصر کے بعد آخری گھڑی میں تلاش کرو۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "04",
    arabic:
        "مَنِ اغْتَسَلَ يَوْمَ الْجُمُعَةِ غُسْلَ الْجَنَابَةِ ثُمَّ رَاحَ، فَكَأَنَّمَا قَرَّبَ بَدَنَةً",
    sourceLineAr: "رواه البخاري ٨٨١",
    sourceLineEn: "al-Bukhari 881",
    kind: WordingKind.hadith,
    grading: "Sahih (agreed upon)",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "Any person who takes a bath on Friday like the bath of Janaba and then goes for the prayer (in the first hour i.e. early), it is as if he had sacrificed a camel (in Allah's cause).",
        Review.draft,
      ),
      "bn": CardMeaning(
        "যে ব্যক্তি জুমু‘আর দিন নাপাকী থেকে ফরজ গোসলের ন্যায় গোসল করে এবং প্রথম প্রহরে মসজিদে গমন করে সে যেন একটি উট কুরবানী করল।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Wer am Freitag die Ganzkörperwaschung wie bei der Janabah vornimmt und dann frühzeitig (zum Gebet) geht, so ist es, als hätte er ein Kamel geopfert.",
        Review.hadeethEnc,
      ),
      "es": CardMeaning(
        "Quien se baña el viernes como lo hace para purificarse del estado de \"yanaba\" y luego se dirige a la mezquita es como si sacrificase un camello como ofrenda.",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Quiconque fait le vendredi un grand lavage semblable à celui de la janâbah, puis se rend [tôt à la mosquée], c'est comme s'il avait offert un chameau.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Sesiapa yang mandi pada hari Jumaat seperti mandi junub, kemudian pergi (awal ke masjid), maka seolah-olah dia telah berkorban seekor unta.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Тот, кто в пятницу совершит такое же полное омовение (гусль), какое совершают после большого осквернения (джанаба), а затем [пораньше] отправится [на молитву в мечеть], уподобится принесшему в жертву [ради Аллаха] верблюда.",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Bir kimse cuma günü cünüplükten temizleniyormuş gibi boy abdesti aldıktan sonra erkenden cuma namazına giderse bir deve kurban etmiş gibi sevap kazanır.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "جس نے جمعے کے دن جنابت کا غسل کیا، پھر پہلی گھڑی میں مسجد کی جانب چل پڑا، اس نے گویا ایک اونٹ کی قربانی دی۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "04b",
    arabic:
        "إِذَا كَانَ يَوْمُ الْجُمُعَةِ وَقَفَتِ الْمَلَائِكَةُ عَلَى بَابِ الْمَسْجِدِ يَكْتُبُونَ الْأَوَّلَ فَالْأَوَّلَ",
    sourceLineAr: "رواه البخاري ٩٢٩",
    sourceLineEn: "al-Bukhari 929",
    kind: WordingKind.hadith,
    quotedPartOf: true,
    grading: "Sahih",
    meanings: {
      "en": CardMeaning(
        "When it is a Friday, the angels stand at the gate of the mosque and keep on writing the names of the persons coming to the mosque in succession according to their arrivals.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "জুমার দিন ফেরেশতারা মসজিদের দরজায় দাঁড়িয়ে মসজিদে আগতদের নাম তাঁদের আগমনের ক্রমানুসারে লিখতে থাকেন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Am Freitag stehen die Engel am Tor der Moschee und schreiben die Namen derer, die zur Moschee kommen, in der Reihenfolge ihrer Ankunft auf.",
        Review.draft,
      ),
      "es": CardMeaning(
        "El viernes, los ángeles se sitúan a la puerta de la mezquita y van anotando los nombres de quienes acuden a ella por orden de llegada.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Le vendredi, les anges se tiennent à la porte de la mosquée et inscrivent les noms de ceux qui s’y rendent dans l’ordre de leur arrivée.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Pada hari Jumaat, para malaikat berdiri di pintu masjid dan mencatat nama mereka yang datang ke masjid mengikut urutan kedatangan mereka.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "По пятницам ангелы стоят у входа в мечеть и записывают имена приходящих в мечеть в том порядке, в каком они приходят.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Cuma günü melekler mescidin kapısında durur ve mescide gelenlerin adlarını geliş sırasına göre yazarlar.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "جمعے کا دن آتا ہے تو فرشتے مسجد کے دروازے پر کھڑے ہو کر مسجد میں آنے والوں کے نام ان کی آمد کی ترتیب سے لکھتے جاتے ہیں۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "04c",
    arabic:
        "لَا يَغْتَسِلُ رَجُلٌ يَوْمَ الْجُمُعَةِ، وَيَتَطَهَّرُ مَا اسْتَطَاعَ مِنْ طُهْرٍ، وَيَدَّهِنُ مِنْ دُهْنِهِ، أَوْ يَمَسُّ مِنْ طِيبِ بَيْتِهِ، ثُمَّ يَخْرُجُ فَلَا يُفَرِّقُ بَيْنَ اثْنَيْنِ، ثُمَّ يُصَلِّي مَا كُتِبَ لَهُ، ثُمَّ يُنْصِتُ إِذَا تَكَلَّمَ الْإِمَامُ، إِلَّا غُفِرَ لَهُ مَا بَيْنَهُ وَبَيْنَ الْجُمُعَةِ الْأُخْرَى",
    sourceLineAr: "رواه البخاري ٨٨٣",
    sourceLineEn: "al-Bukhari 883",
    kind: WordingKind.hadith,
    grading: "Sahih",
    meanings: {
      "en": CardMeaning(
        "Whoever takes a bath on Friday, purifies himself as much as he can, then uses his (hair) oil or perfumes himself with the scent of his house, then proceeds (for the Jumua prayer) and does not separate two persons sitting together (in the mosque), then prays as much as (Allah has) written for him and then remains silent while the Imam is delivering the Khutba, his sins in-between the present and the last Friday would be forgiven.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "যে ব্যক্তি জুমার দিন গোসল করে, যথাসাধ্য পবিত্রতা অর্জন করে, তারপর নিজের তেল চুলে মাখে অথবা ঘরের সুগন্ধি ব্যবহার করে, তারপর জুমার নামাজের জন্য বের হয়, মসজিদে পাশাপাশি বসা দুজনকে আলাদা করে না, তারপর তার জন্য যতটুকু নামাজ নির্ধারিত হয়েছে ততটুকু আদায় করে এবং ইমাম খুতবা দেওয়ার সময় নীরব থাকে, তার এই জুমা ও গত জুমার মধ্যবর্তী গুনাহগুলো ক্ষমা করে দেওয়া হয়।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Wer am Freitag ein Bad nimmt, sich so gut wie möglich reinigt, dann sein Haar mit seinem Öl pflegt oder sich mit dem Duft aus seinem Haus parfümiert, sich daraufhin zum Freitagsgebet begibt, sich in der Moschee nicht zwischen zwei nebeneinander Sitzende drängt, dann so viel betet, wie Allah ihm bestimmt hat, und schweigt, während der Imam die Predigt hält, dem werden die Sünden zwischen diesem und dem vergangenen Freitag vergeben.",
        Review.draft,
      ),
      "es": CardMeaning(
        "A quien se bañe el viernes, se purifique cuanto pueda, se unte el cabello con su aceite o se perfume con el perfume de su casa, salga luego para la oración del viernes sin separar a dos personas sentadas juntas en la mezquita, rece cuanto Al-lah haya decretado para él y guarde silencio mientras el imán pronuncia el sermón, se le perdonarán los pecados cometidos entre ese viernes y el anterior.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Quiconque prend un bain le vendredi, se purifie autant qu’il le peut, s’enduit ensuite les cheveux de son huile ou se parfume avec le parfum de sa maison, puis se rend à la prière du vendredi sans séparer deux personnes assises côte à côte dans la mosquée, prie autant qu’Allah l’a décrété pour lui et garde ensuite le silence pendant que l’imam prononce le sermon, se verra pardonner les péchés commis entre ce vendredi et le vendredi précédent.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Sesiapa yang mandi pada hari Jumaat, bersuci sedaya upayanya, kemudian memakai minyak rambutnya atau berwangi-wangian dengan wangian yang ada di rumahnya, lalu pergi menunaikan solat Jumaat tanpa memisahkan dua orang yang duduk bersebelahan di masjid, kemudian menunaikan solat sebanyak yang Allah tetapkan baginya dan diam ketika imam menyampaikan khutbah, akan diampunkan dosa-dosanya antara Jumaat itu dengan Jumaat sebelumnya.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Тому, кто в пятницу совершит полное омовение, очистится по мере сил, затем смажет волосы своим маслом или умастится благовониями, которые есть у него дома, после чего отправится на пятничную молитву, не станет раздвигать двоих сидящих рядом в мечети, совершит столько молитв, сколько предопределил ему Аллах, и будет молчать, пока имам произносит проповедь, простятся грехи, совершённые между этой и предыдущей пятницей.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Kim cuma günü gusleder, elinden geldiğince temizlenir, sonra kendi yağıyla saçını yağlar veya evindeki güzel kokudan sürünür, ardından cuma namazı için çıkar, mescitte yan yana oturan iki kişinin arasını ayırmaz, sonra Allah’ın kendisine takdir ettiği kadar namaz kılar ve imam hutbe okurken susarsa o cuma ile bir önceki cuma arasında işlediği günahlar bağışlanır.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "جو شخص جمعے کے دن غسل کرے، جہاں تک ہو سکے پاکی حاصل کرے، پھر اپنے بالوں میں اپنا تیل لگائے یا اپنے گھر کی خوشبو استعمال کرے، پھر نمازِ جمعہ کے لیے نکلے، مسجد میں ایک ساتھ بیٹھے ہوئے دو آدمیوں کو الگ نہ کرے، پھر جتنی نماز اللہ نے اس کے لیے لکھ دی ہے وہ پڑھے اور جب امام خطبہ دے تو خاموش رہے، اس کے اس جمعے اور پچھلے جمعے کے درمیان کے گناہ بخش دیے جاتے ہیں۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "05",
    arabic:
        "إِذَا جَاءَ رَمَضَانُ فُتِّحَتْ أَبْوَابُ الْجَنَّةِ، وَغُلِّقَتْ أَبْوَابُ النَّارِ، وَصُفِّدَتِ الشَّيَاطِينُ",
    sourceLineAr: "رواه مسلم ١٠٧٩",
    sourceLineEn: "Muslim 1079",
    kind: WordingKind.hadith,
    grading: "Sahih",
    meanings: {
      "en": CardMeaning(
        "When Ramadan comes, the gates of Paradise are opened, the gates of Hellfire are closed, and the devils are chained.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "যখন রমযান আসে তখন জান্নাতের দরজাসমূহ উন্মুক্ত করে দেওয়া হয় আর জাহান্নামের দরজাসমূহ বন্ধ করে দেওয়া হয় এবং শয়তানগুলোকে শিকলে বন্দী করা হয়।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Wenn der Ramadan kommt, werden die Tore des Paradieses geöffnet, die Tore des Feuers verschlossen und die Teufel in Ketten gelegt.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Cuando llega el mes de Ramadán se abren las puertas del paraíso, se cierran las puertas del fuego y los demonios son encadenados.",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Lorsque vient le Ramadan, les portes du Paradis sont ouvertes, les portes du Feu sont fermées et les démons sont enchaînés.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Apabila datang Ramadan, dibukakan pintu-pintu syurga, ditutup pintu-pintu neraka, dan dibelenggu syaitan-syaitan.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Когда приходит рамадан, открываются врата Рая, закрываются врата Ада и заковываются шайтаны.",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Ramazan ayı girdiği vakit, Cennet'in kapıları açılır, Cehennem'in kapıları kapatılır ve şeytanlar zincire vurulur.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "جب رمضان آتا ہے تو جنت کے دروازے کھول دیے جاتے ہیں، جہنم کے دروازے بند کر دیے جاتے ہیں اور شیطانوں کو بیڑیاں پہنا دی جاتی ہیں۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "05b",
    arabic:
        "أَتَاكُمْ رَمَضَانُ، شَهْرٌ مُبَارَكٌ، فَرَضَ اللَّهُ عَزَّ وَجَلَّ عَلَيْكُمْ صِيَامَهُ، تُفْتَحُ فِيهِ أَبْوَابُ السَّمَاءِ، وَتُغْلَقُ فِيهِ أَبْوَابُ الْجَحِيمِ، وَتُغَلُّ فِيهِ مَرَدَةُ الشَّيَاطِينِ، لِلَّهِ فِيهِ لَيْلَةٌ خَيْرٌ مِنْ أَلْفِ شَهْرٍ، مَنْ حُرِمَ خَيْرَهَا فَقَدْ حُرِمَ",
    sourceLineAr: "رواه النسائي ٢١٠٦، صححه الألباني لشواهده",
    sourceLineEn:
        "an-Nasa'i 2106; sahih per al-Albani through supporting reports",
    kind: WordingKind.hadith,
    grading: "Sahih (al-Albani, supporting reports)",
    meanings: {
      "bn": CardMeaning(
        "তোমাদের কাছে এসেছে রমজান, এক বরকতময় মাস। মহাপরাক্রমশালী ও মহান আল্লাহ এ মাসে রোজা রাখা তোমাদের ওপর ফরজ করেছেন। এ মাসে আসমানের দরজাগুলো খুলে দেওয়া হয়, জাহান্নামের দরজাগুলো বন্ধ করে দেওয়া হয় এবং প্রত্যেক শয়তানকে শিকল পরানো হয়। এ মাসে আল্লাহর এমন এক রাত আছে, যা হাজার মাসের চেয়েও উত্তম। যে এ রাতের কল্যাণ থেকে বঞ্চিত হয়, সে তো সত্যিই বঞ্চিত।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Der Ramadan ist zu euch gekommen, ein gesegneter Monat, in dem Allah, der Mächtige und Erhabene, euch das Fasten zur Pflicht gemacht hat. In ihm werden die Tore der Himmel geöffnet und die Tore der Hölle geschlossen, und jeder Teufel wird in Ketten gelegt. In ihm hat Allah eine Nacht, die besser ist als tausend Monate. Wem ihr Gutes entgeht, dem ist wahrlich viel entgangen.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Os ha llegado Ramadán, un mes bendito en el que Al-lah, el Poderoso, el Excelso, os ha prescrito el ayuno. En él se abren las puertas de los cielos, se cierran las del Infierno y se encadena a todos los demonios. En él hay una noche que Al-lah ha hecho mejor que mil meses. Quien se ve privado de su bien está, en verdad, privado de un gran bien.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Le Ramadan vous est venu, un mois béni durant lequel Allah, le Tout-Puissant, le Très-Haut, vous a prescrit le jeûne. Les portes des cieux s’y ouvrent, celles de l’Enfer s’y ferment et chaque démon est enchaîné. Allah y a placé une nuit meilleure que mille mois. Celui qui est privé de ses bienfaits est véritablement privé de tout bien.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Telah datang kepada kamu Ramadan, bulan yang diberkati. Allah Yang Maha Perkasa lagi Maha Tinggi mewajibkan kamu berpuasa pada bulan ini. Pada bulan ini pintu-pintu langit dibuka, pintu-pintu neraka ditutup dan setiap syaitan dibelenggu. Pada bulan ini Allah menetapkan satu malam yang lebih baik daripada seribu bulan. Sesiapa yang terlepas daripada kebaikannya benar-benar rugi.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "К вам пришёл Рамадан — благословенный месяц, в который Могущественный и Возвышенный Аллах обязал вас поститься. В нём открываются врата небес, закрываются врата Ада и каждого шайтана заковывают в цепи. В этом месяце у Аллаха есть ночь, которая лучше тысячи месяцев. Кто лишён её блага, тот поистине обделён.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Size mübarek ramazan ayı geldi. Aziz ve yüce Allah bu ayda oruç tutmayı size farz kıldı. Bu ayda göklerin kapıları açılır, cehennemin kapıları kapanır ve her şeytan zincire vurulur. Bu ayda Allah’ın bin aydan daha hayırlı bir gecesi vardır. Bu gecenin hayrından mahrum kalan, gerçekten mahrum kalmıştır.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "تمہارے پاس رمضان کا بابرکت مہینہ آ گیا ہے۔ اللہ عزوجل نے تم پر اس مہینے کے روزے فرض کیے ہیں۔ اس میں آسمانوں کے دروازے کھول دیے جاتے ہیں، جہنم کے دروازے بند کر دیے جاتے ہیں اور ہر شیطان کو زنجیروں میں جکڑ دیا جاتا ہے۔ اس مہینے میں اللہ کی ایک رات ایسی ہے جو ہزار مہینوں سے بہتر ہے۔ جو اس کی بھلائی سے محروم رہا وہ واقعی محروم رہا۔",
        Review.draft,
      ),
      "en": CardMeaning(
        "There has come to you Ramadan, a blessed month, which Allah, the Mighty and Sublime, has enjoined you to fast. In it the gates of heavens are opened and the gates of Hell are closed, and every devil is chained up. In it Allah has a night which is better than a thousand months; whoever is deprived of its goodness is indeed deprived.",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "05c",
    arabic:
        "شَهۡرُ رَمَضَانَ ٱلَّذِيٓ أُنزِلَ فِيهِ ٱلۡقُرۡءَانُ هُدٗى لِّلنَّاسِ وَبَيِّنَٰتٖ مِّنَ ٱلۡهُدَىٰ وَٱلۡفُرۡقَانِۚ",
    sourceLineAr: "البقرة: ١٨٥",
    sourceLineEn: "Al-Baqarah 2:185",
    kind: WordingKind.quran,
    quotedPartOf: true,
    grading: "Quran",
    meanings: {
      "en": CardMeaning(
        "The month of Ramadhan [is that] in which was revealed the Qur'an, a guidance for the people and clear proofs of guidance and criterion.",
        Review.quran,
      ),
      "tr": CardMeaning(
        "Ramazan ayı, ki onda Kuran, insanlara yol gösterici ve doğruyu yanlıştan ayırıcı belgeler olarak indirildi.",
        Review.quran,
      ),
      "fr": CardMeaning(
        "(Ces jours sont) le mois de Ramadân au cours duquel le Coran a été descendu comme guide pour les gens, et preuves claires de la bonne direction et du discernement.",
        Review.quran,
      ),
      "de": CardMeaning(
        "Der Monat Ramadan (ist es), in dem der Qur'an als Rechtleitung für die Menschen herabgesandt worden ist und als klare Beweise der Rechtleitung und der Unterscheidung.",
        Review.quran,
      ),
      "es": CardMeaning(
        "Es el mes de ramadán, en que fue revelado el Corán como dirección para los hombres y como pruebas claras de la Dirección y del Criterio.",
        Review.quran,
      ),
      "ur": CardMeaning(
        "(روزوں کا مہینہ) رمضان کا مہینہ (ہے) جس میں قرآن (اول اول) نازل ہوا جو لوگوں کا رہنما ہے اور (جس میں) ہدایت کی کھلی نشانیاں ہیں اور (جو حق و باطل کو) الگ الگ کرنے والا ہے",
        Review.quran,
      ),
      "ru": CardMeaning(
        "В месяц рамадан был ниспослан Коран - верное руководство для людей, ясные доказательства из верного руководства и различение.",
        Review.quran,
      ),
      "ms": CardMeaning(
        "(Masa yang diwajibkan kamu berpuasa itu ialah) bulan Ramadan yang padanya diturunkan Al-Quran, menjadi petunjuk bagi sekalian manusia, dan menjadi keterangan-keterangan yang menjelaskan petunjuk dan (menjelaskan) perbezaan antara yang benar dengan yang salah.",
        Review.quran,
      ),
      "bn": CardMeaning(
        "রমযান মাসই হল সে মাস, যাতে নাযিল করা হয়েছে কোরআন, যা মানুষের জন্য হেদায়েত এবং সত্যপথ যাত্রীদের জন্য সুষ্পষ্ট পথ নির্দেশ আর ন্যায় ও অন্যায়ের মাঝে পার্থক্য বিধানকারী।",
        Review.quran,
      ),
    },
  ),
  CardWording(
    id: "06",
    arabic: "اللَّهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّي",
    sourceLineAr: "رواه الترمذي ٣٥١٣ وابن ماجه ٣٨٥٠",
    sourceLineEn: "al-Tirmidhi 3513, Ibn Majah 3850",
    kind: WordingKind.hadith,
    grading: "Sahih (al-Albani); hasan sahih (al-Tirmidhi)",
    meanings: {
      "en": CardMeaning(
        "O Allah, indeed You are Pardoning, You love pardon, so pardon me.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "হে আল্লাহ! নিশ্চয়ই আপনি ক্ষমাশীল, আপনি ক্ষমা করতে ভালোবাসেন; অতএব আমাকে ক্ষমা করুন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "O Allah, Du bist der Verzeihende, Du liebst das Verzeihen, so verzeih mir.",
        Review.draft,
      ),
      "es": CardMeaning(
        "¡Oh Al-lah! Tú eres Indulgente y amas la indulgencia, así que perdóname.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Ô Allah, Tu es Celui qui pardonne et Tu aimes le pardon, alors pardonne-moi.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Ya Allah, sesungguhnya Engkau Maha Pemaaf, Engkau suka memaafkan, maka maafkanlah aku.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "О Аллах, поистине, Ты — Прощающий, Ты любишь прощать, так прости же меня!",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah'ım! Sen affedicisin, affetmeyi seversin; beni affet.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اے اللہ! بے شک تو بہت معاف کرنے والا ہے، معاف کرنا پسند کرتا ہے، پس مجھے معاف فرما دے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "06b",
    arabic:
        "كَانَ النَّبِيُّ ﷺ إِذَا دَخَلَ الْعَشْرُ شَدَّ مِئْزَرَهُ، وَأَحْيَا لَيْلَهُ، وَأَيْقَظَ أَهْلَهُ",
    sourceLineAr: "رواه البخاري ٢٠٢٤ ومسلم ١١٧٤",
    sourceLineEn: "al-Bukhari 2024 / Muslim 1174",
    kind: WordingKind.hadith,
    grading: "Sahih (agreed upon)",
    meanings: {
      "en": CardMeaning(
        "With the start of the last ten days of Ramadan, the Prophet (ﷺ) used to tighten his waist belt (i.e. work hard) and used to pray all the night, and used to keep his family awake for the prayers.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "রমজানের শেষ দশ দিন শুরু হলে নবী ﷺ কোমর বেঁধে নিতেন (অর্থাৎ ইবাদতে খুব পরিশ্রম করতেন), সারা রাত নামাজ পড়তেন এবং নামাজের জন্য পরিবারের লোকদের জাগিয়ে রাখতেন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Wenn die letzten zehn Tage des Ramadan begannen, zog der Prophet ﷺ seinen Gürtel fest (d. h. er strengte sich besonders an), betete die ganze Nacht und hielt seine Familie zum Gebet wach.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Cuando comenzaban los diez últimos días de Ramadán, el Profeta ﷺ se ceñía el cinturón (es decir, se esforzaba mucho), rezaba toda la noche y mantenía despierta a su familia para las oraciones.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Lorsque commençaient les dix derniers jours de Ramadan, le Prophète ﷺ serrait sa ceinture (c’est-à-dire qu’il redoublait d’efforts), priait toute la nuit et tenait sa famille éveillée pour les prières.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Apabila bermula sepuluh hari terakhir Ramadan, Nabi ﷺ mengikat erat kainnya (yakni bersungguh-sungguh beribadah), menunaikan solat sepanjang malam dan memastikan keluarganya berjaga untuk menunaikan solat.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Когда наступали последние десять дней рамадана, Пророк ﷺ туже затягивал пояс (то есть проявлял особое усердие), молился всю ночь и не давал своим домочадцам спать, чтобы они молились.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Ramazanın son on günü girince Peygamber ﷺ kuşağını sıkıca bağlar (yani büyük gayret gösterir), bütün gece namaz kılar ve ailesini namaz için uyanık tutardı.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "رمضان کا آخری عشرہ شروع ہوتا تو نبی ﷺ کمر کس لیتے (یعنی خوب محنت کرتے)، ساری رات نماز پڑھتے اور اپنے گھر والوں کو بھی نماز کے لیے جگائے رکھتے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "06c",
    arabic:
        "تَحَرَّوْا لَيْلَةَ الْقَدْرِ فِي الْوِتْرِ مِنَ الْعَشْرِ الْأَوَاخِرِ مِنْ رَمَضَانَ",
    sourceLineAr: "رواه البخاري ٢٠١٧",
    sourceLineEn: "al-Bukhari 2017",
    kind: WordingKind.hadith,
    grading: "Sahih",
    meanings: {
      "bn": CardMeaning(
        "রমজানের শেষ দশ দিনের বেজোড় রাতগুলোতে লাইলাতুল কদর খোঁজো।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Sucht die Nacht der Bestimmung in den ungeraden Nächten der letzten zehn Tage des Ramadan.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Buscad la Noche del Decreto en las noches impares de los últimos diez días de Ramadán.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Recherchez la Nuit du Destin parmi les nuits impaires des dix derniers jours du Ramadan.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Carilah Lailatulqadar pada malam-malam ganjil dalam sepuluh hari terakhir Ramadan.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Ищите Ночь предопределения в нечётные ночи последних десяти дней Рамадана.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Kadir Gecesi’ni ramazanın son on gününün tek sayılı gecelerinde arayın.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "شبِ قدر کو رمضان کے آخری دس دنوں کی طاق راتوں میں تلاش کرو۔",
        Review.draft,
      ),
      "en": CardMeaning(
        "Search for the Night of Qadr in the odd nights of the last ten days of Ramadan.",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "07",
    arabic:
        "ذَهَبَ الظَّمَأُ، وَابْتَلَّتِ الْعُرُوقُ، وَثَبَتَ الْأَجْرُ إِنْ شَاءَ اللَّهُ",
    sourceLineAr: "رواه أبو داود ٢٣٥٧",
    sourceLineEn: "Abu Dawud 2357",
    kind: WordingKind.hadith,
    grading: "Hasan (al-Albani, Arna'ut)",
    meanings: {
      "en": CardMeaning(
        "Thirst has gone, the arteries are moist, and the reward is sure, if Allah wills.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "পিপাসা দূর হয়েছে, শিরাগুলো সিক্ত হয়েছে এবং ইনশাআল্লাহ প্রতিদান সাব্যস্ত হয়েছে।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Der Durst ist vergangen, die Adern sind befeuchtet, und der Lohn ist gewiss, so Allah will.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Se ha ido la sed, se han humedecido las venas y la recompensa está asegurada, si Al-lah quiere.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "La soif est partie, les veines se sont humectées et la récompense est acquise, si Allah le veut.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Telah hilang dahaga, telah basah urat-urat, dan telah tetap pahala, insya-Allah.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Ушла жажда, увлажнились жилы, и утвердилась награда, если пожелает Аллах.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Susuzluk gitti, damarlar ıslandı ve inşallah sevap da kesinleşti.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "پیاس بجھ گئی، رگیں تر ہو گئیں اور اگر اللہ نے چاہا تو اجر ثابت ہو گیا۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "08",
    arabic:
        "مَا مِنْ أَيَّامٍ الْعَمَلُ الصَّالِحُ فِيهِنَّ أَحَبُّ إِلَى اللَّهِ مِنْ هَذِهِ الْأَيَّامِ الْعَشْرِ",
    sourceLineAr: "رواه الترمذي ٧٥٧، وأصله في البخاري ٩٦٩",
    sourceLineEn: "al-Tirmidhi 757; its origin is in al-Bukhari 969",
    kind: WordingKind.hadith,
    grading: "Sahih",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "There are no days in which righteous deeds are more beloved to Allah than those ten days.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "এমন কোন দিন নাই যাতে নেক আমল করা আল্লাহর নিকট এ দিনগুলো অর্থাৎ যিলহজ্জ মাসের দশ দিনের নেক আমল অপেক্ষা অধিক প্রিয় হবে।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Es gibt keine Tage, an denen gute Taten Allah lieber sind als an diesen Tagen. (Gemeint sind die ersten zehn Tage von Dhul-Hijjah.)",
        Review.hadeethEnc,
      ),
      "es": CardMeaning(
        "No hay días en los que las buenas acciones sean más queridas para Al-lah que en estos días (es decir, en los primeros diez días de \"dhul hiyyah\").",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Il n'est pas de jours où les œuvres vertueuses soient plus aimées d'Allah que ces jours-ci ! (C'est-à-dire : les dix premiers jours du mois de Dhoûl Ḥijjah.)",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Tiada hari-hari yang amalan soleh padanya lebih dicintai oleh Allah daripada sepuluh hari ini.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Дела, совершаемые в эти дни, Аллах любит больше, чем дела, совершаемые в любые другие дни (имея в виду первые десять дней зу-ль-хиджжи).",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Bu günlerde yapılan salih amelin Allah Teâlâ'ya daha sevimli olduğu bu on günden (Zilhicce'nin ilk on gününden) başka gün yoktur.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "ایسے کوئی دن نہیں ہیں، جن میں نیکی کے کام کرنا اللہ کے نزدیک ان دنوں میں نیکی کے کام کرنے سے زیادہ محبوب ہو۔ (آپ کی مراد ذو الحجہ مہینہ کے ابتدائی دس دن ہیں۔)",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "08b",
    arabic: "وَٱلۡفَجۡرِ ١   وَلَيَالٍ عَشۡرٖ ٢",
    sourceLineAr: "الفجر: ١–٢",
    sourceLineEn: "al-Fajr 89:1–2",
    kind: WordingKind.quran,
    grading: "Quran",
    meanings: {
      "en": CardMeaning("By the dawn / And [by] ten nights", Review.quran),
      "tr": CardMeaning(
        "Tanyerinin ağarmasına and olsun; Zilhicce ayının ilk on gecesine and olsun;",
        Review.quran,
      ),
      "fr": CardMeaning("Par l'Aube! Et par les dix nuits!", Review.quran),
      "de": CardMeaning(
        "Bei der Morgendämmerung und den zehn Nächten",
        Review.quran,
      ),
      "es": CardMeaning("¡Por el alba! ¡Por diez noches!", Review.quran),
      "ur": CardMeaning("فجر کی قسم اور دس راتوں کی", Review.quran),
      "ru": CardMeaning("Клянусь зарею! Клянусь десятью ночами!", Review.quran),
      "ms": CardMeaning(
        "Demi waktu fajar; Dan malam yang sepuluh (yang mempunyai kelebihan di sisi Allah);",
        Review.quran,
      ),
      "bn": CardMeaning("শপথ ফজরের, শপথ দশ রাত্রির,", Review.quran),
    },
  ),
  CardWording(
    id: "09",
    arabic:
        "اللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ، لَا إِلَهَ إِلَّا اللَّهُ، وَاللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ، وَلِلَّهِ الْحَمْدُ",
    sourceLineAr: "أثر عن ابن مسعود رضي الله عنه — مصنف ابن أبي شيبة",
    sourceLineEn: "Athar of Ibn Mas'ud — Musannaf Ibn Abi Shaybah",
    kind: WordingKind.athar,
    grading: "Athar, sahih chain",
    meanings: {
      "en": CardMeaning(
        "Allah is the Greatest, Allah is the Greatest; there is no god but Allah; Allah is the Greatest, Allah is the Greatest, and to Allah belongs all praise.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "আল্লাহ সর্বমহান, আল্লাহ সর্বমহান; আল্লাহ ছাড়া কোনো ইলাহ নেই; আল্লাহ সর্বমহান, আল্লাহ সর্বমহান, আর সকল প্রশংসা আল্লাহরই।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Allah ist der Größte, Allah ist der Größte; es gibt keinen Gott außer Allah; Allah ist der Größte, Allah ist der Größte, und Allah gebührt alles Lob.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Al-lah es el más Grande, Al-lah es el más Grande; no hay más dios que Al-lah; Al-lah es el más Grande, Al-lah es el más Grande, y a Al-lah pertenece toda alabanza.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Allah est le plus Grand, Allah est le plus Grand ; il n'y a de divinité qu'Allah ; Allah est le plus Grand, Allah est le plus Grand, et à Allah la louange.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Allah Maha Besar, Allah Maha Besar; tiada tuhan melainkan Allah; Allah Maha Besar, Allah Maha Besar, dan bagi Allah segala puji.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Аллах велик, Аллах велик, нет божества, кроме Аллаха; Аллах велик, Аллах велик, и хвала Аллаху.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah en büyüktür, Allah en büyüktür; Allah'tan başka ilah yoktur; Allah en büyüktür, Allah en büyüktür; hamd yalnız Allah'adır.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اللہ سب سے بڑا ہے، اللہ سب سے بڑا ہے، اللہ کے سوا کوئی معبود نہیں، اللہ سب سے بڑا ہے، اللہ سب سے بڑا ہے، اور تمام تعریف اللہ ہی کے لیے ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "09b",
    arabic: "اللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ كَبِيرًا",
    sourceLineAr: "أثر عن سلمان رضي الله عنه — مصنف عبد الرزاق",
    sourceLineEn: "Athar of Salman — Musannaf 'Abd al-Razzaq",
    kind: WordingKind.athar,
    grading: "Athar, sahih chain (Ibn Hajar)",
    meanings: {
      "bn": CardMeaning(
        "আল্লাহ সর্বশ্রেষ্ঠ, আল্লাহ সর্বশ্রেষ্ঠ, আল্লাহ সর্বশ্রেষ্ঠ, তাঁর মহত্ত্ব কত মহান!",
        Review.draft,
      ),
      "de": CardMeaning(
        "Allah ist der Größte, Allah ist der Größte, Allah ist der Größte, unermesslich groß!",
        Review.draft,
      ),
      "es": CardMeaning(
        "¡Al-lah es el más grande, Al-lah es el más grande, Al-lah es el más grande, inmensamente grande!",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Allah est le Plus Grand, Allah est le Plus Grand, Allah est le Plus Grand, infiniment grand !",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Allah Maha Besar, Allah Maha Besar, Allah Maha Besar dengan segala kebesaran-Nya.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Аллах превелик, Аллах превелик, Аллах превелик неизмеримо!",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah en büyüktür, Allah en büyüktür, Allah en büyüktür, O ne kadar büyüktür!",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اللہ سب سے بڑا ہے، اللہ سب سے بڑا ہے، اللہ سب سے بڑا ہے، بہت بڑا!",
        Review.draft,
      ),
      "en": CardMeaning(
        "Allah is the Greatest, Allah is the Greatest, Allah is the Greatest, greatly.",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "10",
    arabic:
        "صِيَامُ يَوْمِ عَرَفَةَ أَحْتَسِبُ عَلَى اللَّهِ أَنْ يُكَفِّرَ السَّنَةَ الَّتِي قَبْلَهُ وَالسَّنَةَ الَّتِي بَعْدَهُ",
    sourceLineAr: "رواه مسلم ١١٦٢",
    sourceLineEn: "Muslim 1162",
    kind: WordingKind.hadith,
    grading: "Sahih",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "I seek from Allah that fasting on the day of 'Arafa may atone for the sins of the preceding and the coming years.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "আরাফার দিনের সিয়াম সম্পর্কে আমি আল্লাহর কাছে আশা রাখি যে, তা পূর্ববর্তী এক বছর ও পরবর্তী এক বছরের গুনাহ মোচন করে দেবে।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Vom Fasten am Tag von 'Arafa erhoffe ich von Allah, dass es (die Sünden) des Jahres davor und des Jahres danach sühnt.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Del ayuno del día de 'Arafa espero de Al-lah que expíe (los pecados de) el año anterior y el año siguiente.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Le jeûne du jour de 'Arafah, j'espère d'Allah qu'il expie [les péchés de] l'année qui le précède et l'année qui le suit.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Puasa hari Arafah, aku mengharapkan daripada Allah agar ia menghapuskan (dosa) setahun sebelumnya dan setahun selepasnya.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Пост в день ‘Арафа — я надеюсь, что Аллах простит [за него грехи] прошлого года и следующего.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Arefe günü orucunun, önceki yılın ve sonraki yılın günahlarına kefaret olmasını Allah'tan umarım.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "عرفہ کے دن کے روزے کے بارے میں مجھے اللہ سے امید ہے کہ وہ ایک سال پہلے اور ایک سال بعد کے گناہوں کا کفارہ بن جائے گا۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "10b",
    arabic:
        "مَا مِنْ يَوْمٍ أَكْثَرَ مِنْ أَنْ يُعْتِقَ اللَّهُ فِيهِ عَبْدًا مِنَ النَّارِ مِنْ يَوْمِ عَرَفَةَ",
    sourceLineAr: "رواه مسلم ١٣٤٨",
    sourceLineEn: "Muslim 1348",
    kind: WordingKind.hadith,
    grading: "Sahih",
    meanings: {
      "en": CardMeaning(
        "There is no day when God sets free more servants from Hell than the Day of 'Arafa.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "আরাফার দিনের চেয়ে বেশি সংখ্যক বান্দাকে আল্লাহ আর কোনো দিন জাহান্নাম থেকে মুক্তি দেন না।",
        Review.draft,
      ),
      "de": CardMeaning(
        "An keinem Tag befreit Allah mehr Diener aus dem Höllenfeuer als am Tag von 'Arafa.",
        Review.draft,
      ),
      "es": CardMeaning(
        "No hay día en que Al-lah libere del Fuego a más siervos que el día de 'Arafa.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Il n’est pas de jour où Allah affranchisse du Feu plus de serviteurs que le jour de 'Arafah.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Tiada hari yang padanya Allah membebaskan lebih ramai hamba daripada api neraka berbanding dengan hari Arafah.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Ни в какой другой день Аллах не освобождает от Огня столько Своих рабов, сколько в день ‘Арафа.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah’ın cehennem ateşinden Arefe gününden daha çok kul azat ettiği bir gün yoktur.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "کوئی دن ایسا نہیں جس میں اللہ عرفہ کے دن سے زیادہ بندوں کو جہنم سے آزاد فرماتا ہو۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "11",
    arabic: "تَقَبَّلَ اللَّهُ مِنَّا وَمِنْكُمْ",
    sourceLineAr: "من فعل الصحابة — حسّنه ابن حجر",
    sourceLineEn: "Practice of the Companions — hasan per Ibn Hajar",
    kind: WordingKind.athar,
    grading: "Athar, hasan",
    meanings: {
      "en": CardMeaning(
        "May Allah accept [our good deeds] from us and from you.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "আল্লাহ আমাদের ও আপনাদের পক্ষ থেকে (আমল) কবুল করুন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Möge Allah (die guten Taten) von uns und von euch annehmen.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Que Al-lah acepte (las obras) de nosotros y de vosotros.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Qu'Allah accepte [nos œuvres] de nous et de vous.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Semoga Allah menerima (amalan) daripada kami dan daripada kamu.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Да примет Аллах [благие дела] от нас и от вас!",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah bizden ve sizden (amellerimizi) kabul etsin.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اللہ ہم سے اور آپ سے (نیک اعمال) قبول فرمائے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "11b",
    arabic: "عِيدٌ مُبَارَكٌ",
    sourceLineAr: "تهنئة متعارفة",
    sourceLineEn: "customary greeting",
    kind: WordingKind.custom,
    grading: "Customary greeting",
    meanings: {
      "en": CardMeaning("Eid Mubarak", Review.draft),
      "bn": CardMeaning("ঈদ মোবারক", Review.draft),
      "de": CardMeaning("Gesegnetes Fest (Eid Mubarak)", Review.draft),
      "es": CardMeaning("¡Eid Mubarak! – bendita fiesta", Review.draft),
      "fr": CardMeaning("Aïd Moubarak – bonne fête bénie", Review.draft),
      "ms": CardMeaning("Selamat Hari Raya (Eid Mubarak)", Review.draft),
      "ru": CardMeaning(
        "Ид мубарак – благословенного праздника!",
        Review.draft,
      ),
      "tr": CardMeaning("Bayramınız mübarek olsun", Review.draft),
      "ur": CardMeaning("عید مبارک", Review.draft),
    },
  ),
  CardWording(
    id: "12",
    arabic: "تَقَبَّلَ اللَّهُ مِنَّا وَمِنْكُمْ",
    sourceLineAr: "من فعل الصحابة — حسّنه ابن حجر",
    sourceLineEn: "Practice of the Companions — hasan per Ibn Hajar",
    kind: WordingKind.athar,
    grading: "Athar, hasan",
    meanings: {
      "en": CardMeaning(
        "May Allah accept [our good deeds] from us and from you.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "আল্লাহ আমাদের ও আপনাদের পক্ষ থেকে (আমল) কবুল করুন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Möge Allah (die guten Taten) von uns und von euch annehmen.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Que Al-lah acepte (las obras) de nosotros y de vosotros.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Qu'Allah accepte [nos œuvres] de nous et de vous.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Semoga Allah menerima (amalan) daripada kami dan daripada kamu.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Да примет Аллах [благие дела] от нас и от вас!",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah bizden ve sizden (amellerimizi) kabul etsin.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اللہ ہم سے اور آپ سے (نیک اعمال) قبول فرمائے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "12b",
    arabic: "عِيدٌ مُبَارَكٌ",
    sourceLineAr: "تهنئة متعارفة",
    sourceLineEn: "customary greeting",
    kind: WordingKind.custom,
    grading: "Customary greeting",
    meanings: {
      "en": CardMeaning("Eid Mubarak", Review.draft),
      "bn": CardMeaning("ঈদ মোবারক", Review.draft),
      "de": CardMeaning("Gesegnetes Fest (Eid Mubarak)", Review.draft),
      "es": CardMeaning("¡Eid Mubarak! – bendita fiesta", Review.draft),
      "fr": CardMeaning("Aïd Moubarak – bonne fête bénie", Review.draft),
      "ms": CardMeaning("Selamat Hari Raya (Eid Mubarak)", Review.draft),
      "ru": CardMeaning(
        "Ид мубарак – благословенного праздника!",
        Review.draft,
      ),
      "tr": CardMeaning("Bayramınız mübarek olsun", Review.draft),
      "ur": CardMeaning("عید مبارک", Review.draft),
    },
  ),
  CardWording(
    id: "13",
    arabic:
        "صِيَامُ يَوْمِ عَاشُورَاءَ أَحْتَسِبُ عَلَى اللَّهِ أَنْ يُكَفِّرَ السَّنَةَ الَّتِي قَبْلَهُ",
    sourceLineAr: "رواه مسلم ١١٦٢",
    sourceLineEn: "Muslim 1162",
    kind: WordingKind.hadith,
    grading: "Sahih",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "I seek from Allah that fasting on the day of Ashura may atone for the sins of the preceding year.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "আশূরার দিনের সিয়াম সম্পর্কে আমি আল্লাহর কাছে আশা রাখি যে, তা পূর্ববর্তী এক বছরের গুনাহ মোচন করে দেবে।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Vom Fasten am Tag von 'Aschura erhoffe ich von Allah, dass es (die Sünden) des Jahres davor sühnt.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Del ayuno del día de 'Ashura espero de Al-lah que expíe (los pecados de) el año anterior.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Le jeûne du jour de 'Âshûrâ', j'espère d'Allah qu'il expie [les péchés de] l'année qui le précède.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Puasa hari Asyura, aku mengharapkan daripada Allah agar ia menghapuskan (dosa) setahun sebelumnya.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Пост в день ‘Ашура — я надеюсь, что Аллах простит [за него грехи] прошлого года.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Aşure günü orucunun, önceki yılın günahlarına kefaret olmasını Allah'tan umarım.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "عاشوراء کے دن کے روزے کے بارے میں مجھے اللہ سے امید ہے کہ وہ گزشتہ ایک سال کے گناہوں کا کفارہ بن جائے گا۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "13b",
    arabic: "لَئِنْ بَقِيتُ إِلَى قَابِلٍ لَأَصُومَنَّ التَّاسِعَ",
    sourceLineAr: "رواه مسلم ١١٣٤",
    sourceLineEn: "Muslim 1134b",
    kind: WordingKind.hadith,
    grading: "Sahih",
    meanings: {
      "bn": CardMeaning(
        "আগামী বছর পর্যন্ত বেঁচে থাকলে আমি অবশ্যই নবম দিনে রোজা রাখব।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Wenn ich bis zum nächsten Jahr lebe, werde ich gewiss am neunten Tag fasten.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Si vivo hasta el año que viene, sin duda ayunaré el noveno día.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Si je suis encore en vie l’année prochaine, je jeûnerai assurément le neuvième jour.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Jika aku masih hidup hingga tahun hadapan, pasti aku akan berpuasa pada hari kesembilan.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Если я доживу до следующего года, то непременно буду поститься в девятый день.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Gelecek yıla kadar yaşarsam mutlaka dokuzuncu gün oruç tutacağım.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اگر میں اگلے سال تک زندہ رہا تو نویں دن ضرور روزہ رکھوں گا۔",
        Review.draft,
      ),
      "en": CardMeaning(
        "If I live till the next (year), I would definitely observe fast on the 9th.",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "13c",
    arabic: "صَامَ يَوْمَ عَاشُورَاءَ وَأَمَرَ بِصِيَامِهِ",
    sourceLineAr: "رواه مسلم ١١٣٤",
    sourceLineEn: "Muslim 1134",
    kind: WordingKind.hadith,
    grading: "Sahih",
    meanings: {
      "en": CardMeaning(
        "The Messenger of Allah (ﷺ) fasted on the day of 'Ashura and commanded that it should be observed as a fast.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "আল্লাহর রাসুল ﷺ আশূরার দিন রোজা রেখেছিলেন এবং সেদিন রোজা রাখার নির্দেশ দিয়েছিলেন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Der Gesandte Allahs ﷺ fastete am Tag von 'Aschura und ordnete an, an diesem Tag zu fasten.",
        Review.draft,
      ),
      "es": CardMeaning(
        "El Mensajero de Al-lah ﷺ ayunó el día de 'Ashura y ordenó que se ayunara ese día.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Le Messager d’Allah ﷺ jeûna le jour de 'Âshûrâ' et ordonna de jeûner ce jour-là.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Rasulullah ﷺ berpuasa pada hari Asyura dan memerintahkan agar berpuasa pada hari itu.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Посланник Аллаха ﷺ постился в день ‘Ашура и велел соблюдать пост в этот день.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah Resûlü ﷺ Aşure günü oruç tuttu ve o gün oruç tutulmasını emretti.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اللہ کے رسول ﷺ نے عاشوراء کے دن روزہ رکھا اور اس دن روزہ رکھنے کا حکم دیا۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "14",
    arabic: "أَفْضَلُ الصِّيَامِ بَعْدَ رَمَضَانَ شَهْرُ اللَّهِ الْمُحَرَّمُ",
    sourceLineAr: "رواه مسلم ١١٦٣",
    sourceLineEn: "Muslim 1163",
    kind: WordingKind.hadith,
    grading: "Sahih",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "The most excellent fast after Ramadan is God's month, al-Muharram.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "রমযান মাসের সিয়ামের পর সর্বোত্তম সিয়াম হচ্ছে আল্লাহর মাস মুহার্রামের সিয়াম।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Das beste Fasten nach dem Ramadan ist (das Fasten im) Monat Allahs, al-Muharram.",
        Review.draft,
      ),
      "es": CardMeaning(
        "El mejor ayuno después de Ramadán es el ayuno en el mes de Al-lah Muharram.",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Le meilleur jeûne après le Ramadan est celui du mois d'Allah Al-Muḥarram.",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Puasa yang paling utama selepas Ramadan ialah (puasa pada) bulan Allah, al-Muharram.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "После Рамадана лучшим для поста является месяц Аллаха мухаррам.",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Ramazandan sonra en fazîletli oruç, Allah'ın muharrem ayı orucudur.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "رمضان کے بعد سب سے افضل روزے اللہ کے مہینے محرم کے روزے ہیں۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "15",
    arabic:
        "إِنَّ عِدَّةَ ٱلشُّهُورِ عِندَ ٱللَّهِ ٱثۡنَا عَشَرَ شَهۡرٗا فِي كِتَٰبِ ٱللَّهِ يَوۡمَ خَلَقَ ٱلسَّمَٰوَٰتِ وَٱلۡأَرۡضَ مِنۡهَآ أَرۡبَعَةٌ حُرُمٞۚ ذَٰلِكَ ٱلدِّينُ ٱلۡقَيِّمُۚ فَلَا تَظۡلِمُواْ فِيهِنَّ أَنفُسَكُمۡۚ",
    sourceLineAr: "التوبة: ٣٦",
    sourceLineEn: "At-Tawbah 9:36",
    kind: WordingKind.quran,
    grading: "Quran",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "Indeed, the number of months with Allah is twelve [lunar] months in the register of Allah [from] the day He created the heavens and the earth; of these, four are sacred. That is the correct religion, so do not wrong yourselves during them.",
        Review.quran,
      ),
      "bn": CardMeaning(
        "নিশ্চয় আল্লাহর বিধান ও গননায় মাস বারটি, আসমানসমূহ ও পৃথিবী সৃষ্টির দিন থেকে। তন্মধ্যে চারটি সম্মানিত। এটিই সুপ্রতিষ্ঠিত বিধান; সুতরাং এর মধ্যে তোমরা নিজেদের প্রতি অত্যাচার করো না।",
        Review.quran,
      ),
      "de": CardMeaning(
        "Gewiß, die Anzahl der Monate bei Allah ist zwölf Monate, im Buch Allahs (festgelegt) am Tag, da Er die Himmel und die Erde schuf. Davon sind vier geschützt, Das ist die richtige Religion. So fügt euch selbst in ihnen kein Unrecht zu.",
        Review.quran,
      ),
      "es": CardMeaning(
        "El número de meses, para Alá, es de doce. Fueron inscritos en la Escritura de Alá el día que creó los cielos y la tierra. De ellos, cuatro son sagrados: ésa es la religión verdadera. ¡No seáis injustos con vosotros mismos no respetándolos!",
        Review.quran,
      ),
      "fr": CardMeaning(
        "Le nombre de mois, auprès d'Allah, est de douze [mois], dans la prescription d'Allah, le jour où Il créa les cieux et la terre. Quatre d'entre eux sont sacrés: telle est la religion droite. [Durant ces mois], ne faites pas de tort à vous-mêmes.",
        Review.quran,
      ),
      "ms": CardMeaning(
        "Sesungguhnya bilangan bulan-bulan di sisi (hukum) Allah ialah dua belas bulan, (yang telah ditetapkan) dalam Kitab Allah semasa Ia menciptakan langit dan bumi, di antaranya empat bulan yang dihormati. Ketetapan yang demikian itu ialah ugama yang betul lurus, maka janganlah kamu menganiaya diri kamu dalam bulan-bulan yang dihormati itu (dengan melanggar laranganNya);",
        Review.quran,
      ),
      "ru": CardMeaning(
        "Воистину, число месяцев у Аллаха - двенадцать. Так было записано в Писании в тот день, когда Аллах сотворил небеса и землю. Четыре месяца из них - запретные. Такова правая религия, и посему не поступайте в них несправедливо по отношению к себе.",
        Review.quran,
      ),
      "tr": CardMeaning(
        "Allah'ın gökleri ve yeri yarattığı günkü yazısında, Allah'a göre ayların sayısı onikidir. Bunlardan dördü hürmetli aydır. Bu dosdoğru bir nizamdır. Öyleyse o aylar içinde kendinize yazık etmeyin.",
        Review.quran,
      ),
      "ur": CardMeaning(
        "خدا کے نزدیک مہینے گنتی میں (بارہ ہیں یعنی) اس روز (سے) کہ اس نے آسمانوں اور زمین کو پیدا کیا۔ کتاب خدا میں (برس کے) بارہ مہینے (لکھے ہوئے) ہیں۔ ان میں سے چار مہینے ادب کے ہیں۔ یہی دین (کا) سیدھا راستہ ہے۔ تو ان (مہینوں) میں (قتال ناحق سے) اپنے آپ پر ظلم نہ کرنا۔",
        Review.quran,
      ),
    },
    supporting: CardWording(
      id: "15-support",
      arabic:
          "السَّنَةُ اثْنَا عَشَرَ شَهْرًا، مِنْهَا أَرْبَعَةٌ حُرُمٌ: ثَلَاثٌ مُتَوَالِيَاتٌ: ذُو الْقَعْدَةِ وَذُو الْحِجَّةِ وَالْمُحَرَّمُ، وَرَجَبُ مُضَرَ الَّذِي بَيْنَ جُمَادَى وَشَعْبَانَ",
      sourceLineAr: "متفق عليه",
      sourceLineEn: "al-Bukhari and Muslim",
      kind: WordingKind.hadith,
      quotedPartOf: true,
      grading: "Sahih (agreed upon)",
      meanings: {
        "bn": CardMeaning(
          "বছর বারো মাসের। এর মধ্যে চারটি পবিত্র মাস। তিনটি পরপর—জিলকদ, জিলহজ ও মুহাররম। আর মুদার গোত্রের রজব … যা জুমাদাস সানি ও শাবানের মাঝখানে।",
          Review.draft,
        ),
        "de": CardMeaning(
          "Das Jahr hat zwölf Monate, von denen vier heilig sind. Drei folgen aufeinander – Dhul-Qaʿda, Dhul-Hiddscha und Muharram – und der vierte ist Radschab Mudar … zwischen Dschumada ath-Thaniya und Schaʿban.",
          Review.draft,
        ),
        "es": CardMeaning(
          "El año tiene doce meses, de los cuales cuatro son sagrados. Tres son consecutivos, Dhul Qada, Dhul Hiyya y Muharram, y el cuarto es Rayab de Mudar … que está entre Yumada al-Ajira y Shabán.",
          Review.draft,
        ),
        "fr": CardMeaning(
          "L’année compte douze mois, dont quatre sont sacrés. Trois se suivent, Dhoul-Qa‘da, Dhoul-Hijja et Mouharram, et le quatrième est Rajab de Moudar … qui se situe entre Joumada ath-Thania et Cha‘bane.",
          Review.draft,
        ),
        "ms": CardMeaning(
          "Setahun ada dua belas bulan, empat daripadanya bulan haram. Tiga bulan berturut-turut, iaitu Zulkaedah, Zulhijah dan Muharam, dan yang keempat ialah Rejab Mudhar … antara Jamadilakhir dengan Syaaban.",
          Review.draft,
        ),
        "ru": CardMeaning(
          "В году двенадцать месяцев, четыре из них запретные. Три идут подряд — зуль-када, зуль-хиджа и мухаррам, а четвёртый — раджаб племени мудар … между джумада ас-сания и шаабаном.",
          Review.draft,
        ),
        "tr": CardMeaning(
          "Yıl on iki aydır. Bunların dördü haram aylardır. Üçü peş peşe gelen zilkade, zilhicce ve muharremdir. Dördüncüsü ise cemaziyelahir ile şaban arasındaki Mudar’ın recebidir …",
          Review.draft,
        ),
        "ur": CardMeaning(
          "سال کے بارہ مہینے ہیں جن میں سے چار حرمت والے ہیں۔ تین لگاتار ہیں، ذوالقعدہ، ذوالحجہ اور محرم، اور چوتھا رجبِ مضر ہے … جو جمادی الثانی اور شعبان کے درمیان ہے۔",
          Review.draft,
        ),
        "en": CardMeaning(
          "the year is twelve months, four of which are sacred. Three of them are in succession; Dhul-Qa'da, Dhul-Hijja and Al-Muharram, and (the fourth being) Rajab Mudar … which stands between Jumad (ath-thani) and Sha'ban.",
          Review.draft,
        ),
      },
    ),
  ),
  CardWording(
    id: "16",
    arabic:
        "تُعْرَضُ الْأَعْمَالُ يَوْمَ الِاثْنَيْنِ وَالْخَمِيسِ، فَأُحِبُّ أَنْ يُعْرَضَ عَمَلِي وَأَنَا صَائِمٌ",
    sourceLineAr: "رواه الترمذي ٧٤٧",
    sourceLineEn: "al-Tirmidhi 747",
    kind: WordingKind.hadith,
    grading: "Sahih (al-Albani); hasan gharib (al-Tirmidhi)",
    meanings: {
      "en": CardMeaning(
        "Deeds are presented on Monday and Thursday, and I love that my deeds be presented while I am fasting.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "সোম ও বৃহস্পতিবার বান্দার আমলসমূহ উপস্থাপন করা হয়। আমি পছন্দ করি যে, আমার আমলসমূহ আমার সিয়াম অবস্থায় তুলে ধরা হোক।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Die Taten werden am Montag und am Donnerstag vorgelegt, und ich liebe es, dass meine Taten vorgelegt werden, während ich faste.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Las acciones se muestran el lunes y el jueves, así que me gusta que se muestren mis acciones mientras estoy en ayuno.",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Les œuvres sont présentées le lundi et le jeudi, et j'aime que mes œuvres soient présentées alors que je jeûne.",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Amalan-amalan dibentangkan pada hari Isnin dan Khamis, maka aku suka amalanku dibentangkan ketika aku sedang berpuasa.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Дела людей представляются в понедельник и в четверг, и я хочу, чтобы мои дела представлялись в то время, когда я соблюдаю пост.",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Ameller Pazartesi ve Perşembe günü Allah'a sunulur. Ve ben amelimin oruçlu olduğum zaman arz olunmasını isterim.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "سوموار اور جمعرات کو (اللہ کے ہاں) اعمال پیش کیے جاتے ہیں، لہٰذا مجھے یہ پسند ہے کہ میرا عمل (بارگاہِ الٰہی میں) پیش کیا جائے تو میں روزے سے ہوں۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "16b",
    arabic: "كَانَ النَّبِيُّ ﷺ يَتَحَرَّى صَوْمَ الِاثْنَيْنِ وَالْخَمِيسِ",
    sourceLineAr: "رواه الترمذي ٧٤٥",
    sourceLineEn: "al-Tirmidhi 745",
    kind: WordingKind.hadith,
    grading: "Sahih (al-Albani)",
    meanings: {
      "en": CardMeaning(
        "The Prophet used to try to fast on Mondays and Thursdays.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "নবী ﷺ সোমবার ও বৃহস্পতিবার রোজা রাখার চেষ্টা করতেন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Der Prophet ﷺ bemühte sich, montags und donnerstags zu fasten.",
        Review.draft,
      ),
      "es": CardMeaning(
        "El Profeta ﷺ procuraba ayunar los lunes y los jueves.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Le Prophète ﷺ s’efforçait de jeûner le lundi et le jeudi.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Nabi ﷺ berusaha untuk berpuasa pada setiap hari Isnin dan Khamis.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Пророк ﷺ старался поститься по понедельникам и четвергам.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Peygamber ﷺ pazartesi ve perşembe günleri oruç tutmaya gayret ederdi.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "نبی ﷺ پیر اور جمعرات کو روزہ رکھنے کی کوشش فرمایا کرتے تھے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "17",
    arabic:
        "إِذَا صُمْتَ مِنَ الشَّهْرِ ثَلَاثَةَ أَيَّامٍ، فَصُمْ ثَلَاثَ عَشْرَةَ، وَأَرْبَعَ عَشْرَةَ، وَخَمْسَ عَشْرَةَ",
    sourceLineAr: "رواه الترمذي ٧٦١ والنسائي ٢٤٢٤",
    sourceLineEn: "al-Tirmidhi 761, an-Nasa'i 2424",
    kind: WordingKind.hadith,
    grading: "Hasan (al-Albani, al-Tirmidhi)",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "When you fast three days out of a month, then fast the thirteenth, fourteenth, and fifteenth.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "প্রত্যেক মাসে (নফল) সাওম পালন করলে তেরো, চৌদ্দ ও পনেরো তারিখে পালন করো।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Wenn du im Monat drei Tage fastest, dann faste den dreizehnten, vierzehnten und fünfzehnten.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Si ayunas tres días del mes ayuna los días trece, catorce y quince.",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Lorsque tu jeûnes trois jours dans le mois, jeûne le treize, le quatorze et le quinze !",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Apabila kamu berpuasa tiga hari dalam sebulan, maka berpuasalah pada hari ketiga belas, keempat belas dan kelima belas.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Если будешь поститься по три дня в месяц, то постись в тринадцатый, четырнадцатый и пятнадцатый [дни месяца].",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Her (hicri) ay üç gün oruç tutarsan on üç, on dört ve on beşinde tut.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "اگر تم مہینے کے تین روزے رکھو، تو تیرہ، چودہ اور پندرہ تاریخ کے روزے رکھا کرو۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "17b",
    arabic:
        "صِيَامُ ثَلَاثَةِ أَيَّامٍ مِنْ كُلِّ شَهْرٍ صِيَامُ الدَّهْرِ، وَأَيَّامُ الْبِيضِ صَبِيحَةَ ثَلَاثَ عَشْرَةَ وَأَرْبَعَ عَشْرَةَ وَخَمْسَ عَشْرَةَ",
    sourceLineAr: "رواه النسائي ٢٤٢٠",
    sourceLineEn: "an-Nasa'i 2420",
    kind: WordingKind.hadith,
    grading: "Hasan (al-Albani, Abu Ghudda), sahih (Zubair Ali Zai)",
    meanings: {
      "bn": CardMeaning(
        "প্রতি মাসে তিন দিন রোজা রাখা সারা জীবন রোজা রাখার সমান। আর উজ্জ্বল দিনগুলো হলো তেরো, চৌদ্দ ও পনেরো তারিখ।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Wer jeden Monat drei Tage fastet, fastet gleichsam ein Leben lang. Die weißen Tage sind der dreizehnte, vierzehnte und fünfzehnte Tag.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Ayunar tres días de cada mes equivale a ayunar toda la vida. Los días blancos son el trece, el catorce y el quince.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Jeûner trois jours par mois équivaut à jeûner toute sa vie. Les jours blancs sont le treizième, le quatorzième et le quinzième.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Berpuasa tiga hari setiap bulan umpama berpuasa sepanjang hayat. Hari-hari putih ialah hari ketiga belas, keempat belas dan kelima belas.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Пост в течение трёх дней каждого месяца равносилен посту на протяжении всей жизни. Белые дни — тринадцатое, четырнадцатое и пятнадцатое числа.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Her ay üç gün oruç tutmak ömür boyu oruç tutmak gibidir. Aydınlık günler ayın on üçüncü, on dördüncü ve on beşinci günleridir.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "ہر مہینے تین دن روزے رکھنا عمر بھر روزے رکھنے کے برابر ہے۔ اور ایامِ بیض تیرہ، چودہ اور پندرہ تاریخیں ہیں۔",
        Review.draft,
      ),
      "en": CardMeaning(
        "Fasting three days of each month is fasting for a lifetime, and the shining days of Al-Bid, the thirteenth, fourteenth and fifteenth.",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "17c",
    arabic:
        "أَوْصَانِي خَلِيلِي ﷺ بِثَلَاثٍ: صِيَامِ ثَلَاثَةِ أَيَّامٍ مِنْ كُلِّ شَهْرٍ…",
    sourceLineAr: "رواه البخاري ١٩٨١",
    sourceLineEn: "al-Bukhari 1981",
    kind: WordingKind.hadith,
    quotedPartOf: true,
    grading: "Sahih",
    meanings: {
      "en": CardMeaning(
        "My friend (the Prophet (ﷺ)) advised me to observe three things: (1) to fast three days a month…",
        Review.draft,
      ),
      "bn": CardMeaning(
        "আমার প্রিয় বন্ধু (নবী ﷺ) আমাকে তিনটি বিষয়ে উপদেশ দিয়েছেন। প্রথমটি হলো প্রতি মাসে তিন দিন রোজা রাখা…",
        Review.draft,
      ),
      "de": CardMeaning(
        "Mein vertrauter Freund (der Prophet ﷺ) riet mir zu drei Dingen, als Erstes dazu, jeden Monat drei Tage zu fasten…",
        Review.draft,
      ),
      "es": CardMeaning(
        "Mi amigo íntimo (el Profeta ﷺ) me aconsejó tres cosas, la primera de ellas, ayunar tres días al mes…",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Mon ami intime (le Prophète ﷺ) m’a recommandé trois choses, dont la première est de jeûner trois jours par mois…",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Sahabat karibku (Nabi ﷺ) berpesan kepadaku tentang tiga perkara, yang pertama ialah berpuasa tiga hari setiap bulan…",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Мой близкий друг (Пророк ﷺ) дал мне три наставления. Первое из них — поститься по три дня каждый месяц…",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Dostum (Peygamber ﷺ) bana üç şey tavsiye etti. Birincisi, her ay üç gün oruç tutmak…",
        Review.draft,
      ),
      "ur": CardMeaning(
        "میرے خلیل (نبی ﷺ) نے مجھے تین باتوں کی وصیت فرمائی، پہلی یہ کہ ہر مہینے تین دن روزے رکھوں…",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "18",
    arabic:
        "بَارَكَ اللَّهُ لَكَ، وَبَارَكَ عَلَيْكَ، وَجَمَعَ بَيْنَكُمَا فِي خَيْرٍ",
    sourceLineAr: "رواه أبو داود ٢١٣٠ والترمذي ١٠٩١",
    sourceLineEn: "Abu Dawud 2130, al-Tirmidhi 1091",
    kind: WordingKind.hadith,
    grading: "Sahih (al-Albani); hasan sahih (al-Tirmidhi)",
    meanings: {
      "en": CardMeaning(
        "May Allah bless you, and send blessings upon you, and bring you together in goodness.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "আল্লাহ তোমার জন্য বরকত দিন, তোমার উপর বরকত নাযিল করুন এবং তোমাদের দুজনকে কল্যাণের সাথে একত্রিত রাখুন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Möge Allah dir Segen geben, Segen über dich kommen lassen und euch beide im Guten vereinen.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Que Al-lah te bendiga, haga descender Sus bendiciones sobre ti y os una a ambos en el bien.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Qu'Allah te bénisse, qu'Il répande Sa bénédiction sur toi et qu'Il vous unisse tous deux dans le bien.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Semoga Allah memberkatimu, melimpahkan keberkatan ke atasmu, dan menghimpunkan kamu berdua dalam kebaikan.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Да благословит тебя Аллах, да ниспошлёт Он тебе благодать и да соединит вас обоих во благе!",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah sana bereket versin, üzerine bereketini indirsin ve ikinizi hayır üzere bir araya getirsin.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اللہ تمہیں برکت دے، تم پر برکت نازل فرمائے اور تم دونوں کو خیر کے ساتھ اکٹھا رکھے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "18b",
    arabic:
        "بَارَكَ اللَّهُ لَكُمْ، وَبَارَكَ عَلَيْكُمْ، وَجَمَعَ بَيْنَكُمَا فِي خَيْرٍ",
    sourceLineAr: "رواه ابن ماجه ١٩٠٥",
    sourceLineEn: "Ibn Majah 1905",
    kind: WordingKind.hadith,
    grading: "Sahih (al-Albani, Arna'ut, Zubair Ali Zai)",
    meanings: {
      "bn": CardMeaning(
        "আল্লাহ তোমাদের জন্য বরকত দিন, তোমাদের ওপর বরকত নাযিল করুন এবং তোমাদের দুজনকে কল্যাণের সাথে একত্রিত রাখুন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Möge Allah euch Segen geben, Segen über euch kommen lassen und euch beide im Guten vereinen.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Que Al-lah os bendiga, haga descender Sus bendiciones sobre vosotros y os una a ambos en el bien.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Qu’Allah vous bénisse, qu’Il répande Sa bénédiction sur vous et qu’Il vous unisse tous deux dans le bien.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Semoga Allah memberkati kalian, melimpahkan keberkatan ke atas kalian dan menghimpunkan kamu berdua dalam kebaikan.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Да благословит вас Аллах, да ниспошлёт Он вам благодать и да соединит вас обоих во благе!",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah size bereket versin, üzerinize bereketini indirsin ve ikinizi hayır üzere bir araya getirsin.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اللہ آپ سب کو برکت دے، آپ سب پر برکت نازل فرمائے اور آپ دونوں کو خیر کے ساتھ اکٹھا رکھے۔",
        Review.draft,
      ),
      "en": CardMeaning(
        "May Allah bless you, and send blessings upon you, and bring you together in goodness.",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "19",
    arabic: "جَعَلَهُ اللَّهُ مُبَارَكًا عَلَيْكَ وَعَلَى أُمَّةِ مُحَمَّدٍ ﷺ",
    sourceLineAr: "أثر عن الحسن البصري — الطبراني في الدعاء ٩٤٥",
    sourceLineEn: "Athar of al-Hasan al-Basri — al-Tabarani, al-Du'a 945",
    kind: WordingKind.athar,
    grading: "Athar, hasan chain (Yasir Fathi, with a reservation)",
    meanings: {
      "en": CardMeaning(
        "May Allah make him a blessing for you and for the Ummah of Muhammad ﷺ.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "আল্লাহ তাকে আপনার জন্য এবং মুহাম্মাদ ﷺ-এর উম্মতের জন্য বরকতময় করুন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Möge Allah ihn zum Segen für dich und für die Gemeinschaft Muhammads ﷺ machen.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Que Al-lah lo haga una bendición para ti y para la comunidad de Muhammad ﷺ.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Qu'Allah fasse de lui une bénédiction pour toi et pour la communauté de Muhammad ﷺ.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Semoga Allah menjadikannya keberkatan bagimu dan bagi umat Muhammad ﷺ.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Да сделает его Аллах благословением для тебя и для общины Мухаммада ﷺ!",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah onu senin için ve Muhammed ümmeti için mübarek kılsın.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اللہ اسے آپ کے لیے اور امتِ محمد ﷺ کے لیے بابرکت بنائے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "19b",
    arabic:
        "رَبَّنَا هَبۡ لَنَا مِنۡ أَزۡوَٰجِنَا وَذُرِّيَّٰتِنَا قُرَّةَ أَعۡيُنٖ وَٱجۡعَلۡنَا لِلۡمُتَّقِينَ إِمَامًا",
    sourceLineAr: "الفرقان: ٧٤",
    sourceLineEn: "Al-Furqan 25:74",
    kind: WordingKind.quran,
    quotedPartOf: true,
    grading: "Quran",
    meanings: {
      "en": CardMeaning(
        "Our Lord, grant us from among our wives and offspring comfort to our eyes and make us an example for the righteous.",
        Review.quran,
      ),
      "tr": CardMeaning(
        "Rabbimiz! Bize eşlerimizden ve çocuklarımızdan gözümüzün aydınlığı olacak insanlar ihsan et ve bizi, Allah'a karşı gelmekten sakınanlara önder yap",
        Review.quran,
      ),
      "fr": CardMeaning(
        "Seigneur, donne-nous, en nos épouses et nos descendants, la joie des yeux, et fais de nous un guide pour les pieux",
        Review.quran,
      ),
      "de": CardMeaning(
        "Unser Herr, schenke uns an unseren Gattinnen und unseren Nachkommenschaften Grund zur Freude, und mache uns für die Rechtschaffenen zu einem Vorbild.",
        Review.quran,
      ),
      "es": CardMeaning(
        "¡Señor! ¡Haznos el regalo de que nuestras esposas y descendencia sean nuestra alegría, haz que seamos modelo para los temerosos de Alá!",
        Review.quran,
      ),
      "ur": CardMeaning(
        "اے پروردگار ہم کو ہماری بیویوں کی طرف سے (دل کا چین) اور اولاد کی طرف سے آنکھ کی ٹھنڈک عطا فرما اور ہمیں پرہیزگاروں کا امام بنا",
        Review.quran,
      ),
      "ru": CardMeaning(
        "Господь наш! Даруй нам отраду глаз в наших супругах и потомках и сделай нас образцом для богобоязненных",
        Review.quran,
      ),
      "ms": CardMeaning(
        "Wahai Tuhan kami, berilah kami beroleh dari isteri-isteri dan zuriat keturunan kami: perkara-perkara yang menyukakan hati melihatnya, dan jadikanlah kami imam ikutan bagi orang-orang yang (mahu) bertaqwa.",
        Review.quran,
      ),
      "bn": CardMeaning(
        "হে আমাদের পালনকর্তা, আমাদের স্ত্রীদের পক্ষ থেকে এবং আমাদের সন্তানের পক্ষ থেকে আমাদের জন্যে চোখের শীতলতা দান কর এবং আমাদেরকে মুত্তাকীদের জন্যে আদর্শস্বরূপ কর।",
        Review.quran,
      ),
    },
  ),
  CardWording(
    id: "20",
    arabic: "لَا بَأْسَ، طَهُورٌ إِنْ شَاءَ اللَّهُ",
    sourceLineAr: "رواه البخاري ٥٦٥٦",
    sourceLineEn: "al-Bukhari 5656",
    kind: WordingKind.hadith,
    grading: "Sahih",
    meanings: {
      "en": CardMeaning(
        "No harm, (it will be) purification (from sins) if Allah wills.",
        Review.hadeethEnc,
      ),
      "bn": CardMeaning(
        "কোন ক্ষতি নেই, (গোনাহ থেকে) পবিত্র হবে, ইনশাআল্লাহ।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Kein Grund zur Sorge – (es ist) eine Reinigung, so Allah will.",
        Review.draft,
      ),
      "es": CardMeaning(
        "No hay mal. Es purificación, si Al-lah quiere.",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Pas de mal ! C'est une purification, si Allah le veut.",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Tidak mengapa, (ia) penyuci (dosa), insya-Allah.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Не беда, ведь это лишь очистит тебя, если будет угодно Аллаху!",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Geçmiş olsun, hastalığın günahlarına keffâret olur inşallah.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "فکر کی کوئی بات نہیں، ان شاء اللہ (یہ مرض) گناہوں سے پاک کرنے والا ہو گا۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "20b",
    arabic:
        "اللَّهُمَّ رَبَّ النَّاسِ، أَذْهِبِ الْبَاسَ، اشْفِهِ وَأَنْتَ الشَّافِي، لَا شِفَاءَ إِلَّا شِفَاؤُكَ، شِفَاءً لَا يُغَادِرُ سَقَمًا",
    sourceLineAr: "رواه البخاري ٥٧٤٣",
    sourceLineEn: "al-Bukhari 5743",
    kind: WordingKind.hadith,
    grading: "Sahih",
    meanings: {
      "en": CardMeaning(
        "O Allah, the Lord of the people! Remove the trouble and heal the patient, for You are the Healer. No healing is of any avail but Yours; healing that will leave behind no ailment.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "হে আল্লাহ, মানুষের রব! কষ্ট দূর করে দিন, তাকে আরোগ্য দান করুন, আপনিই আরোগ্যদাতা। আপনার আরোগ্য ছাড়া কোনো আরোগ্য নেই—এমন আরোগ্য যা কোনো রোগ অবশিষ্ট রাখে না।",
        Review.draft,
      ),
      "de": CardMeaning(
        "O Allah, Herr der Menschen, nimm das Leid hinweg und heile ihn, denn Du bist der Heilende. Es gibt keine Heilung außer Deiner Heilung, eine Heilung, die keine Krankheit zurücklässt.",
        Review.draft,
      ),
      "es": CardMeaning(
        "¡Oh Al-lah, Señor de los hombres! Aleja el mal y cúrale, pues Tú eres el que cura. No hay curación sino la Tuya, una curación que no deje rastro de enfermedad.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Ô Allah, Seigneur des hommes, dissipe le mal et guéris-le, car c’est Toi qui guéris. Il n’y a de guérison que la Tienne, une guérison qui ne laisse aucune maladie.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Ya Allah, Tuhan sekalian manusia, hilangkanlah penyakit ini dan sembuhkanlah dia, Engkaulah Yang Maha Menyembuhkan. Tiada kesembuhan melainkan kesembuhan-Mu, kesembuhan yang tidak meninggalkan sebarang penyakit.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "О Аллах, Господь людей, устрани недуг и исцели его, ведь Ты — Исцеляющий. Нет исцеления, кроме Твоего исцеления, — такого исцеления, которое не оставляет болезни.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah’ım! Ey insanların Rabbi! Sıkıntıyı gider, ona şifa ver; şifa veren Sensin. Senin şifandan başka şifa yoktur. Hiçbir hastalık bırakmayan bir şifa ver.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اے اللہ! لوگوں کے رب! تکلیف دور کر دے اور اسے شفا دے، تو ہی شفا دینے والا ہے۔ تیری شفا کے سوا کوئی شفا نہیں، ایسی شفا جو کوئی بیماری نہ چھوڑے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "21",
    arabic:
        "إِنَّ لِلَّهِ مَا أَخَذَ، وَلَهُ مَا أَعْطَى، وَكُلٌّ عِنْدَهُ بِأَجَلٍ مُسَمًّى",
    sourceLineAr: "متفق عليه",
    sourceLineEn: "al-Bukhari and Muslim",
    kind: WordingKind.hadith,
    grading: "Sahih",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "Whatever Allah takes is for Him and whatever He gives, is for Him, and everything with Him has a limited fixed term.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "নিশ্চয় আল্লাহ যা নিয়েছেন ও যা দিয়েছেন সব তারই। তাঁর নিকট সকল কিছুরই একটি নির্দিষ্ট সময় আছে।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Wahrlich, Allah gehört, was Er genommen hat, und Ihm gehört, was Er gegeben hat, und alles hat bei Ihm eine festgesetzte Frist.",
        Review.draft,
      ),
      "es": CardMeaning(
        "A Al-lah pertenece todo aquello que toma y todo aquello que da, y para todo ha decretado un plazo definido.",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Certes à Allah appartient ce qu'Il a repris et c'est à Lui aussi qu'appartient ce qu'Il a donné, et chaque chose pour Lui a un terme fixé à l'avance.",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Sesungguhnya milik Allah apa yang Dia ambil, dan milik-Nya apa yang Dia beri, dan setiap sesuatu di sisi-Nya mempunyai ajal yang telah ditentukan.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Поистине, Аллаху принадлежит то, что Он забрал, и то, что Он даровал, и для всего определил Он свой срок.",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Aldığı şey Allah'ındır. Verdiği de Allah'ındır. Herşey onun yanında belli bir ecele (vakte) kadardır.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "جو اللہ نے لے لیا، وہ اسی کا تھا اور جو اس نے دیا تھا، وہ بھی اسی کا تھا اور ہر چیز کا اس کے پاس ایک وقت مقرر ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "21b",
    arabic:
        "إِنَّ لِلَّهِ مَا أَخَذَ، وَلَهُ مَا أَعْطَى، وَكُلٌّ عِنْدَهُ بِأَجَلٍ مُسَمًّى\nفَلْتَصْبِرْ وَلْتَحْتَسِبْ",
    sourceLineAr: "متفق عليه",
    sourceLineEn: "al-Bukhari and Muslim",
    kind: WordingKind.hadith,
    grading: "Sahih (agreed upon)",
    meanings: {
      "en": CardMeaning(
        "Whatever Allah takes is for Him and whatever He gives, is for Him, and everything with Him has a limited fixed term (in this world) and so she should be patient and hope for Allah's reward.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "নিশ্চয় আল্লাহ যা নিয়েছেন ও যা দিয়েছেন সব তারই। তাঁর নিকট সকল কিছুরই একটি নির্দিষ্ট সময় আছে। তাই তিনি যেন ধৈর্য ধরেন এবং আল্লাহর কাছে প্রতিদানের আশা রাখেন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Wahrlich, Allah gehört, was Er genommen hat, und Ihm gehört, was Er gegeben hat, und alles hat bei Ihm eine festgesetzte Frist. So soll sie sich gedulden und auf Allahs Lohn hoffen.",
        Review.draft,
      ),
      "es": CardMeaning(
        "A Al-lah pertenece todo aquello que toma y todo aquello que da, y para todo ha decretado un plazo definido. Que ella tenga, pues, paciencia y espere la recompensa de Al-lah.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Certes à Allah appartient ce qu'Il a repris et c'est à Lui aussi qu'appartient ce qu'Il a donné, et chaque chose pour Lui a un terme fixé à l'avance. Qu’elle fasse donc preuve de patience et espère la récompense d’Allah.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Sesungguhnya milik Allah apa yang Dia ambil, dan milik-Nya apa yang Dia beri, dan setiap sesuatu di sisi-Nya mempunyai ajal yang telah ditentukan. Maka hendaklah dia bersabar dan mengharapkan ganjaran daripada Allah.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Поистине, Аллаху принадлежит то, что Он забрал, и то, что Он даровал, и для всего определил Он свой срок. Пусть же она проявляет терпение и надеется на награду Аллаха.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Aldığı şey Allah'ındır. Verdiği de Allah'ındır. Herşey onun yanında belli bir ecele (vakte) kadardır. Öyleyse o sabretsin ve mükâfatını Allah’tan umsun.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "جو اللہ نے لے لیا، وہ اسی کا تھا اور جو اس نے دیا تھا، وہ بھی اسی کا تھا اور ہر چیز کا اس کے پاس ایک وقت مقرر ہے۔ لہٰذا وہ صبر کریں اور اللہ سے اجر کی امید رکھیں۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "22",
    arabic:
        "أَسْتَوْدِعُ اللَّهَ دِينَكَ، وَأَمَانَتَكَ، وَخَوَاتِيمَ عَمَلِكَ",
    sourceLineAr: "رواه أبو داود ٢٦٠٠ والترمذي ٣٤٤٣",
    sourceLineEn: "Abu Dawud 2600, al-Tirmidhi 3443",
    kind: WordingKind.hadith,
    grading: "Sahih (al-Albani); hasan sahih gharib (al-Tirmidhi)",
    meanings: {
      "en": CardMeaning(
        "I entrust to Allah your religion, and your trusts, and the last of your deeds.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "তোমার দীন, তোমার সততা এবং তোমার কাজের পরিণাম আল্লাহকে সঁপে দিলাম।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Ich vertraue Allah deine Religion, das dir Anvertraute und den Abschluss deiner Taten an.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Que Al-lah preserve tu religión, tus asuntos y tus obras finales.",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Je confie à Allah ta religion, le dépôt dont tu es chargé ainsi que tes œuvres finales.",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Aku menitipkan kepada Allah agamamu, amanahmu dan penghujung amalanmu.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Вверяю Аллаху твою религию, и доверенное тебе и исход твоего дела!",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Dinini ve emanetlerini koruması ve amellerini hayırla sonuçlandırması için seni Allah'a emanet ediyorum.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "میں تیرا دین، تیری امانت اور تیری زندگی کے آخری اعمال کو اللہ کے سپرد کرتا ہوں۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "22b",
    arabic: "أَسْتَوْدِعُكَ اللَّهَ الَّذِي لَا تَضِيعُ وَدَائِعُهُ",
    sourceLineAr: "رواه ابن ماجه ٢٨٢٥",
    sourceLineEn: "Ibn Majah 2825",
    kind: WordingKind.hadith,
    grading: "Sahih (al-Albani, Zubair Ali Zai), sahih li-ghayrihi (Arna'ut)",
    meanings: {
      "bn": CardMeaning(
        "আমি তোমাকে আল্লাহর হেফাজতে সঁপে দিচ্ছি, যাঁর কাছে রাখা আমানত কখনো হারায় না।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Ich vertraue dich Allah an, bei dem nichts verloren geht, was Ihm anvertraut wird.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Te encomiendo al cuidado de Al-lah, que nunca deja que se pierda lo que se Le confía.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Je te confie à la garde d’Allah, auprès de qui rien de ce qui Lui est confié ne se perd.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Aku menyerahkanmu dalam jagaan Allah, yang tidak pernah mensia-siakan apa yang diamanahkan kepada-Nya.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Я вверяю тебя Аллаху, у Которого никогда не пропадает то, что Ему доверено.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Seni, kendisine emanet edilen hiçbir şeyi zayi etmeyen Allah’a emanet ediyorum.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "میں تمہیں اس اللہ کی امان میں دیتا ہوں جس کے سپرد کی گئی امانت کبھی ضائع نہیں ہوتی۔",
        Review.draft,
      ),
      "en": CardMeaning(
        "I commend you to Allah's keeping, Whose trust is never lost.",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "23",
    arabic: "تَسَحَّرُوا فَإِنَّ فِي السَّحُورِ بَرَكَةً",
    sourceLineAr: "متفق عليه",
    sourceLineEn: "al-Bukhari and Muslim",
    kind: WordingKind.hadith,
    grading: "Sahih (agreed upon)",
    meanings: {
      "en": CardMeaning(
        "Take Suhur as there is a blessing in it.",
        Review.draft,
      ),
      "bn": CardMeaning("সাহরি খাও, কেননা সাহরিতে বরকত রয়েছে।", Review.draft),
      "de": CardMeaning(
        "Nehmt das Sahur ein, denn im Sahur liegt Segen.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Tomad el suhur, pues en el suhur hay bendición.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Prenez le repas de l’aube (le suhour), car il y a de la bénédiction dans le suhour.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Bersahurlah kamu, kerana pada sahur itu ada keberkatan.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Ешьте сухур, ведь в сухуре — благодать.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Sahur yapın, çünkü sahurda bereket vardır.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "سحری کھایا کرو، کیونکہ سحری میں برکت ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "24",
    arabic:
        "مَنْ فَطَّرَ صَائِمًا كَانَ لَهُ مِثْلُ أَجْرِهِ، غَيْرَ أَنَّهُ لَا يَنْقُصُ مِنْ أَجْرِ الصَّائِمِ شَيْئًا",
    sourceLineAr: "رواه الترمذي ٨٠٧",
    sourceLineEn: "al-Tirmidhi 807",
    kind: WordingKind.hadith,
    grading: "Sahih (Darussalam); hasan sahih (al-Tirmidhi)",
    meanings: {
      "en": CardMeaning(
        "Whoever provides the food for a fasting person to break his fast with, then for him is the same reward as his (the fasting person's), without anything being diminished from the reward of the fasting person.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "যে ব্যক্তি কোনো রোজাদারকে ইফতার করায়, সে রোজাদারের সমপরিমাণ সওয়াব পাবে, অথচ রোজাদারের সওয়াব থেকে কিছুই কমানো হবে না।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Wer einem Fastenden zum Fastenbrechen zu essen gibt, erhält den gleichen Lohn wie er, ohne dass vom Lohn des Fastenden irgendetwas gemindert wird.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Quien da de comer a un ayunante para romper su ayuno obtiene una recompensa igual a la suya, sin que se reduzca en nada la recompensa del ayunante.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Celui qui donne à un jeûneur de quoi rompre son jeûne obtient une récompense semblable à la sienne, sans que la récompense du jeûneur en soit diminuée en rien.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Sesiapa yang memberi makan untuk berbuka kepada orang yang berpuasa, dia mendapat pahala seperti pahalanya, tanpa dikurangkan sedikit pun daripada pahala orang yang berpuasa itu.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Тому, кто накормит постящегося для разговения, достанется такая же награда, как и ему, и награда постящегося нисколько не уменьшится.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Kim bir oruçluya iftar ettirirse, oruçlunun sevabından hiçbir şey eksilmeksizin onun sevabı kadar sevap kazanır.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "جس نے کسی روزہ دار کو افطار کرایا اسے بھی روزہ دار جیسا ثواب ملے گا، اور روزہ دار کے ثواب میں کوئی کمی نہیں ہوگی۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "25",
    arabic:
        "أَفْطَرَ عِنْدَكُمُ الصَّائِمُونَ، وَأَكَلَ طَعَامَكُمُ الْأَبْرَارُ، وَصَلَّتْ عَلَيْكُمُ الْمَلَائِكَةُ",
    sourceLineAr: "رواه أبو داود ٣٨٥٤",
    sourceLineEn: "Abu Dawud 3854",
    kind: WordingKind.hadith,
    grading: "Sahih (al-Albani)",
    meanings: {
      "en": CardMeaning(
        "May the fasting (men) break their fast with you, and the pious eat your food, and the angels pray for blessing on you.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "তোমাদের কাছে রোজাদাররা ইফতার করুক, নেককাররা তোমাদের খাবার খাক এবং ফেরেশতারা তোমাদের জন্য রহমতের দোয়া করুক।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Mögen Fastende bei euch ihr Fasten brechen, die Frommen eure Speise essen und die Engel für euch um Segen bitten.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Que los ayunantes rompan su ayuno en vuestra casa, que los piadosos coman vuestra comida y que los ángeles pidan bendiciones por vosotros.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Que des jeûneurs rompent leur jeûne chez vous, que les pieux mangent votre nourriture et que les anges prient pour vous.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Semoga orang-orang yang berpuasa berbuka di sisi kamu, orang-orang yang baik memakan makanan kamu, dan para malaikat mendoakan kamu.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Пусть у вас разговляются постящиеся, пусть вашу пищу едят благочестивые и пусть ангелы молятся за вас.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Yanınızda oruçlular iftar etsin, yemeğinizi iyiler yesin ve melekler size dua etsin.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "تمہارے یہاں روزہ دار افطار کریں، نیک لوگ تمہارا کھانا کھائیں اور فرشتے تمہارے لیے رحمت کی دعا کریں۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "26",
    arabic: "أَيَّامُ التَّشْرِيقِ أَيَّامُ أَكْلٍ وَشُرْبٍ وَذِكْرٍ لِلَّهِ",
    sourceLineAr: "رواه مسلم ١١٤١",
    sourceLineEn: "Muslim 1141",
    kind: WordingKind.hadith,
    grading: "Sahih",
    meanings: {
      "en": CardMeaning(
        "The days of Tashriq are the days of eating and drinking, and remembrance of Allah.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "তাশরিকের দিনগুলো হলো খাওয়া, পান করা ও আল্লাহর জিকিরের দিন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Die Tage von Taschriq sind Tage des Essens, des Trinkens und des Gedenkens Allahs.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Los días de Tashriq son días de comer, beber y recordar a Al-lah.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Les jours de Tachriq sont des jours où l’on mange, où l’on boit et où l’on invoque Allah.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Hari-hari Tasyriq ialah hari-hari makan, minum dan berzikir kepada Allah.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Дни ташрика — это дни еды, питья и поминания Аллаха.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Teşrik günleri yeme, içme ve Allah’ı anma günleridir.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "ایامِ تشریق کھانے پینے اور اللہ کے ذکر کے دن ہیں۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "27",
    arabic:
        "الْعُمْرَةُ إِلَى الْعُمْرَةِ كَفَّارَةٌ لِمَا بَيْنَهُمَا، وَالْحَجُّ الْمَبْرُورُ لَيْسَ لَهُ جَزَاءٌ إِلَّا الْجَنَّةُ",
    sourceLineAr: "متفق عليه",
    sourceLineEn: "al-Bukhari and Muslim",
    kind: WordingKind.hadith,
    grading: "Sahih (agreed upon)",
    meanings: {
      "en": CardMeaning(
        "(The performance of) 'Umra is an expiation for the sins committed (between it and the previous one). And the reward of Hajj Mabrur (the one accepted by Allah) is nothing except Paradise.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "এক উমরা থেকে আরেক উমরা—এ দুইয়ের মধ্যবর্তী গুনাহের কাফফারা; আর মাবরুর হজের প্রতিদান জান্নাত ছাড়া আর কিছু নয়।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Eine ʿUmra bis zur nächsten ist eine Sühne für das, was dazwischen liegt, und für eine angenommene Hadsch gibt es keinen anderen Lohn als das Paradies.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Una ʿumra hasta la siguiente expía lo que hay entre ambas, y la peregrinación aceptada no tiene otra recompensa que el Paraíso.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Une ‘omra jusqu’à la suivante expie ce qui est entre elles, et le pèlerinage agréé n’a d’autre récompense que le Paradis.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Satu umrah ke umrah berikutnya menjadi penghapus dosa antara keduanya, dan haji mabrur tiada balasan baginya melainkan syurga.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Умра до следующей умры искупает то, что было между ними, а за принятый хадж нет иной награды, кроме Рая.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Bir umre, diğer umreye kadar aradaki günahlara kefarettir. Mebrur haccın karşılığı ise ancak cennettir.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "ایک عمرہ دوسرے عمرے تک کے درمیانی گناہوں کا کفارہ ہے، اور حجِ مبرور کا بدلہ جنت ہی ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "28",
    arabic:
        "مَنْ صَامَ رَمَضَانَ ثُمَّ أَتْبَعَهُ سِتًّا مِنْ شَوَّالٍ كَانَ كَصِيَامِ الدَّهْرِ",
    sourceLineAr: "رواه مسلم ١١٦٤",
    sourceLineEn: "Muslim 1164",
    kind: WordingKind.hadith,
    grading: "Sahih",
    meanings: {
      "en": CardMeaning(
        "He who observed the fast of Ramadan and then followed it with six (fasts) of Shawwal, it would be as if he fasted perpetually.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "যে ব্যক্তি রমজানের রোজা রাখল, তারপর শাওয়ালের ছয়টি রোজা রাখল, সে যেন সারা জীবন রোজা রাখল।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Wer im Ramadan fastet und danach sechs Tage im Schawwal folgen lässt, ist wie einer, der immerwährend fastet.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Quien ayuna Ramadán y luego le sigue con seis días de Shawwal, es como quien ayuna perpetuamente.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Celui qui jeûne le Ramadan puis le fait suivre de six jours de Chawwal, c’est comme s’il avait jeûné toute sa vie.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Sesiapa yang berpuasa Ramadan kemudian mengiringinya dengan enam hari puasa Syawal, maka ia seperti berpuasa sepanjang masa.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Кто постился в рамадан, а затем добавил к нему шесть дней шавваля, тот словно постился постоянно.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Kim Ramazan orucunu tutar, ardından ona Şevval’den altı gün eklerse, ömür boyu oruç tutmuş gibi olur.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "جس نے رمضان کے روزے رکھے، پھر اس کے بعد شوال کے چھ روزے رکھے، تو یہ ہمیشہ روزہ رکھنے کی طرح ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "29",
    arabic: "وَمَا رَأَيْتُهُ أَكْثَرَ صِيَامًا مِنْهُ فِي شَعْبَانَ",
    sourceLineAr: "رواه البخاري ١٩٦٩",
    sourceLineEn: "al-Bukhari 1969",
    kind: WordingKind.hadith,
    grading: "Sahih",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "('Aisha said:) I did not see him (ﷺ) fasting in any month more than in the month of Sha'ban.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "(আয়েশা রা. বলেন:) আমি তাঁকে ﷺ শাবান মাসের চেয়ে বেশি রোজা অন্য কোনো মাসে রাখতে দেখিনি।",
        Review.draft,
      ),
      "de": CardMeaning(
        "(ʿAischa sagte:) Ich sah ihn ﷺ in keinem Monat mehr fasten als im Schaʿban.",
        Review.draft,
      ),
      "es": CardMeaning(
        "(Dijo ʿAisha:) No le vi ﷺ ayunar en ningún mes más que en Shaʿbán.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "(‘Aïcha a dit :) Je ne l’ai ﷺ vu jeûner en aucun mois davantage qu’en Cha‘bane.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "(Aisyah berkata:) Aku tidak pernah melihat baginda ﷺ lebih banyak berpuasa dalam mana-mana bulan berbanding bulan Syaaban.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "(Аиша сказала:) Я не видела, чтобы он ﷺ постился в каком-либо месяце больше, чем в шаабане.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "(Âişe dedi ki:) Onu ﷺ hiçbir ayda Şaban’dan daha çok oruç tutarken görmedim.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "(عائشہ رضی اللہ عنہا فرماتی ہیں:) میں نے آپ ﷺ کو شعبان سے زیادہ کسی مہینے میں روزے رکھتے نہیں دیکھا۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "30",
    arabic:
        "يَنْزِلُ رَبُّنَا تَبَارَكَ وَتَعَالَى كُلَّ لَيْلَةٍ إِلَى السَّمَاءِ الدُّنْيَا حِينَ يَبْقَى ثُلُثُ اللَّيْلِ الْآخِرُ، يَقُولُ: مَنْ يَدْعُونِي فَأَسْتَجِيبَ لَهُ",
    sourceLineAr: "رواه البخاري ١١٤٥",
    sourceLineEn: "al-Bukhari 1145",
    kind: WordingKind.hadith,
    grading: "Sahih (agreed upon)",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "Our Lord, the Blessed, the Superior, comes every night down on the nearest Heaven to us when the last third of the night remains, saying: \"Is there anyone to invoke Me, so that I may respond to invocation?\"",
        Review.draft,
      ),
      "bn": CardMeaning(
        "আমাদের মহান রব প্রতি রাতে, যখন রাতের শেষ তৃতীয়াংশ বাকি থাকে, দুনিয়ার আকাশে নেমে আসেন এবং বলেন: কে আমাকে ডাকবে, আমি তার ডাকে সাড়া দেব?",
        Review.draft,
      ),
      "de": CardMeaning(
        "Unser Herr, gesegnet und erhaben ist Er, steigt jede Nacht zum untersten Himmel herab, wenn das letzte Drittel der Nacht verbleibt, und sagt: „Wer ruft Mich an, damit Ich ihm antworte?“",
        Review.draft,
      ),
      "es": CardMeaning(
        "Nuestro Señor, Bendito y Exaltado sea, desciende cada noche al cielo más cercano cuando queda el último tercio de la noche, y dice: «¿Quién Me invoca para que le responda?»",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Notre Seigneur, béni et exalté soit-Il, descend chaque nuit vers le ciel le plus proche lorsqu’il reste le dernier tiers de la nuit, et dit : « Qui M’invoque, que Je l’exauce ? »",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Tuhan kita Yang Maha Berkat lagi Maha Tinggi turun setiap malam ke langit dunia ketika tinggal sepertiga malam yang terakhir, lalu berfirman: \"Siapakah yang berdoa kepada-Ku, nescaya Aku perkenankan baginya?\"",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Наш Господь, Благословен Он и Всевышний, каждую ночь, когда остаётся последняя треть ночи, нисходит к ближнему небу и говорит: «Кто взывает ко Мне, чтобы Я ответил ему?»",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Rabbimiz Tebâreke ve Teâlâ her gece, gecenin son üçte biri kaldığında dünya semasına iner ve şöyle buyurur: “Bana dua eden yok mu, duasına icabet edeyim?”",
        Review.draft,
      ),
      "ur": CardMeaning(
        "ہمارا رب تبارک و تعالیٰ ہر رات، جب رات کا آخری تہائی حصہ باقی رہ جاتا ہے، آسمانِ دنیا پر نزول فرماتا ہے اور فرماتا ہے: کون ہے جو مجھ سے دعا کرے کہ میں اس کی دعا قبول کروں؟",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "31",
    arabic: "آيِبُونَ تَائِبُونَ عَابِدُونَ لِرَبِّنَا حَامِدُونَ",
    sourceLineAr: "رواه مسلم ١٣٤٢",
    sourceLineEn: "Muslim 1342",
    kind: WordingKind.hadith,
    grading: "Sahih",
    meanings: {
      "en": CardMeaning(
        "We are returning, repentant, worshipping our Lord and praising Him.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "আমরা প্রত্যাবর্তনকারী, তওবাকারী, ইবাদতকারী এবং আমাদের রবের প্রশংসাকারী।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Wir kehren zurück, bereuend, dienend und unseren Herrn lobpreisend.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Regresamos arrepentidos, adorando a nuestro Señor y alabándole.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Nous revenons, repentants, adorant notre Seigneur et Le louant.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Kami kembali, bertaubat, beribadah dan memuji Tuhan kami.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Мы возвращаемся, каемся, поклоняемся и восхваляем нашего Господа.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Dönüyoruz, tövbe ediyoruz, ibadet ediyoruz ve Rabbimize hamdediyoruz.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "ہم لوٹنے والے، توبہ کرنے والے، عبادت کرنے والے اور اپنے رب کی حمد کرنے والے ہیں۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "32",
    arabic:
        "وَقُل رَّبِّ أَنزِلۡنِي مُنزَلٗا مُّبَارَكٗا وَأَنتَ خَيۡرُ ٱلۡمُنزِلِينَ",
    sourceLineAr: "المؤمنون: ٢٩",
    sourceLineEn: "Al-Mu'minun 23:29",
    kind: WordingKind.quran,
    grading: "Quran",
    meanings: {
      "en": CardMeaning(
        "And say, 'My Lord, let me land at a blessed landing place, and You are the best to accommodate [us].'",
        Review.quran,
      ),
      "bn": CardMeaning(
        "আরও বলঃ পালনকর্তা, আমাকে কল্যাণকর ভাবে নামিয়ে দাও, তুমি শ্রেষ্ঠ অবতারণকারী।",
        Review.quran,
      ),
      "de": CardMeaning(
        "Und sag: \"Mein Herr, gewähre mir einen gesegneten Abstieg, denn Du bist der Beste derjenigen, die Abstieg gewähren.\"",
        Review.quran,
      ),
      "es": CardMeaning(
        "Y di: '¡Señor! ¡Haz que desembarque en un lugar bendito! Tú eres Quien mejor puede hacerlo'",
        Review.quran,
      ),
      "fr": CardMeaning(
        "Et dis: «Seigneur, fais-moi débarquer d'un débarquement béni. Tu es Celui qui procure le meilleur débarquement».",
        Review.quran,
      ),
      "ms": CardMeaning(
        "Dan berdoalah dengan berkata: \"Wahai Tuhanku, turunkanlah daku di tempat turun yang berkat, dan Engkau adalah sebaik-baik Pemberi tempat\"",
        Review.quran,
      ),
      "ru": CardMeaning(
        "Скажи также: «Господи! Приведи меня к благословенному месту, ведь Ты - Наилучший из расселяющих».",
        Review.quran,
      ),
      "tr": CardMeaning(
        "\"Rabbim! Beni mübarek bir yere indir. Sen indirenlerin en iyisisin\" de.",
        Review.quran,
      ),
      "ur": CardMeaning(
        "اور (یہ بھی) دعا کرنا کہ اے پروردگار ہم کو مبارک جگہ اُتاریو اور تو سب سے بہتر اُتارنے والا ہے",
        Review.quran,
      ),
    },
  ),
  CardWording(
    id: "33",
    arabic: "رَبِّ ٱشۡرَحۡ لِي صَدۡرِي\u00a0٢٥   وَيَسِّرۡ لِيٓ أَمۡرِي\u00a0٢٦",
    sourceLineAr: "طه: ٢٥–٢٦",
    sourceLineEn: "Ta-Ha 20:25–26",
    kind: WordingKind.quran,
    grading: "Quran",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "My Lord, expand for me my breast [with assurance] / And ease for me my task",
        Review.quran,
      ),
      "bn": CardMeaning(
        "হে আমার পালনকর্তা আমার বক্ষ প্রশস্ত করে দিন। এবং আমার কাজ সহজ করে দিন।",
        Review.quran,
      ),
      "de": CardMeaning(
        "Mein Herr, weite mir meine Brust, und mache mir meine Angelegenheit leicht.",
        Review.quran,
      ),
      "es": CardMeaning(
        "¡Señor! ¡Infúndeme ánimo! ¡Facilítame la tarea!",
        Review.quran,
      ),
      "fr": CardMeaning(
        "Seigneur, ouvre-moi ma poitrine, et facilite ma mission,",
        Review.quran,
      ),
      "ms": CardMeaning(
        "Wahai Tuhanku, lapangkanlah bagiku, dadaku; Dan mudahkanlah bagiku, tugasku;",
        Review.quran,
      ),
      "ru": CardMeaning(
        "Господи! Раскрой для меня мою грудь! Облегчи мою миссию!",
        Review.quran,
      ),
      "tr": CardMeaning(
        "Rabbim! Göğsümü genişlet, işimi kolaylaştır",
        Review.quran,
      ),
      "ur": CardMeaning(
        "میرے پروردگار (اس کام کے لئے) میرا سینہ کھول دے اور میرا کام آسان کردے",
        Review.quran,
      ),
    },
  ),
  CardWording(
    id: "34",
    arabic: "أَمَا عَلِمْتَ أَنَّ الْإِسْلَامَ يَهْدِمُ مَا كَانَ قَبْلَهُ",
    sourceLineAr: "رواه مسلم ١٢١",
    sourceLineEn: "Muslim 121",
    kind: WordingKind.hadith,
    grading: "Sahih",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "Are you not aware of the fact that Islam wipes out all the previous (misdeeds)?",
        Review.draft,
      ),
      "bn": CardMeaning(
        "তুমি কি জানো না, ইসলাম তার পূর্বের সবকিছু মুছে দেয়?",
        Review.draft,
      ),
      "de": CardMeaning(
        "Weißt du nicht, dass der Islam alles auslöscht, was vor ihm war?",
        Review.draft,
      ),
      "es": CardMeaning(
        "¿Acaso no sabes que el Islam borra todo lo que hubo antes de él?",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Ne sais-tu pas que l’islam efface ce qui l’a précédé ?",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Tidakkah engkau tahu bahawa Islam menghapuskan apa yang sebelumnya?",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Разве ты не знаешь, что ислам стирает то, что было до него?",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Bilmez misin ki İslam, kendisinden önceki her şeyi siler?",
        Review.draft,
      ),
      "ur": CardMeaning(
        "کیا تمہیں معلوم نہیں کہ اسلام اپنے سے پہلے کے سب (گناہوں) کو مٹا دیتا ہے؟",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "35",
    arabic: "لَئِن شَكَرۡتُمۡ لَأَزِيدَنَّكُمۡۖ",
    sourceLineAr: "إبراهيم: ٧",
    sourceLineEn: "Ibrahim 14:7",
    kind: WordingKind.quran,
    grading: "Quran",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "If you are grateful, I will surely increase you [in favor]",
        Review.quran,
      ),
      "bn": CardMeaning(
        "যদি কৃতজ্ঞতা স্বীকার কর, তবে তোমাদেরকে আরও দেব",
        Review.quran,
      ),
      "de": CardMeaning(
        "Wenn ihr dankbar seid, werde Ich euch ganz gewiß noch mehr (Gunst) erweisen.",
        Review.quran,
      ),
      "es": CardMeaning("Si sois agradecidos, os daré más.", Review.quran),
      "fr": CardMeaning(
        "Si vous êtes reconnaissants, très certainement J'augmenterai [Mes bienfaits] pour vous.",
        Review.quran,
      ),
      "ms": CardMeaning(
        "Demi sesungguhnya! Jika kamu bersyukur nescaya Aku akan tambahi nikmatKu kepada kamu",
        Review.quran,
      ),
      "ru": CardMeaning(
        "Если вы будете благодарны, то Я одарю вас еще большим.",
        Review.quran,
      ),
      "tr": CardMeaning(
        "Şükrederseniz and olsun ki, size karşılığını artıracağım",
        Review.quran,
      ),
      "ur": CardMeaning(
        "اگر شکر کرو گے تو میں تمہیں زیادہ دوں گا",
        Review.quran,
      ),
    },
  ),
  CardWording(
    id: "36",
    arabic:
        "مَنْ صُنِعَ إِلَيْهِ مَعْرُوفٌ فَقَالَ لِفَاعِلِهِ: جَزَاكَ اللَّهُ خَيْرًا، فَقَدْ أَبْلَغَ فِي الثَّنَاءِ",
    sourceLineAr: "رواه الترمذي ٢٠٣٥",
    sourceLineEn: "al-Tirmidhi 2035",
    kind: WordingKind.hadith,
    grading: "Hasan (Darussalam)",
    meanings: {
      "en": CardMeaning(
        "Whoever some good was done to him, and he says: 'May Allah reward you in goodness' then he has done the most that he can of praise.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "যার প্রতি কোনো উপকার করা হলো আর সে উপকারকারীকে বলল, ‘জাযাকাল্লাহু খাইরান’ (আল্লাহ তোমাকে উত্তম প্রতিদান দিন), সে প্রশংসার চূড়ান্ত করল।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Wem etwas Gutes getan wird und wer dann zu dem, der es getan hat, sagt: „Möge Allah dich mit Gutem belohnen“, der hat das Äußerste an Lob erreicht.",
        Review.draft,
      ),
      "es": CardMeaning(
        "A quien se le hace un favor y dice a quien se lo hizo: «Que Al-lah te recompense con el bien», habrá llegado al máximo en el elogio.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Celui à qui l’on fait un bien et qui dit à son auteur : « Qu’Allah te récompense par le bien », a atteint le summum de l’éloge.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Sesiapa yang diberikan kebaikan kepadanya lalu dia berkata kepada pelakunya: \"Jazakallahu khairan (semoga Allah membalasmu dengan kebaikan)\", maka dia telah memuji dengan sempurna.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Тот, кому сделали добро и кто сказал сделавшему: «Да воздаст тебе Аллах благом!», тот воздал ему наилучшую похвалу.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Kendisine bir iyilik yapılan kimse, iyiliği yapana “Allah seni hayırla mükâfatlandırsın” derse, övgüde son noktaya ulaşmış olur.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "جس کے ساتھ کوئی بھلائی کی گئی اور اس نے بھلائی کرنے والے سے کہا: ”جزاک اللہ خیراً“ (اللہ تمہیں بہترین بدلہ دے)، تو اس نے تعریف کا پورا حق ادا کر دیا۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "37",
    arabic: "إِذَا أَحَبَّ الرَّجُلُ أَخَاهُ فَلْيُخْبِرْهُ أَنَّهُ يُحِبُّهُ",
    sourceLineAr: "رواه أبو داود ٥١٢٤",
    sourceLineEn: "Abu Dawud 5124",
    kind: WordingKind.hadith,
    grading: "Sahih (al-Albani)",
    meanings: {
      "en": CardMeaning(
        "When a man loves his brother, he should tell him that he loves him.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "কেউ যখন তার ভাইকে ভালোবাসে, তখন সে যেন তাকে জানিয়ে দেয় যে সে তাকে ভালোবাসে।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Wenn ein Mann seinen Bruder liebt, soll er ihm sagen, dass er ihn liebt.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Cuando alguien ama a su hermano, que le diga que lo ama.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Lorsqu’un homme aime son frère, qu’il lui dise qu’il l’aime.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Apabila seseorang mencintai saudaranya, hendaklah dia memberitahunya bahawa dia mencintainya.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Если человек любит своего брата, пусть сообщит ему, что любит его.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Kişi kardeşini severse, onu sevdiğini kendisine bildirsin.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "جب کوئی شخص اپنے بھائی سے محبت کرے تو اسے بتا دے کہ وہ اس سے محبت کرتا ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "38",
    arabic:
        "دَعْوَةُ الْمَرْءِ الْمُسْلِمِ لِأَخِيهِ بِظَهْرِ الْغَيْبِ مُسْتَجَابَةٌ",
    sourceLineAr: "رواه مسلم ٢٧٣٣",
    sourceLineEn: "Muslim 2733",
    kind: WordingKind.hadith,
    grading: "Sahih",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "The supplication of a Muslim for his brother in his absence will certainly be answered.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "মুসলিম ব্যক্তির তার ভাইয়ের জন্য অনুপস্থিতিতে করা দোয়া কবুল হয়।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Das Bittgebet eines Muslims für seinen Bruder in dessen Abwesenheit wird erhört.",
        Review.draft,
      ),
      "es": CardMeaning(
        "La súplica del musulmán por su hermano en su ausencia es respondida.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "L’invocation du musulman pour son frère en son absence est exaucée.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Doa seorang Muslim untuk saudaranya tanpa pengetahuannya adalah mustajab.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Мольба мусульманина за своего брата заочно принимается.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Müslüman kişinin, kardeşi için onun gıyabında yaptığı dua kabul olunur.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "مسلمان کی اپنے بھائی کے لیے اس کی غیر موجودگی میں کی گئی دعا قبول ہوتی ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "39",
    arabic: "فَإِنَّ مَعَ ٱلۡعُسۡرِ يُسۡرًا\u00a0٥   إِنَّ مَعَ ٱلۡعُسۡرِ يُسۡرٗا\u00a0٦",
    sourceLineAr: "الشرح: ٥–٦",
    sourceLineEn: "Ash-Sharh 94:5–6",
    kind: WordingKind.quran,
    grading: "Quran",
    meanings: {
      "en": CardMeaning(
        "For indeed, with hardship [will be] ease. / Indeed, with hardship [will be] ease.",
        Review.quran,
      ),
      "bn": CardMeaning(
        "নিশ্চয় কষ্টের সাথে স্বস্তি রয়েছে। নিশ্চয় কষ্টের সাথে স্বস্তি রয়েছে।",
        Review.quran,
      ),
      "de": CardMeaning(
        "Also gewiß, mit der Erschwernis ist Erleichterung, gewiß, mit der Erschwernis ist Erleichterung.",
        Review.quran,
      ),
      "es": CardMeaning(
        "¡La adversidad y la felicidad van a una! ¡La adversidad y la felicidad van a una!",
        Review.quran,
      ),
      "fr": CardMeaning(
        "A côté de la difficulté est, certes, une facilité! A côté de la difficulté est, certes, une facilité!",
        Review.quran,
      ),
      "ms": CardMeaning(
        "Oleh itu, maka (tetapkanlah kepercayaanmu) bahawa sesungguhnya tiap-tiap kesukaran disertai kemudahan, (Sekali lagi ditegaskan): bahawa sesungguhnya tiap-tiap kesukaran disertai kemudahan.",
        Review.quran,
      ),
      "ru": CardMeaning(
        "Воистину, за каждой тягостью наступает облегчение. За каждой тягостью наступает облегчение.",
        Review.quran,
      ),
      "tr": CardMeaning(
        "Elbette güçlükle beraber şüphesiz bir kolaylık vardır. Gerçekten, güçlükle beraber bir kolaylık vardır.",
        Review.quran,
      ),
      "ur": CardMeaning(
        "ہاں ہاں مشکل کے ساتھ آسانی بھی ہے (اور) بے شک مشکل کے ساتھ آسانی ہے",
        Review.quran,
      ),
    },
  ),
  CardWording(
    id: "40",
    arabic: "وَقُل رَّبِّ ٱرۡحَمۡهُمَا كَمَا رَبَّيَانِي صَغِيرٗا",
    sourceLineAr: "الإسراء: ٢٤",
    sourceLineEn: "Al-Isra' 17:24",
    kind: WordingKind.quran,
    grading: "Quran",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "And say, \"My Lord, have mercy upon them as they brought me up [when I was] small.\"",
        Review.quran,
      ),
      "bn": CardMeaning(
        "এবং বলঃ হে পালনকর্তা, তাদের উভয়ের প্রতি রহম কর, যেমন তারা আমাকে শৈশবকালে লালন-পালন করেছেন।",
        Review.quran,
      ),
      "de": CardMeaning(
        "Und sag: \"Mein Herr, erbarme Dich ihrer, wie sie mich aufgezogen haben, als ich klein war.\"",
        Review.quran,
      ),
      "es": CardMeaning(
        "Y di: «¡Señor, ten misericordia de ellos como ellos la tuvieron cuando me educaron siendo niño!»",
        Review.quran,
      ),
      "fr": CardMeaning(
        "Et dis: «O mon Seigneur, fais-leur, à tous deux, miséricorde comme ils m'ont élevé tout petit».",
        Review.quran,
      ),
      "ms": CardMeaning(
        "Dan doakanlah (untuk mereka, dengan berkata): \"Wahai Tuhanku! Cucurilah rahmat kepada mereka berdua sebagaimana mereka telah mencurahkan kasih sayangnya memelihara dan mendidikku semasa kecil.\"",
        Review.quran,
      ),
      "ru": CardMeaning(
        "И говори: «Господи! Помилуй их, ведь они растили меня ребенком».",
        Review.quran,
      ),
      "tr": CardMeaning(
        "\"Rabbim! Küçükken beni yetiştirdikleri gibi sen de onlara merhamet et!\" de.",
        Review.quran,
      ),
      "ur": CardMeaning(
        "اور ان کے حق میں دعا کرو کہ اے پروردگار جیسا انہوں نے مجھے بچپن میں (شفقت سے) پرورش کیا ہے تو بھی اُن (کے حال) پر رحمت فرما",
        Review.quran,
      ),
    },
  ),
  CardWording(
    id: "41",
    arabic: "كَانَ رَسُولُ اللَّهِ ﷺ يَقْبَلُ الْهَدِيَّةَ وَيُثِيبُ عَلَيْهَا",
    sourceLineAr: "رواه البخاري ٢٥٨٥",
    sourceLineEn: "al-Bukhari 2585",
    kind: WordingKind.hadith,
    grading: "Sahih",
    meanings: {
      "en": CardMeaning(
        "Allah's Messenger (ﷺ) used to accept gifts and used to give something in return.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "রাসুলুল্লাহ ﷺ হাদিয়া গ্রহণ করতেন এবং এর বিনিময়ে কিছু দিতেন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Der Gesandte Allahs ﷺ pflegte Geschenke anzunehmen und sie zu erwidern.",
        Review.draft,
      ),
      "es": CardMeaning(
        "El Mensajero de Al-lah ﷺ solía aceptar los regalos y corresponder a ellos.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Le Messager d’Allah ﷺ acceptait les cadeaux et offrait quelque chose en retour.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Rasulullah ﷺ biasa menerima hadiah dan membalasnya.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Посланник Аллаха ﷺ принимал подарки и отвечал на них подарками.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Resûlullah ﷺ hediyeyi kabul eder ve karşılığını verirdi.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "رسول اللہ ﷺ ہدیہ قبول فرماتے اور اس کا بدلہ بھی دیتے تھے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "42",
    arabic:
        "اللَّهُمَّ بَارِكْ لَهُمْ فِي مَا رَزَقْتَهُمْ، وَاغْفِرْ لَهُمْ وَارْحَمْهُمْ",
    sourceLineAr: "رواه مسلم ٢٠٤٢",
    sourceLineEn: "Muslim 2042",
    kind: WordingKind.hadith,
    grading: "Sahih",
    meanings: {
      "en": CardMeaning(
        "O Allah, bless them in what You have provided them as a sustenance; and forgive them and have mercy upon them.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "হে আল্লাহ! আপনি তাদের যে রিজিক দিয়েছেন তাতে বরকত দিন, তাদের ক্ষমা করুন এবং তাদের প্রতি রহম করুন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "O Allah, segne sie in dem, womit Du sie versorgt hast, vergib ihnen und erbarme Dich ihrer.",
        Review.draft,
      ),
      "es": CardMeaning(
        "¡Oh Al-lah! Bendíceles en lo que les has proveído, perdónales y ten misericordia de ellos.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Ô Allah, bénis-les dans ce que Tu leur as accordé, pardonne-leur et fais-leur miséricorde.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Ya Allah, berkatilah mereka pada rezeki yang Engkau kurniakan kepada mereka, ampunilah mereka dan rahmatilah mereka.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "О Аллах, благослови их в том, чем Ты их наделил, прости их и помилуй их!",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah’ım! Onlara verdiğin rızkı bereketli kıl, onları bağışla ve onlara merhamet et.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اے اللہ! تو نے انہیں جو رزق دیا ہے اس میں برکت دے، ان کی مغفرت فرما اور ان پر رحم فرما۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "43",
    arabic: "تَبَسُّمُكَ فِي وَجْهِ أَخِيكَ لَكَ صَدَقَةٌ",
    sourceLineAr: "رواه الترمذي ١٩٥٦",
    sourceLineEn: "al-Tirmidhi 1956",
    kind: WordingKind.hadith,
    grading: "Hasan (Darussalam)",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "Your smiling in the face of your brother is charity.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "তোমার ভাইয়ের সামনে তোমার মুচকি হাসি তোমার জন্য সদকা।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Dein Lächeln im Gesicht deines Bruders ist für dich eine Sadaqa.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Tu sonrisa en el rostro de tu hermano es para ti una caridad.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Ton sourire à ton frère est pour toi une aumône.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Senyumanmu di hadapan saudaramu adalah sedekah bagimu.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Твоя улыбка твоему брату — для тебя милостыня.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Kardeşinin yüzüne gülümsemen senin için bir sadakadır.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "تمہارا اپنے بھائی کے سامنے مسکرانا تمہارے لیے صدقہ ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "44",
    arabic: "اللَّهُمَّ إِنِّي أُحِبُّهُ فَأَحِبَّهُ",
    sourceLineAr: "متفق عليه",
    sourceLineEn: "al-Bukhari and Muslim",
    kind: WordingKind.hadith,
    grading: "Sahih (agreed upon)",
    about: {
      "ar": "قالها النبي ﷺ في حفيده الحسن",
      "en": "The Prophet ﷺ, about his grandson al-Hasan",
      "bn": "নবী ﷺ, তাঁর নাতি হাসান সম্পর্কে",
      "de": "Der Prophet ﷺ über seinen Enkel al-Hasan",
      "es": "El Profeta ﷺ, sobre su nieto al-Hasan",
      "fr": "Le Prophète ﷺ, à propos de son petit-fils al-Hasan",
      "ms": "Nabi ﷺ, tentang cucu baginda al-Hasan",
      "ru": "Пророк ﷺ — о своём внуке аль-Хасане",
      "tr": "Peygamber ﷺ, torunu Hasan hakkında",
      "ur": "نبی ﷺ، اپنے نواسے حسن کے بارے میں",
    },
    meanings: {
      "en": CardMeaning(
        "O Allah, I do love him. So love him.",
        Review.hadeethEnc,
      ),
      "bn": CardMeaning(
        "হে আল্লাহ! আমি তাকে ভালোবাসি, অতএব আপনিও তাকে ভালোবাসুন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "O Allah, ich liebe ihn, so liebe auch Du ihn.",
        Review.draft,
      ),
      "es": CardMeaning(
        "¡Oh Al-lah! Yo lo amo, así que ámalo Tú también.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Ô Allah ! Certes, je l’aime ! Aime-le !",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Ya Allah, sesungguhnya aku menyayanginya, maka sayangilah dia.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "О Аллах, поистине, я люблю его, полюби же его и Ты!",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Allah'ım! Ben bu çocuğu seviyorum, sen de onu sev.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "اے اللہ ! میں اس سے محبت کرتا ہوں، تو بھی اس سے محبت کر۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "45",
    arabic: "اللَّهُمَّ أَكْثِرْ مَالَهُ وَوَلَدَهُ، وَبَارِكْ لَهُ فِيمَا أَعْطَيْتَهُ",
    sourceLineAr: "متفق عليه",
    sourceLineEn: "al-Bukhari and Muslim",
    kind: WordingKind.hadith,
    grading: "Sahih (agreed upon)",
    about: {
      "ar": "دعا به النبي ﷺ لأنس",
      "en": "The Prophet ﷺ, for Anas",
      "bn": "নবী ﷺ, আনাসের জন্য",
      "de": "Der Prophet ﷺ für Anas",
      "es": "El Profeta ﷺ, por Anas",
      "fr": "Le Prophète ﷺ, pour Anas",
      "ms": "Nabi ﷺ, untuk Anas",
      "ru": "Пророк ﷺ — за Анаса",
      "tr": "Peygamber ﷺ, Enes için",
      "ur": "نبی ﷺ کی دعا، انس کے لیے",
    },
    meanings: {
      "en": CardMeaning(
        "O Allah! Increase his wealth and offspring and bless (for him) whatever You give him.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "হে আল্লাহ! তার সম্পদ ও সন্তান বাড়িয়ে দিন এবং আপনি তাকে যা দিয়েছেন তাতে বরকত দান করুন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "O Allah, mehre sein Vermögen und seine Kinder und segne ihn in dem, was Du ihm gegeben hast.",
        Review.draft,
      ),
      "es": CardMeaning(
        "¡Oh Al-lah! Aumenta sus bienes y sus hijos, y bendícelo en lo que le has dado.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Ô Allah, accorde-lui beaucoup de biens et d’enfants, et bénis pour lui ce que Tu lui as donné.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Ya Allah, perbanyakkanlah harta dan anaknya, dan berkatilah baginya apa yang Engkau kurniakan kepadanya.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "О Аллах, умножь его имущество и детей и сделай благодатным для него то, что Ты даровал ему.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah’ım! Onun malını ve çocuklarını çoğalt, ona verdiklerini bereketli kıl.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اے اللہ! اس کے مال اور اولاد میں اضافہ فرما اور جو کچھ تو نے اسے دیا ہے اس میں برکت عطا فرما۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "46",
    arabic: "يَا مُعَاذُ، وَاللَّهِ إِنِّي لَأُحِبُّكَ\nأُوصِيكَ يَا مُعَاذُ لَا تَدَعَنَّ فِي دُبُرِ كُلِّ صَلَاةٍ تَقُولُ: اللَّهُمَّ أَعِنِّي عَلَى ذِكْرِكَ وَشُكْرِكَ وَحُسْنِ عِبَادَتِكَ",
    sourceLineAr: "رواه أبو داود ١٥٢٢",
    sourceLineEn: "Abu Dawud 1522",
    kind: WordingKind.hadith,
    grading: "Sahih (al-Albani, Arna'ut)",
    meanings: {
      "en": CardMeaning(
        "O Mu‘ādh, by Allah, I do love you.\nI advise you, O Mu‘ādh, never fail to say after each prayer: O Allah, help me remember You, thank You, and excellently worship You.",
        Review.hadeethEnc,
      ),
      "bn": CardMeaning(
        "হে মু’আয! আল্লাহর শপথ! আমি অবশ্যই তোমাকে ভালবাসি।\nহে মু’আয! আমি তোমাকে ওয়াসিয়াত করছি, তুমি প্রত্যেক সালাতের পর এ দু’আটি কখনো পরিহার করবে নাঃ হে আল্লাহ! আপনার জিকির- স্মরণে, আপনার কৃতজ্ঞতা প্রকাশে এবং আপনার উত্তম ’ইবাদাতে আমাকে সাহায্য করুন।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "O Mu'adh, wahrlich ich liebe dich.\nIch rate dir, o Mu'adh: Unterlasse es nicht, nach jedem Gebet zu sagen: O Allah, verhilf mir dazu, Dir zu gedenken, Dir zu danken und Dich auf beste Weise anzubeten.",
        Review.hadeethEnc,
      ),
      "es": CardMeaning(
        "¡Oh, Mu'adh, por Al-lah que te amo!\nTe aconsejo, Mu'adh, no dejar nunca de decir al final de cada rezo: ¡Oh, Al-lah!, ayúdame a recordarte, a serte agradecido y a adorarte de la mejor manera.",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Ô Mu‘âdh, par Allah, je t’aime.\nJe te recommande, ô Mu‘âdh, de ne jamais omettre de dire à la fin de chaque prière : Ô Allah, aide-moi à T’évoquer, à Te remercier et à T’adorer de la meilleure façon.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Wahai Mu‘az, demi Allah, sesungguhnya aku menyayangimu.\nAku berpesan kepadamu, wahai Mu‘az, janganlah engkau tinggalkan pada akhir setiap solat bacaan: Ya Allah, bantulah aku untuk mengingati-Mu, bersyukur kepada-Mu dan beribadah kepada-Mu dengan sebaik-baiknya.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "О, Муаз, клянусь Аллахом, я люблю тебя.\nЗавещаю тебе, Муаз, произносить, не оставляя, после каждой молитвы: О Аллах, помоги мне поминать Тебя, благодарить Тебя и поклоняться Тебе должным образом.",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Ey Muâz! Allah’a yemin ederim ki, ben seni gerçekten seviyorum.\nEy Muâz! Sana her namazın sonunda şu duayı hiç bırakmamanı tavsiye ediyorum: Allah’ım! Seni anmak, sana şükretmek ve sana güzelce kulluk etmekte bana yardım et.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "اے معاذ! اللہ کی قسم، میں تم سے محبت رکھتا ہوں۔\nاے معاذ! میں تم کو وصیت کرتا ہوں کہ ہر نماز کے بعد یہ دعا پڑھنا ہرگز نہ چھوڑنا : اے اللہ! اپنا ذکر کرنے، شکر کرنے اور بہتر انداز میں اپنی عبادت کرنے میں میری مدد فرما۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "47",
    arabic: "زَوَّدَكَ اللَّهُ التَّقْوَى\nوَغَفَرَ ذَنْبَكَ\nوَيَسَّرَ لَكَ الْخَيْرَ حَيْثُمَا كُنْتَ",
    sourceLineAr: "رواه الترمذي ٣٤٤٤",
    sourceLineEn: "al-Tirmidhi 3444",
    kind: WordingKind.hadith,
    grading: "Hasan gharib (al-Tirmidhi); hasan sahih (al-Albani)",
    about: {
      "ar": "قالها النبي ﷺ لرجل أراد سفرًا",
      "en": "The Prophet ﷺ, to a man setting out on a journey",
      "bn": "নবী ﷺ, সফরে রওনা হওয়া এক ব্যক্তিকে",
      "de": "Der Prophet ﷺ zu einem Mann vor seiner Reise",
      "es": "El Profeta ﷺ, a un hombre que salía de viaje",
      "fr": "Le Prophète ﷺ, à un homme qui partait en voyage",
      "ms": "Nabi ﷺ, kepada seorang lelaki yang hendak bermusafir",
      "ru": "Пророк ﷺ — человеку, собравшемуся в путь",
      "tr": "Peygamber ﷺ, yola çıkan bir adama",
      "ur": "نبی ﷺ، سفر پر جانے والے ایک شخص سے",
    },
    meanings: {
      "en": CardMeaning(
        "May Allah grant you piety as your provision!\nAnd may He forgive your sin!\nAnd may He make goodness easy for you wherever you are!",
        Review.hadeethEnc,
      ),
      "bn": CardMeaning(
        "আল্লাহ তোমাকে তাকওয়ার পাথেয় দান করুন।\nআল্লাহ তোমার অপরাধ ক্ষমা করুন।\nতুমি যেখানেই থাক, আল্লাহ যেন তোমার জন্য কল্যাণ সহজ ক’রে দেন।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Möge Allah dir Gottesfurcht als Wegzehrung geben.\nUnd möge Er deine Sünde vergeben.\nUnd möge Er dir das Gute leicht machen, wo immer du bist.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Que Al-lah te provea de piedad.\nQue perdone tus faltas.\nY que te facilite el bien dondequiera que estés.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Qu’Allah t’approvisionne de piété !\nEt qu’Il te pardonne tes péchés !\nEt qu’Il te facilite le bien, où que tu sois !",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Semoga Allah membekalkanmu dengan ketakwaan.\nSemoga Dia mengampunkan dosamu.\nDan semoga Dia memudahkan kebaikan bagimu di mana sahaja engkau berada.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Да наделит тебя Аллах богобоязненностью!\nИ да простит Он тебе твой грех!\nИ да облегчит Он для тебя всякое благо, где бы ты ни был!",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Allah azığını takva etsin.\nAllah günahını bağışlasın!\nNerede olursan ol, Allah sana hayrı kolay kılsın!",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "اللہ تجھے تقویٰ کا زادِ راہ دے۔\nاور وہ تیرے گناہ معاف کرے۔\nتو جہاں بھی ہو اللہ تیرے لیے خیر کو آسان کر دے۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "48",
    arabic: "مَرْحَبًا بِابْنَتِي",
    sourceLineAr: "متفق عليه",
    sourceLineEn: "al-Bukhari and Muslim",
    kind: WordingKind.hadith,
    grading: "Sahih (agreed upon)",
    about: {
      "ar": "قالها النبي ﷺ لابنته فاطمة",
      "en": "The Prophet ﷺ, to his daughter Fatimah",
      "bn": "নবী ﷺ, তাঁর মেয়ে ফাতিমাকে",
      "de": "Der Prophet ﷺ zu seiner Tochter Fatima",
      "es": "El Profeta ﷺ, a su hija Fátima",
      "fr": "Le Prophète ﷺ, à sa fille Fatima",
      "ms": "Nabi ﷺ, kepada puteri baginda Fatimah",
      "ru": "Пророк ﷺ — своей дочери Фатиме",
      "tr": "Peygamber ﷺ, kızı Fâtıma’ya",
      "ur": "نبی ﷺ، اپنی بیٹی فاطمہ سے",
    },
    meanings: {
      "en": CardMeaning(
        "Welcome, O my daughter!",
        Review.draft,
      ),
      "bn": CardMeaning(
        "স্বাগতম, হে আমার মেয়ে!",
        Review.draft,
      ),
      "de": CardMeaning(
        "Willkommen, meine Tochter!",
        Review.draft,
      ),
      "es": CardMeaning(
        "¡Bienvenida, hija mía!",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Bienvenue, ma fille !",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Selamat datang, wahai puteriku!",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Добро пожаловать, дочь моя!",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Hoş geldin, kızım!",
        Review.draft,
      ),
      "ur": CardMeaning(
        "خوش آمدید، میری بیٹی!",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "49",
    arabic: "فَٱللَّهُ خَيۡرٌ حَٰفِظٗاۖ وَهُوَ أَرۡحَمُ ٱلرَّٰحِمِينَ",
    sourceLineAr: "يوسف: ٦٤",
    sourceLineEn: "Yusuf 12:64",
    kind: WordingKind.quran,
    grading: "Quran",
    about: {
      "ar": "قول يعقوب عليه السلام",
      "en": "The words of Ya‘qub, peace be upon him",
      "bn": "ইয়াকুব আলাইহিস সালামের কথা",
      "de": "Worte von Ya‘qub, Friede sei mit ihm",
      "es": "Palabras de Yaqub, la paz sea con él",
      "fr": "Paroles de Yacoub, paix sur lui",
      "ms": "Kata-kata Nabi Yaakub, alaihissalam",
      "ru": "Слова Якуба, мир ему",
      "tr": "Yakub aleyhisselamın sözü",
      "ur": "یعقوب علیہ السلام کے الفاظ",
    },
    meanings: {
      "en": CardMeaning(
        "But Allah is the best guardian, and He is the most merciful of the merciful.",
        Review.quran,
      ),
      "bn": CardMeaning(
        "অতএব আল্লাহ উত্তম হেফাযতকারী এবং তিনিই সর্বাধিক দয়ালু।",
        Review.quran,
      ),
      "de": CardMeaning(
        "Allah ist besser als Behütender, und Er ist der Barmherzigste der Barmherzigen.",
        Review.quran,
      ),
      "es": CardMeaning(
        "Pero Alá es Quien cuida mejor y es la Suma Misericordia.",
        Review.quran,
      ),
      "fr": CardMeaning(
        "Mais Allah est le meilleur gardien, et Il est Le plus Miséricordieux des miséricordieux!",
        Review.quran,
      ),
      "ms": CardMeaning(
        "Allah jualah Penjaga yang sebaik-baiknya, dan Dia lah jua Yang Maha Mengasihani dari sesiapa sahaja yang menaruh belas kasihan.",
        Review.quran,
      ),
      "ru": CardMeaning(
        "Аллах охраняет лучше. Он - Милосерднейший из милосердных.",
        Review.quran,
      ),
      "tr": CardMeaning(
        "Ama Allah en iyi koruyandır, O merhametlilerin merhametlisidir.",
        Review.quran,
      ),
      "ur": CardMeaning(
        "سو خدا ہی بہتر نگہبان ہے۔ اور وہ سب سے زیادہ رحم کرنے والا ہے۔",
        Review.quran,
      ),
    },
  ),
  CardWording(
    id: "50",
    arabic: "لَّآ إِلَٰهَ إِلَّآ أَنتَ سُبۡحَٰنَكَ إِنِّي كُنتُ مِنَ ٱلظَّٰلِمِينَ",
    sourceLineAr: "الأنبياء: ٨٧",
    sourceLineEn: "Al-Anbiya' 21:87",
    kind: WordingKind.quran,
    grading: "Quran",
    about: {
      "ar": "قول يونس عليه السلام",
      "en": "The words of Yunus, peace be upon him",
      "bn": "ইউনুস আলাইহিস সালামের কথা",
      "de": "Worte von Yunus, Friede sei mit ihm",
      "es": "Palabras de Yunus, la paz sea con él",
      "fr": "Paroles de Younous, paix sur lui",
      "ms": "Kata-kata Nabi Yunus, alaihissalam",
      "ru": "Слова Юнуса, мир ему",
      "tr": "Yunus aleyhisselamın sözü",
      "ur": "یونس علیہ السلام کے الفاظ",
    },
    meanings: {
      "en": CardMeaning(
        "There is no deity except You; exalted are You. Indeed, I have been of the wrongdoers.",
        Review.quran,
      ),
      "bn": CardMeaning(
        "তুমি ব্যতীত কোন উপাস্য নেই; তুমি নির্দোষ আমি গুনাহগার।",
        Review.quran,
      ),
      "de": CardMeaning(
        "Es gibt keinen Gott außer Dir! Preis sei Dir! Gewiß, ich gehöre zu den Ungerechten.",
        Review.quran,
      ),
      "es": CardMeaning(
        "¡No hay más dios que Tú! ¡Gloria a Ti! He sido de los impíos.",
        Review.quran,
      ),
      "fr": CardMeaning(
        "Pas de divinité à part Toi! Pureté à Toi! J'ai été vraiment du nombre des injustes.",
        Review.quran,
      ),
      "ms": CardMeaning(
        "Sesungguhnya tiada Tuhan (yang dapat menolong) melainkan Engkau (ya Allah)! Maha Suci Engkau (daripada melakukan aniaya, tolongkanlah daku)! Sesungguhnya aku adalah dari orang-orang yang menganiaya diri sendiri.",
        Review.quran,
      ),
      "ru": CardMeaning(
        "Нет божества, кроме Тебя! Пречист Ты! Воистину, я был одним из беззаконников!",
        Review.quran,
      ),
      "tr": CardMeaning(
        "Senden başka tanrı yoktur, Sen münezzehsin, doğrusu ben haksızlık edenlerdenim.",
        Review.quran,
      ),
      "ur": CardMeaning(
        "تیرے سوا کوئی معبود نہیں۔ تو پاک ہے (اور) بےشک میں قصوروار ہوں۔",
        Review.quran,
      ),
    },
  ),
  CardWording(
    id: "51",
    arabic: "أَنِّي مَسَّنِيَ ٱلضُّرُّ وَأَنتَ أَرۡحَمُ ٱلرَّٰحِمِينَ",
    sourceLineAr: "الأنبياء: ٨٣",
    sourceLineEn: "Al-Anbiya' 21:83",
    kind: WordingKind.quran,
    grading: "Quran",
    about: {
      "ar": "قول أيوب عليه السلام",
      "en": "The words of Ayyub, peace be upon him",
      "bn": "আইয়ুব আলাইহিস সালামের কথা",
      "de": "Worte von Ayyub, Friede sei mit ihm",
      "es": "Palabras de Ayub, la paz sea con él",
      "fr": "Paroles de Ayyoub, paix sur lui",
      "ms": "Kata-kata Nabi Ayub, alaihissalam",
      "ru": "Слова Айюба, мир ему",
      "tr": "Eyyub aleyhisselamın sözü",
      "ur": "ایوب علیہ السلام کے الفاظ",
    },
    meanings: {
      "en": CardMeaning(
        "Indeed, adversity has touched me, and You are the Most Merciful of the merciful.",
        Review.quran,
      ),
      "bn": CardMeaning(
        "আমি দুঃখকষ্টে পতিত হয়েছি এবং আপনি দয়াবানদের চাইতেও সর্বশ্রেষ্ঠ দয়াবান।",
        Review.quran,
      ),
      "de": CardMeaning(
        "Mir ist gewiß Unheil widerfahren, doch Du bist der Barmherzigste der Barmherzigen.",
        Review.quran,
      ),
      "es": CardMeaning(
        "¡He sufrido una desgracia, pero Tú eres la Suma Misericordia!",
        Review.quran,
      ),
      "fr": CardMeaning(
        "Le mal m'a touché. Mais Toi, tu es le plus miséricordieux des miséricordieux!",
        Review.quran,
      ),
      "ms": CardMeaning(
        "Sesungguhnya aku ditimpa penyakit, sedang Engkaulah sahaja yang lebih mengasihani daripada segala (yang lain) yang mengasihani.",
        Review.quran,
      ),
      "ru": CardMeaning(
        "Воистину, меня коснулось зло, а ведь Ты - Милосерднейший из милосердных.",
        Review.quran,
      ),
      "tr": CardMeaning(
        "Başıma bir bela geldi, (Sana sığındım), Sen merhametlilerin merhametlisisin.",
        Review.quran,
      ),
      "ur": CardMeaning(
        "مجھے ایذا ہو رہی ہے اور تو سب سے بڑھ کر رحم کرنے والا ہے۔",
        Review.quran,
      ),
    },
  ),
  CardWording(
    id: "52",
    arabic: "رَبِّ إِنِّي لِمَآ أَنزَلۡتَ إِلَيَّ مِنۡ خَيۡرٖ فَقِيرٞ",
    sourceLineAr: "القصص: ٢٤",
    sourceLineEn: "Al-Qasas 28:24",
    kind: WordingKind.quran,
    grading: "Quran",
    about: {
      "ar": "قول موسى عليه السلام",
      "en": "The words of Musa, peace be upon him",
      "bn": "মূসা আলাইহিস সালামের কথা",
      "de": "Worte von Musa, Friede sei mit ihm",
      "es": "Palabras de Musa, la paz sea con él",
      "fr": "Paroles de Moussa, paix sur lui",
      "ms": "Kata-kata Nabi Musa, alaihissalam",
      "ru": "Слова Мусы, мир ему",
      "tr": "Musa aleyhisselamın sözü",
      "ur": "موسیٰ علیہ السلام کے الفاظ",
    },
    meanings: {
      "en": CardMeaning(
        "My Lord, indeed I am, for whatever good You would send down to me, in need.",
        Review.quran,
      ),
      "bn": CardMeaning(
        "হে আমার পালনকর্তা, তুমি আমার প্রতি যে অনুগ্রহ নাযিল করবে, আমি তার মুখাপেক্ষী।",
        Review.quran,
      ),
      "de": CardMeaning(
        "Mein Herr, ich bin dessen bedürftig, was Du auch immer an Gutem zu mir herabsendest.",
        Review.quran,
      ),
      "es": CardMeaning(
        "¡Señor! Me hace mucha falta cualquier bien que quieras hacerme.",
        Review.quran,
      ),
      "fr": CardMeaning(
        "Seigneur, j'ai grand besoin du bien que tu feras descendre vers moi.",
        Review.quran,
      ),
      "ms": CardMeaning(
        "Wahai Tuhanku, sesungguhnya aku sangat berhajat kepada sebarang rezeki pemberian yang Engkau berikan.",
        Review.quran,
      ),
      "ru": CardMeaning(
        "Господи! Воистину, я нуждаюсь в любом благе, которое Ты ниспошлешь мне.",
        Review.quran,
      ),
      "tr": CardMeaning(
        "Rabbim! Doğrusu bana indireceğin hayra muhtacım.",
        Review.quran,
      ),
      "ur": CardMeaning(
        "پروردگار میں اس کا محتاج ہوں کہ تو مجھ پر اپنی نعمت نازل فرمائے۔",
        Review.quran,
      ),
    },
  ),
  CardWording(
    id: "53",
    arabic: "رَبِّ أَوۡزِعۡنِيٓ أَنۡ أَشۡكُرَ نِعۡمَتَكَ ٱلَّتِيٓ أَنۡعَمۡتَ عَلَيَّ وَعَلَىٰ وَٰلِدَيَّ وَأَنۡ أَعۡمَلَ صَٰلِحٗا تَرۡضَىٰهُ وَأَدۡخِلۡنِي بِرَحۡمَتِكَ فِي عِبَادِكَ ٱلصَّٰلِحِينَ",
    sourceLineAr: "النمل: ١٩",
    sourceLineEn: "An-Naml 27:19",
    kind: WordingKind.quran,
    grading: "Quran",
    about: {
      "ar": "قول سليمان عليه السلام",
      "en": "The words of Sulayman, peace be upon him",
      "bn": "সুলাইমান আলাইহিস সালামের কথা",
      "de": "Worte von Sulayman, Friede sei mit ihm",
      "es": "Palabras de Sulaimán, la paz sea con él",
      "fr": "Paroles de Soulayman, paix sur lui",
      "ms": "Kata-kata Nabi Sulaiman, alaihissalam",
      "ru": "Слова Сулеймана, мир ему",
      "tr": "Süleyman aleyhisselamın sözü",
      "ur": "سلیمان علیہ السلام کے الفاظ",
    },
    meanings: {
      "en": CardMeaning(
        "My Lord, enable me to be grateful for Your favor which You have bestowed upon me and upon my parents and to do righteousness of which You approve. And admit me by Your mercy into [the ranks of] Your righteous servants.",
        Review.quran,
      ),
      "bn": CardMeaning(
        "হে আমার পালনকর্তা, তুমি আমাকে সামর্থ দাও যাতে আমি তোমার সেই নিয়ামতের কৃতজ্ঞতা প্রকাশ করতে পারি, যা তুমি আমাকে ও আমার পিতা-মাতাকে দান করেছ এবং যাতে আমি তোমার পছন্দনীয় সৎকর্ম করতে পারি এবং আমাকে নিজ অনুগ্রহে তোমার সৎকর্মপরায়ন বান্দাদের অন্তর্ভুক্ত কর।",
        Review.quran,
      ),
      "de": CardMeaning(
        "Mein Herr, veranlasse mich, für Deine Gunst zu danken, die Du mir und meinen Eltern erwiesen hast, und rechtschaffen zu handeln, womit Du zufrieden bist. Und lasse mich durch Deine Barmherzigkeit eingehen in die Reihen Deiner rechtschaffenen Diener.",
        Review.quran,
      ),
      "es": CardMeaning(
        "¡Señor! ¡Permíteme que Te agradezca la gracia que nos has dispensado, a mí y a mis padres! ¡Haz que haga obras buenas que Te plazcan! ¡Haz que entre a formar parte, por Tu misericordia, de Tus siervos justos!",
        Review.quran,
      ),
      "fr": CardMeaning(
        "Permets-moi Seigneur, de rendre grâce pour le bienfait dont Tu m'as comblé ainsi que mes père et mère, et que je fasse une bonne œuvre que tu agrées et fais-moi entrer, par Ta miséricorde, parmi Tes serviteurs vertueux.",
        Review.quran,
      ),
      "ms": CardMeaning(
        "Wahai Tuhanku, ilhamkanlah daku supaya tetap bersyukur akan nikmatMu yang Engkau kurniakan kepadaku dan kepada ibu bapaku, dan supaya aku tetap mengerjakan amal soleh yang Engkau redai; dan masukkanlah daku - dengan limpah rahmatMu - dalam kumpulan hamba-hambaMu yang soleh.",
        Review.quran,
      ),
      "ru": CardMeaning(
        "Господи! Внуши мне быть благодарным за Твою милость, которую Ты оказал мне и моим родителям, и совершать праведные деяния, которыми Ты будешь доволен. Введи меня по Своей милости в число Своих праведных рабов.",
        Review.quran,
      ),
      "tr": CardMeaning(
        "Rabbim! Bana ve ana babama verdiğin nimete şükürde, hoşnut olacağın işi yapmakta beni muvaffak kıl. Rahmetinle, beni iyi kullarının arasına koy.",
        Review.quran,
      ),
      "ur": CardMeaning(
        "اے پروردگار! مجھے توفیق عطا فرما کہ جو احسان تونے مجھ پر اور میرے ماں باپ پر کئے ہیں ان کا شکر کروں اور ایسے نیک کام کروں کہ تو ان سے خوش ہوجائے اور مجھے اپنی رحمت سے اپنے نیک بندوں میں داخل فرما۔",
        Review.quran,
      ),
    },
  ),
  CardWording(
    id: "54",
    arabic: "لَا تَثۡرِيبَ عَلَيۡكُمُ ٱلۡيَوۡمَۖ يَغۡفِرُ ٱللَّهُ لَكُمۡۖ وَهُوَ أَرۡحَمُ ٱلرَّٰحِمِينَ",
    sourceLineAr: "يوسف: ٩٢",
    sourceLineEn: "Yusuf 12:92",
    kind: WordingKind.quran,
    grading: "Quran",
    about: {
      "ar": "قول يوسف عليه السلام",
      "en": "The words of Yusuf, peace be upon him",
      "bn": "ইউসুফ আলাইহিস সালামের কথা",
      "de": "Worte von Yusuf, Friede sei mit ihm",
      "es": "Palabras de Yusuf, la paz sea con él",
      "fr": "Paroles de Youssouf, paix sur lui",
      "ms": "Kata-kata Nabi Yusuf, alaihissalam",
      "ru": "Слова Юсуфа, мир ему",
      "tr": "Yusuf aleyhisselamın sözü",
      "ur": "یوسف علیہ السلام کے الفاظ",
    },
    meanings: {
      "en": CardMeaning(
        "No blame will there be upon you today. Allah will forgive you; and He is the most merciful of the merciful.",
        Review.quran,
      ),
      "bn": CardMeaning(
        "আজ তোমাদের বিরুদ্ধে কোন অভিযোগ নেই। আল্লাহ তোমাদেরকে ক্ষমা করুন। তিনি সব মেহেরবানদের চাইতে অধিক মেহেরবান।",
        Review.quran,
      ),
      "de": CardMeaning(
        "Keine Schelte soll heute über euch kommen. Allah vergibt euch, Er ist ja der Barmherzigste der Barmherzigen.",
        Review.quran,
      ),
      "es": CardMeaning(
        "¡Hoy no os reprochéis nada! ¡Alá os perdonará! Él es la Suma Misericordia.",
        Review.quran,
      ),
      "fr": CardMeaning(
        "Pas de récrimination contre vous aujourd'hui! Qu'Allah vous pardonne. C'est Lui Le plus Miséricordieux des miséricordieux.",
        Review.quran,
      ),
      "ms": CardMeaning(
        "Kamu pada hari ini tidak akan ditempelak atau disalahkan (tentang perbuatan kamu yang telah terlanjur itu), semoga Allah mengampunkan dosa kamu, dan Dia lah jua Yang Maha Mengasihani daripada segala yang lain yang mengasihani.",
        Review.quran,
      ),
      "ru": CardMeaning(
        "Сегодня я не стану укорять вас. Да простит вас Аллах, ибо Он - Милосерднейший из милосердных.",
        Review.quran,
      ),
      "tr": CardMeaning(
        "Bugün azarlanacak değilsiniz, Allah sizi bağışlar. O, merhametlilerin merhametlisidir.",
        Review.quran,
      ),
      "ur": CardMeaning(
        "آج کے دن سے تم پر کچھ عتاب (وملامت) نہیں ہے۔ خدا تم کو معاف کرے۔ اور وہ بہت رحم کرنے والا ہے۔",
        Review.quran,
      ),
    },
  ),
  CardWording(
    id: "55",
    arabic: "فَالْزَمْهَا فَإِنَّ الْجَنَّةَ تَحْتَ رِجْلَيْهَا",
    sourceLineAr: "رواه النسائي ٣١٠٤",
    sourceLineEn: "an-Nasa'i 3104",
    kind: WordingKind.hadith,
    grading: "Hasan sahih (al-Albani)",
    meanings: {
      "en": CardMeaning(
        "Then stay with her, for Paradise is beneath her feet.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "তবে তাঁর কাছেই থাকো, কেননা জান্নাত তাঁর দুই পায়ের নিচে।",
        Review.draft,
      ),
      "de": CardMeaning(
        "So bleibe bei ihr, denn das Paradies liegt unter ihren Füßen.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Entonces quédate junto a ella, pues el Paraíso está bajo sus pies.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Alors reste auprès d’elle, car le Paradis est sous ses pieds.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Maka tetaplah bersamanya, kerana syurga itu di bawah kedua-dua kakinya.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Так оставайся же с ней, ибо Рай — под её ногами.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Öyleyse onun yanından ayrılma; çünkü cennet onun ayaklarının altındadır.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "تو انہی کے پاس رہو، کیونکہ جنت ان کے قدموں کے نیچے ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "56",
    arabic: "أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّةِ، مِنْ كُلِّ شَيْطَانٍ وَهَامَّةٍ، وَمِنْ كُلِّ عَيْنٍ لاَمَّةٍ",
    sourceLineAr: "رواه البخاري ٣٣٧١",
    sourceLineEn: "al-Bukhari 3371",
    kind: WordingKind.hadith,
    grading: "Sahih",
    about: {
      "ar": "كان النبي ﷺ يعوّذ بها الحسن والحسين",
      "en": "The Prophet ﷺ, for al-Hasan and al-Husayn",
      "bn": "নবী ﷺ, হাসান ও হুসাইনের জন্য",
      "de": "Der Prophet ﷺ für al-Hasan und al-Husain",
      "es": "El Profeta ﷺ, por al-Hasan y al-Husain",
      "fr": "Le Prophète ﷺ, pour al-Hasan et al-Housayn",
      "ms": "Nabi ﷺ, untuk al-Hasan dan al-Husain",
      "ru": "Пророк ﷺ — для аль-Хасана и аль-Хусейна",
      "tr": "Peygamber ﷺ, Hasan ve Hüseyin için",
      "ur": "نبی ﷺ، حسن اور حسین کے لیے",
    },
    meanings: {
      "en": CardMeaning(
        "I seek refuge in the perfect words of Allah from every devil and every poisonous creature, and from every evil eye.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "আমি আল্লাহর পরিপূর্ণ কালেমাসমূহের আশ্রয় চাই প্রত্যেক শয়তান ও বিষধর প্রাণী থেকে এবং প্রত্যেক অনিষ্টকর দৃষ্টি থেকে।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Ich suche Zuflucht bei den vollkommenen Worten Allahs vor jedem Satan und jedem giftigen Tier und vor jedem bösen Blick.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Me refugio en las palabras perfectas de Al-lah de todo demonio y de todo animal venenoso, y de todo mal de ojo.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Je cherche refuge dans les paroles parfaites d’Allah contre tout diable et toute bête venimeuse, et contre tout mauvais œil.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Aku berlindung dengan kalimah-kalimah Allah yang sempurna daripada setiap syaitan dan binatang berbisa, dan daripada setiap mata yang jahat.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Прибегаю к совершенным словам Аллаха от всякого шайтана и ядовитой твари и от всякого дурного глаза.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Her türlü şeytandan, zehirli hayvandan ve kem gözden Allah’ın eksiksiz kelimelerine sığınırım.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "میں اللہ کے کامل کلمات کی پناہ لیتا ہوں ہر شیطان اور زہریلے جانور سے، اور ہر نظرِ بد سے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "57",
    arabic: "إِنِّي قَدْ رُزِقْتُ حُبَّهَا",
    sourceLineAr: "رواه مسلم ٢٤٣٥",
    sourceLineEn: "Muslim 2435",
    kind: WordingKind.hadith,
    grading: "Sahih",
    about: {
      "ar": "قالها النبي ﷺ في خديجة",
      "en": "The Prophet ﷺ, about Khadijah",
      "bn": "নবী ﷺ, খাদিজা সম্পর্কে",
      "de": "Der Prophet ﷺ über Khadidscha",
      "es": "El Profeta ﷺ, sobre Jadiya",
      "fr": "Le Prophète ﷺ, à propos de Khadija",
      "ms": "Nabi ﷺ, tentang Khadijah",
      "ru": "Пророк ﷺ — о Хадидже",
      "tr": "Peygamber ﷺ, Hatice hakkında",
      "ur": "نبی ﷺ، خدیجہ کے بارے میں",
    },
    meanings: {
      "en": CardMeaning(
        "I was granted love for her.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "আমাকে তাঁর ভালোবাসা দান করা হয়েছে।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Mir wurde die Liebe zu ihr geschenkt.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Me fue concedido el amor por ella.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "L’amour pour elle m’a été accordé.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Sesungguhnya aku telah dikurniakan cinta kepadanya.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Мне была дарована любовь к ней.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Bana onun sevgisi bahşedildi.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "مجھے ان کی محبت عطا کی گئی ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "58",
    arabic: "الوَالِدُ أَوْسَطُ أَبْوَابِ الجَنَّةِ",
    sourceLineAr: "رواه الترمذي ١٩٠٠",
    sourceLineEn: "al-Tirmidhi 1900",
    kind: WordingKind.hadith,
    grading: "Sahih (al-Tirmidhi, al-Albani)",
    meanings: {
      "en": CardMeaning(
        "The father is the middle gate to Paradise.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "পিতা জান্নাতের মধ্যম দরজা।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Der Vater ist das mittlere Tor des Paradieses.",
        Review.draft,
      ),
      "es": CardMeaning(
        "El padre es la puerta central del Paraíso.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Le père est la porte du milieu du Paradis.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Bapa ialah pintu syurga yang paling tengah.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Отец — средние врата Рая.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Baba, cennet kapılarının ortasında olanıdır.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "والد جنت کا درمیانی دروازہ ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "59",
    arabic: "إِنَّ اللَّهَ وَمَلاَئِكَتَهُ وَأَهْلَ السَّمَوَاتِ وَالأَرْضِ حَتَّى النَّمْلَةَ فِي جُحْرِهَا وَحَتَّى الْحُوتَ لَيُصَلُّونَ عَلَى مُعَلِّمِ النَّاسِ الْخَيْرَ",
    sourceLineAr: "رواه الترمذي ٢٦٨٥",
    sourceLineEn: "al-Tirmidhi 2685",
    kind: WordingKind.hadith,
    grading: "Hasan sahih gharib (al-Tirmidhi); sahih (al-Albani)",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "Indeed Allah, His angels and the people of the heavens and the earth, even the ant in its hole and even the fish, send blessings upon the one who teaches people good.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "নিশ্চয়ই আল্লাহ, তাঁর ফেরেশতাগণ এবং আসমান ও জমিনের অধিবাসীরা, এমনকি গর্তের পিঁপড়া ও মাছ পর্যন্ত, মানুষকে কল্যাণ শিক্ষাদানকারীর ওপর সালাত (রহমত ও দোয়া) পাঠান।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Wahrlich, Allah, Seine Engel und die Bewohner der Himmel und der Erde, sogar die Ameise in ihrem Bau und sogar der Fisch, sprechen Segen über den, der die Menschen das Gute lehrt.",
        Review.draft,
      ),
      "es": CardMeaning(
        "En verdad, Al-lah, Sus ángeles y los habitantes de los cielos y de la tierra, hasta la hormiga en su hormiguero y hasta el pez, bendicen a quien enseña el bien a la gente.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Certes, Allah, Ses anges et les habitants des cieux et de la terre, jusqu’à la fourmi dans son trou et jusqu’au poisson, bénissent celui qui enseigne le bien aux gens.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Sesungguhnya Allah, para malaikat-Nya serta penghuni langit dan bumi, bahkan semut di dalam lubangnya dan bahkan ikan, berselawat ke atas orang yang mengajarkan kebaikan kepada manusia.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Поистине, Аллах, Его ангелы и обитатели небес и земли, даже муравей в своей норке и даже рыба, благословляют того, кто учит людей благому.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Şüphesiz Allah, melekleri, gökler ve yer ehli, hatta yuvasındaki karınca, hatta balık bile, insanlara hayrı öğretene salât eder.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "بے شک اللہ، اس کے فرشتے اور آسمانوں اور زمین والے، یہاں تک کہ اپنے بل میں چیونٹی اور یہاں تک کہ مچھلی بھی، لوگوں کو بھلائی سکھانے والے پر رحمت بھیجتے اور دعا کرتے ہیں۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "60",
    arabic: "مَا زَالَ يُوصِينِي جِبْرِيلُ بِالْجَارِ، حَتَّى ظَنَنْتُ أَنَّهُ سَيُوَرِّثُهُ",
    sourceLineAr: "متفق عليه",
    sourceLineEn: "al-Bukhari and Muslim",
    kind: WordingKind.hadith,
    grading: "Sahih (agreed upon)",
    meanings: {
      "en": CardMeaning(
        "Jibril kept urging me to be good to the neighbour, until I thought he would make him an heir.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "আমাকে জিবরীল ‘আলাইহিস সালাম সর্বদা প্রতিবেশীর ব্যাপারে অসীয়ত করতে থাকেন। এমনকি, আমার ধারণা হয়, শীঘ্রই তিনি প্রতিবেশীকে ওয়ারিস করে দিবেন।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Jibril hörte nicht auf, mich (zur Güte) mit dem Nachbarn zu ermahnen, bis ich dachte, dass er ihn für erbberechtigt erklärt.",
        Review.hadeethEnc,
      ),
      "es": CardMeaning(
        "Tanto insistía el ángel Gabriel en que hiciera el bien al vecino, que llegué a pensar que lo haría heredar.",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Jibrîl (sur lui la paix) m'a tellement recommandé le voisin que j'ai pensé qu’il allait en faire un ayant droit à l’héritage.",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Jibril sentiasa berpesan kepadaku tentang jiran, sehingga aku menyangka bahawa dia akan menjadikannya pewaris.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Джибрил не прекращал давать мне наставления о необходимости хорошего отношения к соседу (так долго), что я даже подумал, что он включит его и в число наследников.",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Cibril, bana komşuya sahip çıkmam konusunda o kadar ısrar etti ki, komşuyu komşuya mirasçı kılacağını zannettim.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "جبریل مجھے پڑوسی کے (حق کے) بارے میں اس قدر وصیت کرتے رہے کہ مجھے خیال ہونے لگا کہ وہ پڑوسی کو وارث بنادیں گے۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "61",
    arabic: "مَنْ يَلِي مِنْ هَذِهِ البَنَاتِ شَيْئًا، فَأَحْسَنَ إِلَيْهِنَّ، كُنَّ لَهُ سِتْرًا مِنَ النَّارِ",
    sourceLineAr: "متفق عليه",
    sourceLineEn: "al-Bukhari and Muslim",
    kind: WordingKind.hadith,
    grading: "Sahih (agreed upon)",
    meanings: {
      "en": CardMeaning(
        "Whoever takes care of daughters and treats them kindly, they will be a screen for him from Hellfire.",
        Review.hadeethEnc,
      ),
      "bn": CardMeaning(
        "যে ব্যক্তি এই কন্যাদের কারও দায়িত্ব নেয় এবং তাদের সাথে ভালো ব্যবহার করে, তারা তার জন্য জাহান্নামের আগুন থেকে আড়াল হবে।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Wer für einige dieser Töchter sorgt und gut zu ihnen ist, für den werden sie ein Schutz vor dem Feuer sein.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Quien se hace cargo de estas hijas y las trata bien, ellas serán para él una protección contra el Fuego.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Quiconque prend soin de ces filles et les traite avec bonté, elles seront pour lui un écran contre le Feu.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Sesiapa yang memelihara anak-anak perempuan ini dan berbuat baik kepada mereka, mereka akan menjadi pelindung baginya daripada api neraka.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Кто заботится о дочерях и хорошо относится к ним, для того они станут защитой от Огня.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Kim bu kız çocuklarının bakım ve sorumluluğunu üstlenir de onlara güzel davranırsa, onlar kendisi için Cehennem ateşine karşı bir perde (koruyucu) olurlar.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "جو شخص ان بچیوں کی ذمہ داری اٹھائے اور ان کے ساتھ اچھا سلوک کرے، وہ اس کے لیے آگ سے آڑ بن جائیں گی۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "62",
    arabic: "الْخَالَةُ بِمَنْزِلَةِ الأُمِّ",
    sourceLineAr: "رواه البخاري ٢٦٩٩",
    sourceLineEn: "al-Bukhari 2699",
    kind: WordingKind.hadith,
    grading: "Sahih",
    meanings: {
      "en": CardMeaning(
        "The mother’s sister is in the place of the mother.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "খালা মায়ের মর্যাদার সমান।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Die Schwester der Mutter hat den Rang der Mutter.",
        Review.draft,
      ),
      "es": CardMeaning(
        "La hermana de la madre ocupa el lugar de la madre.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "La tante maternelle a le rang de la mère.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Ibu saudara sebelah ibu berkedudukan seperti ibu.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Сестра матери — как сама мать.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Teyze, anne konumundadır.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "خالہ ماں کے درجے میں ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "63",
    arabic: "أَحَبَّكَ الَّذِي أَحْبَبْتَنِي لَهُ",
    sourceLineAr: "رواه أبو داود ٥١٢٥",
    sourceLineEn: "Abu Dawud 5125",
    kind: WordingKind.hadith,
    grading: "Hasan (al-Albani)",
    about: {
      "ar": "جواب من قال: إني أحبك في الله",
      "en": "The answer to “I love you for Allah’s sake”",
      "bn": "“আমি তোমাকে আল্লাহর জন্য ভালোবাসি”-র উত্তর",
      "de": "Die Antwort auf „Ich liebe dich um Allahs willen“",
      "es": "La respuesta a «Te quiero por Al-lah»",
      "fr": "La réponse à « Je t’aime pour Allah »",
      "ms": "Jawapan kepada “Aku menyayangimu kerana Allah”",
      "ru": "Ответ на «Люблю тебя ради Аллаха»",
      "tr": "“Seni Allah için seviyorum” sözünün cevabı",
      "ur": "”میں اللہ کے لیے تم سے محبت کرتا ہوں“ کا جواب",
    },
    meanings: {
      "en": CardMeaning(
        "May the One you love me for His sake love you!",
        Review.hadeethEnc,
      ),
      "bn": CardMeaning(
        "যাঁর ওয়াস্তে তুমি আমাকে ভালবাস, তিনি তোমাকে ভালবাসুন।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Möge Der dich lieben, um Dessentwillen du mich liebst.",
        Review.draft,
      ),
      "es": CardMeaning(
        "¡Que Aquel por el que me amas te ame a ti!",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Que Celui en qui tu m’as aimé t’aime !",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Semoga Dia, yang kerana-Nya engkau mencintaiku, mencintaimu pula.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Да полюбит тебя Тот, ради Которого ты полюбил меня!",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Beni kendisi için sevmiş olduğun Allah da seni sevsin.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "تم سے بھی وہ ذات محبت کرے، جس کی خاطر تم مجھ سے محبت کرتے ہو۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "64",
    arabic: "آمِينَ وَلَكَ بِمِثْلٍ",
    sourceLineAr: "رواه مسلم ٢٧٣٣",
    sourceLineEn: "Muslim 2733",
    kind: WordingKind.hadith,
    grading: "Sahih",
    about: {
      "ar": "يقولها الملَك لمن دعا لأخيه بظهر الغيب",
      "en": "What the angel says when you pray for someone who is away",
      "bn": "অনুপস্থিত ভাইয়ের জন্য দোয়া করলে ফেরেশতা যা বলেন",
      "de": "Was der Engel sagt, wenn du für einen Abwesenden betest",
      "es": "Lo que dice el ángel cuando pides por alguien ausente",
      "fr": "Ce que dit l’ange quand tu pries pour un absent",
      "ms": "Ucapan malaikat apabila engkau mendoakan orang yang jauh",
      "ru": "Слова ангела, когда ты молишься за отсутствующего",
      "tr": "Yanında olmayan birine dua edince meleğin dediği",
      "ur": "غائب بھائی کے لیے دعا کرنے پر فرشتے کے الفاظ",
    },
    meanings: {
      "en": CardMeaning(
        "Amen, and likewise to you.",
        Review.hadeethEnc,
      ),
      "bn": CardMeaning(
        "আমীন এবং তোমার জন্যও অবিকল তাই।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Amen, und dir das Gleiche.",
        Review.draft,
      ),
      "es": CardMeaning(
        "¡Amín y para ti lo mismo!",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Âmîn, et à toi de même.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Amin, dan bagimu seperti itu juga.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Аминь! И тебе то же самое.",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Âmîn, sana da aynısı olsun.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "آمین، اور تیرے لیے بھی اس کی مثل ہو۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "65",
    arabic: "يَرْحَمُكَ اللَّهُ\nيَهْدِيكُمُ اللَّهُ وَيُصْلِحُ بَالَكُمْ",
    sourceLineAr: "رواه البخاري ٦٢٢٤",
    sourceLineEn: "al-Bukhari 6224",
    kind: WordingKind.hadith,
    grading: "Sahih",
    about: {
      "ar": "لمن عطس، ثم جوابه",
      "en": "To the one who sneezes, then the answer",
      "bn": "হাঁচিদাতার জন্য, তারপর তার উত্তর",
      "de": "Für den, der niest, dann seine Antwort",
      "es": "A quien estornuda, y luego su respuesta",
      "fr": "À celui qui éternue, puis sa réponse",
      "ms": "Kepada orang yang bersin, kemudian jawapannya",
      "ru": "Чихнувшему, затем его ответ",
      "tr": "Hapşırana, sonra onun cevabı",
      "ur": "چھینکنے والے کے لیے، پھر اس کا جواب",
    },
    meanings: {
      "en": CardMeaning(
        "May Allah have mercy on you.\nMay Allah guide you and grant you well being.",
        Review.hadeethEnc,
      ),
      "bn": CardMeaning(
        "আল্লাহ তোমার প্রতি রহম করুন।\nআল্লাহ তোমাদের হেদায়েত দিন এবং তোমাদের অবস্থা সংশোধন করে দিন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Möge Allah sich deiner erbarmen.\nMöge Allah euch rechtleiten und eure Lage bessern.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Que Al-lah tenga misericordia de ti.\nQue Al-lah os guíe y mejore vuestro estado.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Qu'Allah te fasse miséricorde !\nQu'Allah vous guide et améliore votre situation.",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Semoga Allah merahmatimu.\nSemoga Allah memberi petunjuk kepada kamu dan memperbaiki keadaan kamu.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Да помилует тебя Аллах!\nДа поведет вас Аллах правильным путем и да приведёт Он в порядок ваши дела!",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Allah sana merhamet etsin.\nAllah size hidayet versin ve hâlinizi düzeltsin.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اللہ تم پر رحم فرمائے۔\nاللہ تمھیں ہدایت دے اور تمھارے حالات درست فرمائے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "66",
    arabic: "اللَّهُمَّ صَيِّبًا نَافِعًا",
    sourceLineAr: "رواه البخاري ١٠٣٢",
    sourceLineEn: "al-Bukhari 1032",
    kind: WordingKind.hadith,
    grading: "Sahih",
    about: {
      "ar": "عند نزول المطر",
      "en": "When you see the rain",
      "bn": "বৃষ্টি দেখলে",
      "de": "Wenn du den Regen siehst",
      "es": "Al ver la lluvia",
      "fr": "Quand tu vois la pluie",
      "ms": "Ketika melihat hujan",
      "ru": "Когда видишь дождь",
      "tr": "Yağmuru görünce",
      "ur": "بارش دیکھ کر",
    },
    meanings: {
      "en": CardMeaning(
        "O Allah! Let it be a strong fruitful rain.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "হে আল্লাহ! একে উপকারী বৃষ্টি করুন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "O Allah, lass es einen nützlichen Regen sein.",
        Review.draft,
      ),
      "es": CardMeaning(
        "¡Oh Al-lah! Que sea una lluvia beneficiosa.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Ô Allah, fais-en une pluie bénéfique.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Ya Allah, jadikanlah ia hujan yang bermanfaat.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "О Аллах, пусть это будет полезный дождь.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah’ım! Bunu faydalı bir yağmur eyle.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اے اللہ! اسے نفع بخش بارش بنا دے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "66b",
    arabic: "مُطِرْنَا بِفَضْلِ اللَّهِ وَرَحْمَتِهِ",
    sourceLineAr: "متفق عليه",
    sourceLineEn: "al-Bukhari and Muslim",
    kind: WordingKind.hadith,
    grading: "Sahih (agreed upon)",
    about: {
      "ar": "بعد نزول المطر",
      "en": "After the rain",
      "bn": "বৃষ্টির পরে",
      "de": "Nach dem Regen",
      "es": "Después de la lluvia",
      "fr": "Après la pluie",
      "ms": "Selepas hujan",
      "ru": "После дождя",
      "tr": "Yağmurdan sonra",
      "ur": "بارش کے بعد",
    },
    meanings: {
      "en": CardMeaning(
        "We were given rain by the grace of Allah and His mercy.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "আল্লাহর অনুগ্রহ ও তাঁর রহমতে আমাদের ওপর বৃষ্টি হয়েছে।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Durch die Huld Allahs und Seine Barmherzigkeit haben wir Regen bekommen.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Hemos recibido la lluvia por el favor de Al-lah y Su misericordia.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Nous avons reçu la pluie par la grâce d’Allah et Sa miséricorde.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Kami dikurniakan hujan dengan limpah kurnia Allah dan rahmat-Nya.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Нам был ниспослан дождь по щедрости Аллаха и Его милости.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah’ın lütfu ve rahmetiyle bize yağmur yağdı.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اللہ کے فضل اور اس کی رحمت سے ہم پر بارش ہوئی۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "67",
    arabic: "اللَّهُمَّ أَهْلِلْهُ عَلَيْنَا بِالْيُمْنِ وَالإِيمَانِ وَالسَّلاَمَةِ وَالإِسْلاَمِ رَبِّي وَرَبُّكَ اللَّهُ",
    sourceLineAr: "رواه الترمذي ٣٤٥١",
    sourceLineEn: "al-Tirmidhi 3451",
    kind: WordingKind.hadith,
    grading: "Hasan gharib (al-Tirmidhi); sahih (al-Albani); weak (Zubair Ali Zai)",
    about: {
      "ar": "عند رؤية الهلال",
      "en": "When you see the crescent",
      "bn": "নতুন চাঁদ দেখলে",
      "de": "Wenn du die Mondsichel siehst",
      "es": "Al ver la luna creciente",
      "fr": "Quand tu vois le croissant",
      "ms": "Ketika melihat anak bulan",
      "ru": "Когда видишь молодой месяц",
      "tr": "Hilali görünce",
      "ur": "نیا چاند دیکھ کر",
    },
    meanings: {
      "en": CardMeaning(
        "O Allah, bring it over us with blessing and faith, and security and Islam. My Lord and your Lord is Allah.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "হে আল্লাহ! একে আমাদের ওপর উদিত করুন বরকত ও ঈমান, নিরাপত্তা ও ইসলামের সাথে। আমার রব ও তোমার রব আল্লাহ।",
        Review.draft,
      ),
      "de": CardMeaning(
        "O Allah, lass ihn über uns aufgehen mit Segen und Glauben, mit Sicherheit und Islam. Mein Herr und dein Herr ist Allah.",
        Review.draft,
      ),
      "es": CardMeaning(
        "¡Oh Al-lah! Haz que aparezca sobre nosotros con bendición y fe, con seguridad e islam. Mi Señor y tu Señor es Al-lah.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Ô Allah, fais-le apparaître sur nous avec la bénédiction et la foi, la sécurité et l’islam. Mon Seigneur et ton Seigneur est Allah.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Ya Allah, terbitkanlah ia ke atas kami dengan keberkatan dan iman, kesejahteraan dan Islam. Tuhanku dan Tuhanmu ialah Allah.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "О Аллах, пусть он взойдёт над нами с благодатью и верой, с благополучием и исламом. Мой Господь и твой Господь — Аллах.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah’ım! Onu üzerimize bereket ve imanla, selamet ve İslam’la doğur. Benim Rabbim de senin Rabbin de Allah’tır.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اے اللہ! اسے ہم پر برکت اور ایمان، سلامتی اور اسلام کے ساتھ طلوع فرما۔ میرا رب اور تیرا رب اللہ ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "68",
    arabic: "سُبْحَانَ الَّذِي يُسَبِّحُ الرَّعْدُ بِحَمْدِهِ وَالْمَلائِكَةُ مِنْ خِيفَتِهِ",
    sourceLineAr: "الأدب المفرد ٧٢٣",
    sourceLineEn: "al-Adab al-Mufrad 723",
    kind: WordingKind.athar,
    grading: "Athar, sahih chain (an-Nawawi, al-Albani)",
    quotedPartOf: true,
    about: {
      "ar": "كان ابن الزبير رضي الله عنهما يقولها إذا سمع الرعد",
      "en": "The Companion Ibn az-Zubayr, on hearing thunder",
      "bn": "সাহাবি ইবনুয যুবাইর রা., বজ্রধ্বনি শুনলে",
      "de": "Der Gefährte Ibn az-Zubair, wenn er Donner hörte",
      "es": "El compañero Ibn az-Zubair, al oír el trueno",
      "fr": "Le Compagnon Ibn az-Zubayr, en entendant le tonnerre",
      "ms": "Sahabat Ibn az-Zubair, ketika mendengar guruh",
      "ru": "Сподвижник Ибн аз-Зубайр — услышав гром",
      "tr": "Sahabi İbnü’z-Zübeyr, gök gürültüsünü duyunca",
      "ur": "صحابی ابن الزبیر رضی اللہ عنہما، گرج سن کر",
    },
    meanings: {
      "en": CardMeaning(
        "Glory be to Him whom the thunder glorifies with His praise, and the angels too, out of fear of Him.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "পবিত্র সেই সত্তা, বজ্র যাঁর প্রশংসাসহ পবিত্রতা ঘোষণা করে এবং ফেরেশতাগণও তাঁর ভয়ে।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Gepriesen sei Er, Den der Donner mit Seinem Lob preist und auch die Engel aus Furcht vor Ihm.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Gloria a Aquel a Quien el trueno glorifica con Su alabanza, y también los ángeles, por temor a Él.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Gloire à Celui que le tonnerre glorifie par Sa louange, ainsi que les anges, par crainte de Lui.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Maha Suci Dia yang guruh bertasbih dengan memuji-Nya, dan para malaikat juga kerana takut kepada-Nya.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Пречист Тот, Кого гром прославляет хвалой, и ангелы тоже — из страха перед Ним.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Gök gürültüsünün hamd ile, meleklerin de korkusundan tesbih ettiği Allah her eksiklikten uzaktır.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "پاک ہے وہ ذات جس کی گرج حمد کے ساتھ تسبیح کرتی ہے اور فرشتے بھی اس کے خوف سے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "69",
    arabic: "إِذَا مَرِضَ الْعَبْدُ أَوْ سَافَرَ كُتِبَ لَهُ مِثْلُ مَا كَانَ يَعْمَلُ مُقِيمًا صَحِيحًا",
    sourceLineAr: "رواه البخاري ٢٩٩٦",
    sourceLineEn: "al-Bukhari 2996",
    kind: WordingKind.hadith,
    grading: "Sahih",
    meanings: {
      "en": CardMeaning(
        "If a person falls ill or travels, he shall be credited with whatever good deeds he used to perform while being at home and in good health.",
        Review.hadeethEnc,
      ),
      "bn": CardMeaning(
        "যখন বান্দা অসুস্থ হয় কিংবা সফরে থাকে, তখন তার জন্য তা-ই লেখা হয়, যা সে স্বগৃহে অবস্থানকালে সুস্থ অবস্থায় আমল করত।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Erkrankt der Diener oder verreist, erhält er denselben Lohn gutgeschrieben wie für das, was er zu tun pflegte, als er gesund und sesshaft war.",
        Review.hadeethEnc,
      ),
      "es": CardMeaning(
        "Cuando un siervo se enferma o viaja, se le sigue registrando lo que hacía cuando estaba en su lugar de residencia y gozaba de salud.",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Lorsque le serviteur est malade ou en voyage, il lui est écrit l'équivalent de ce qu'il faisait lorsqu'il était résident et en bonne santé !",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Apabila seorang hamba sakit atau dalam perjalanan, maka akan dicatatkan untuknya (pahala) seumpama amalan yang biasa dilakukannya ketika dia menetap dan sihat.",
        Review.hadeethEnc,
      ),
      "ru": CardMeaning(
        "Когда раб Аллаха болеет или находится в пути, ему записывается совершение того же, что он обычно делал в месте постоянного проживания, будучи здоровым.",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Bir kimse hastalanır veya yolculuğa çıktığından dolayı sürekli yaptığı ibadetleri yapamazsa, sağlıklı ve mukim iken yaptığı amellerin sevabı gibi kendisine sevap yazılır.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "بندہ جب بیمار ہوتا ہے یا سفر کرتا ہے، تو اس کے لیے ان عبادتوں کا ثواب لکھ دیا جاتا ہے، جنھیں وہ حالتِ اقامت یا صحت میں ادا کیا کرتا تھا۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "70",
    arabic: "اللَّهُمَّ اكْفِنِي بِحَلاَلِكَ عَنْ حَرَامِكَ، وَأَغْنِنِي بِفَضْلِكَ عَمَّنْ سِوَاكَ",
    sourceLineAr: "رواه الترمذي ٣٥٦٣",
    sourceLineEn: "al-Tirmidhi 3563",
    kind: WordingKind.hadith,
    grading: "Hasan (al-Tirmidhi, al-Albani)",
    meanings: {
      "en": CardMeaning(
        "O Allah, suffice me with what You have made lawful against what You have made unlawful, and make me with Your bounty in no need of anyone besides You.",
        Review.hadeethEnc,
      ),
      "bn": CardMeaning(
        "হে আল্লাহ! তোমার হালালের মাধ্যমে আমাকে তোমার হারাম হতে বিরত রাখ বা দূরে রাখ এবং তোমার দয়ায় তুমি ব্যতীত অন্যের মুখাপেক্ষী হওয়া হতে আমাকে আত্মনির্ভরশীল কর।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "O Allah, lass mir das von Dir Erlaubte genügen, sodass ich das von Dir Verbotene nicht brauche, und mache mich durch Deine Huld unabhängig von allen außer Dir.",
        Review.draft,
      ),
      "es": CardMeaning(
        "¡Oh Al-lah! Haz que me baste lo que has hecho lícito y no necesite lo que has prohibido, y por Tu favor haz que no necesite a nadie más que a Ti.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Ô Allah, fais que ce que Tu as rendu licite me suffise et me détourne de ce que Tu as interdit, et par Ta grâce, fais que je n’aie besoin de personne d’autre que Toi.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Ya Allah, cukupkanlah aku dengan yang halal daripada-Mu sehingga aku tidak memerlukan yang haram, dan kayakanlah aku dengan kurniaan-Mu sehingga aku tidak memerlukan selain-Mu.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "О Аллах, даруй мне достаточно дозволенного Тобою, дабы мне не было потребности в запрещённом Тобою, и избавь меня по милости Твоей от потребности в ком-либо, кроме Тебя.",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Allah’ım! Helalinle yetindirerek beni haramından koru ve lütfunla beni Senden başkasına muhtaç etme.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اے اللہ! جن اشیاء کو تو نے حرام کیا ان سے بچاتے ہوئے اپنی حلال کردہ اشیاء کو میرے لیے کافی کر دے اور اپنے فضل سے مجھے اپنے سوا ہر کسی سے بے نیاز کردے۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "71",
    arabic: "لَلَّهُ أَرْحَمُ بِعِبَادِهِ مِنْ هَذِهِ بِوَلَدِهَا",
    sourceLineAr: "متفق عليه",
    sourceLineEn: "al-Bukhari and Muslim",
    kind: WordingKind.hadith,
    grading: "Sahih (agreed upon)",
    about: {
      "ar": "قالها النبي ﷺ حين رأى أمًّا تضمّ صبيًّا",
      "en": "The Prophet ﷺ, on seeing a mother hold a child",
      "bn": "নবী ﷺ, এক মাকে শিশু বুকে জড়াতে দেখে",
      "de": "Der Prophet ﷺ, als eine Mutter ein Kind an sich drückte",
      "es": "El Profeta ﷺ, al ver a una madre abrazar a un niño",
      "fr": "Le Prophète ﷺ, en voyant une mère serrer un enfant",
      "ms": "Nabi ﷺ, ketika melihat seorang ibu mendakap anak",
      "ru": "Пророк ﷺ — увидев мать, прижавшую ребёнка",
      "tr": "Peygamber ﷺ, çocuğu bağrına basan bir anneyi görünce",
      "ur": "نبی ﷺ، ایک ماں کو بچہ سینے سے لگاتے دیکھ کر",
    },
    meanings: {
      "en": CardMeaning(
        "Indeed, Allah is more merciful to His servants than this [woman] is to her child.",
        Review.hadeethEnc,
      ),
      "bn": CardMeaning(
        "এ স্ত্রীলোকটি তার সন্তানের উপর যতটা দয়ালু, আল্লাহ তাঁর বান্দার উপর তার চেয়েও অনেক বেশি দয়ালু।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Wahrlich, Allah ist barmherziger zu Seinen Dienern als diese Frau zu ihrem Kind.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Al-lah es más misericordioso con sus siervos que esa mujer con su hijo.",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Certes, Allah est plus miséricordieux envers Ses serviteurs que cette femme envers son enfant.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Sesungguhnya Allah lebih penyayang terhadap hamba-hamba-Nya daripada wanita ini terhadap anaknya.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Поистине, Аллах сострадательнее и милостивее к Своим рабам, чем эта женщина к своему ребёнку.",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Allah’ın kullarına olan merhameti, bu kadının çocuğuna olan merhametinden daha büyüktür.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "بے شک اللہ اپنے بندوں پر اس سے زیادہ مہربان ہے جتنی یہ عورت اپنے بچے پر مہربان ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "72",
    arabic: "اللَّهُمَّ إِنِّي أَسْتَخِيرُكَ بِعِلْمِكَ وَأَسْتَقْدِرُكَ بِقُدْرَتِكَ، وَأَسْأَلُكَ مِنْ فَضْلِكَ الْعَظِيمِ",
    sourceLineAr: "رواه البخاري ٦٣٨٢",
    sourceLineEn: "al-Bukhari 6382",
    kind: WordingKind.hadith,
    grading: "Sahih",
    quotedPartOf: true,
    about: {
      "ar": "أول دعاء الاستخارة، بعد صلاة ركعتين",
      "en": "The opening of the istikharah du’a, after two rak’ahs",
      "bn": "ইস্তিখারার দোয়ার শুরু, দুই রাকাত সালাতের পর",
      "de": "Beginn des Istikhara-Bittgebets, nach zwei Rakʿas",
      "es": "Inicio de la súplica de la istijara, tras dos rakas",
      "fr": "Début de l’invocation de l’istikhara, après deux rak‘as",
      "ms": "Permulaan doa istikharah, selepas dua rakaat",
      "ru": "Начало мольбы истихара, после двух ракаатов",
      "tr": "İstihare duasının başı, iki rekât namazdan sonra",
      "ur": "دعائے استخارہ کی ابتدا، دو رکعت نماز کے بعد",
    },
    meanings: {
      "en": CardMeaning(
        "O Allah, I consult You for Your knowledge, and I seek strength from You for Your power, and I ask You of Your great bounty.",
        Review.hadeethEnc,
      ),
      "bn": CardMeaning(
        "হে আল্লাহ! নিশ্চয় আমি আপনার নিকট আপনার ইলমের উসিলায় কল্যাণ প্রার্থনা করছি। আপনার কুদরতের উসিলায় শক্তি প্রার্থনা করছি এবং আপনার বিরাট অনুগ্রহ থেকে ভিক্ষা যাচনা করছি।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "O Allah, ich bitte Dich durch Dein Wissen um das Beste, ich bitte Dich durch Deine Macht um Kraft, und ich bitte Dich um etwas von Deiner gewaltigen Huld.",
        Review.draft,
      ),
      "es": CardMeaning(
        "¡Oh Al-lah! Te pido por Tu conocimiento que me guíes a lo mejor, Te pido fuerza por Tu poder, y Te pido de Tu inmenso favor.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Ô Allah, je Te demande par Ta science de me guider vers le meilleur, je Te demande la force par Ta puissance, et je Te demande de Ta grâce immense.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Ya Allah, sesungguhnya aku memohon pilihan yang terbaik dengan ilmu-Mu, aku memohon kemampuan dengan kekuasaan-Mu, dan aku memohon daripada limpah kurnia-Mu yang agung.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "О, Аллах! Поистине, я прошу Тебя о благе через Твоё знание и о способности через Твоё Могущество и прошу из Твоей великой милости.",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Allah’ım! Senin ilmine güvenerek senden hayırlısını istiyor ve senin kudretine sığınarak senden güç diliyorum. Senin o muazzam lütfundan ihsan buyurmanı niyaz ederim.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "اے اللہ ! میں تجھ سے بھلائی مانگتا ہوں تیرے علم کے واسطہ سے، تجھ سے قدرت مانگتا ہوں تیری قدرت کے واسطہ سے اور تیرا فضلِ عظیم چاہتا ہوں۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "73",
    arabic: "إِنَّ الْعَيْنَ تَدْمَعُ، وَالْقَلْبَ يَحْزَنُ، وَلاَ نَقُولُ إِلاَّ مَا يَرْضَى رَبُّنَا",
    sourceLineAr: "رواه البخاري ١٣٠٣",
    sourceLineEn: "al-Bukhari 1303",
    kind: WordingKind.hadith,
    grading: "Sahih",
    quotedPartOf: true,
    about: {
      "ar": "قالها النبي ﷺ عند وفاة ابنه إبراهيم",
      "en": "The Prophet ﷺ, when his son Ibrahim was dying",
      "bn": "নবী ﷺ, তাঁর ছেলে ইবরাহিমের মৃত্যুর সময়",
      "de": "Der Prophet ﷺ, als sein Sohn Ibrahim starb",
      "es": "El Profeta ﷺ, cuando moría su hijo Ibrahim",
      "fr": "Le Prophète ﷺ, à la mort de son fils Ibrahim",
      "ms": "Nabi ﷺ, ketika kewafatan putera baginda Ibrahim",
      "ru": "Пророк ﷺ — когда умирал его сын Ибрахим",
      "tr": "Peygamber ﷺ, oğlu İbrahim vefat ederken",
      "ur": "نبی ﷺ، اپنے بیٹے ابراہیم کی وفات پر",
    },
    meanings: {
      "en": CardMeaning(
        "Indeed, the eyes shed tears and the heart is grieved, and we do not say except what pleases our Lord.",
        Review.hadeethEnc,
      ),
      "bn": CardMeaning(
        "চোখ অশ্রুপাত করছে এবং অন্তর দুঃখিত হচ্ছে, তবে আমরা সে কথাই বলব, যা আল্লাহকে সন্তুষ্ট করবে।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Das Auge weint und das Herz ist traurig, doch wir sagen nur, was unserem Herrn gefällt.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Ciertamente el ojo derrama lágrimas y el corazón se entristece, y no decimos sino lo que satisface a nuestro Señor.",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "L’œil pleure, le cœur s’attriste, mais nous ne disons que ce qui satisfait notre Seigneur !",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Sesungguhnya mata menitiskan air mata dan hati berasa sedih, dan kami tidak mengucapkan melainkan apa yang diredai Tuhan kami.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Поистине, глаза плачут, а сердце печалится, но мы не говорим ничего, кроме угодного нашему Господу!",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Şüphesiz göz ağlar, kalp de mahzun olur. Biz ise, Rabbimizin razı olacağı sözden başka söz söylemeyiz.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "آنکھوں سے آنسو جاری ہیں اور دل غم سے نڈھال ہے پر زبان سے ہم وہی کہیں گے جو ہمارے پروردگار کو پسند ہے۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "74",
    arabic: "إِنَّ الرَّجُلَ لَتُرْفَعُ دَرَجَتُهُ فِي الْجَنَّةِ فَيَقُولُ أَنَّى هَذَا فَيُقَالُ بِاسْتِغْفَارِ وَلَدِكَ لَكَ",
    sourceLineAr: "رواه ابن ماجه ٣٦٦٠",
    sourceLineEn: "Ibn Majah 3660",
    kind: WordingKind.hadith,
    grading: "Hasan (al-Albani, Zubair Ali Zai); graders differ",
    meanings: {
      "en": CardMeaning(
        "A man will be raised in rank in Paradise and will say, “Where is this from?” It will be said, “From your child’s prayer for your forgiveness.”",
        Review.draft,
      ),
      "bn": CardMeaning(
        "জান্নাতে মানুষের মর্যাদা উঁচু করা হবে। তখন সে বলবে, ‘এটা কোথা থেকে?’ বলা হবে, ‘তোমার জন্য তোমার সন্তানের ক্ষমা প্রার্থনার কারণে।’",
        Review.draft,
      ),
      "de": CardMeaning(
        "Ein Mann wird im Paradies im Rang erhöht und sagt: „Woher kommt das?“ Da wird gesagt: „Weil dein Kind für dich um Vergebung gebeten hat.“",
        Review.draft,
      ),
      "es": CardMeaning(
        "A un hombre se le elevará de grado en el Paraíso y dirá: «¿De dónde viene esto?». Se le dirá: «Del perdón que tu hijo pidió para ti».",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Un homme sera élevé en degré au Paradis et dira : « D’où cela vient-il ? » On lui dira : « Du pardon que ton enfant a demandé pour toi. »",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Seseorang akan diangkat darjatnya di syurga, lalu dia bertanya, “Dari manakah ini?” Maka dikatakan, “Dengan istighfar anakmu untukmu.”",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Человеку будет возвышена степень в Раю, и он спросит: «Откуда это?» Ему скажут: «Благодаря тому, что твой ребёнок просил для тебя прощения».",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Kişinin cennetteki derecesi yükseltilir, o da “Bu nereden?” der. Ona, “Çocuğunun senin için bağışlanma dilemesi sayesinde” denilir.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "جنت میں آدمی کا درجہ بلند کیا جائے گا تو وہ کہے گا: ”یہ کہاں سے ہے؟“ کہا جائے گا: ”تمہارے لیے تمہاری اولاد کے استغفار کی وجہ سے۔“",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "75",
    arabic: "اللَّهُمَّ اغْفِرْ لَهُ وَارْحَمْهُ وَعَافِهِ وَاعْفُ عَنْهُ وَأَكْرِمْ نُزُلَهُ وَوَسِّعْ مُدْخَلَهُ",
    sourceLineAr: "رواه مسلم ٩٦٣",
    sourceLineEn: "Muslim 963",
    kind: WordingKind.hadith,
    grading: "Sahih",
    quotedPartOf: true,
    about: {
      "ar": "من دعاء صلاة الجنازة",
      "en": "From the du’a of the funeral prayer",
      "bn": "জানাজার সালাতের দোয়া থেকে",
      "de": "Aus dem Bittgebet des Totengebets",
      "es": "De la súplica de la oración fúnebre",
      "fr": "De l’invocation de la prière funéraire",
      "ms": "Daripada doa solat jenazah",
      "ru": "Из мольбы погребальной молитвы",
      "tr": "Cenaze namazının duasından",
      "ur": "نمازِ جنازہ کی دعا سے",
    },
    meanings: {
      "en": CardMeaning(
        "O Allah! Forgive him, have mercy upon him, give him peace and absolve him. Receive him with honour and make his grave spacious.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "হে আল্লাহ! তাকে ক্ষমা করুন, তার প্রতি রহম করুন, তাকে নিরাপদ রাখুন ও মার্জনা করুন, তার আতিথেয়তা সম্মানজনক করুন এবং তার প্রবেশস্থল প্রশস্ত করুন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "O Allah, vergib ihm, erbarme Dich seiner, bewahre ihn und verzeihe ihm; nimm ihn ehrenvoll auf und mache seinen Eingang weit.",
        Review.draft,
      ),
      "es": CardMeaning(
        "¡Oh Al-lah! Perdónalo, ten misericordia de él, dale bienestar y absuélvelo; acógelo con honor y ensancha su entrada.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Ô Allah, pardonne-lui, fais-lui miséricorde, préserve-le et absous-le ; accueille-le avec honneur et élargis son entrée.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Ya Allah, ampunilah dia, rahmatilah dia, sejahterakanlah dia dan maafkanlah dia; muliakanlah tempat singgahnya dan luaskanlah tempat masuknya.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "О Аллах, прости его, помилуй его, избавь его от мучений и извини его; окажи ему достойный приём и сделай его могилу просторной.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Allah’ım! Onu bağışla, ona merhamet et, ona afiyet ver ve onu affet; onu ikramla karşıla ve kabrini genişlet.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "اے اللہ! اسے بخش دے، اس پر رحم فرما، اسے عافیت دے اور اسے معاف کر دے، اس کی باعزت مہمانی فرما اور اس کی قبر کشادہ کر دے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "75b",
    arabic: "اللَّهُمَّ اغْفِرْ لِحَيِّنَا وَمَيِّتِنَا، وَصَغِيرِنَا وَكَبِيرِنَا، وَذَكَرِنَا وَأُنْثَانَا، وَشَاهِدِنَا وَغَائِبِنَا",
    sourceLineAr: "رواه أبو داود ٣٢٠١",
    sourceLineEn: "Abu Dawud 3201",
    kind: WordingKind.hadith,
    grading: "Sahih (HadeethEnc)",
    quotedPartOf: true,
    about: {
      "ar": "من دعاء صلاة الجنازة",
      "en": "From the du’a of the funeral prayer",
      "bn": "জানাজার সালাতের দোয়া থেকে",
      "de": "Aus dem Bittgebet des Totengebets",
      "es": "De la súplica de la oración fúnebre",
      "fr": "De l’invocation de la prière funéraire",
      "ms": "Daripada doa solat jenazah",
      "ru": "Из мольбы погребальной молитвы",
      "tr": "Cenaze namazının duasından",
      "ur": "نمازِ جنازہ کی دعا سے",
    },
    meanings: {
      "en": CardMeaning(
        "O Allah, forgive those of us who are living and those of us who are dead, those of us who are young and those who are old, those of us who are males and those who are females, and those of us who are present and those who are absent.",
        Review.hadeethEnc,
      ),
      "bn": CardMeaning(
        "হে আল্লাহ! আমাদের জীবিত-মৃত, ছোট-বড়, নারী-পুরুষ, উপস্থিত ও অনুপস্থিত নির্বিশেষে সকলকে ক্ষমা করুন।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "O Allah, vergib unseren Lebenden und unseren Toten, unseren Jungen und unseren Alten, unseren Männern und unseren Frauen, unseren Anwesenden und unseren Abwesenden.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Al-lah, perdona tanto a nuestros vivos como a nuestros muertos, a nuestros pequeños y a nuestros mayores, a nuestros varones y a nuestras hembras, a los presentes y a los ausentes.",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Ô Allah ! Pardonne à ceux parmi nous qui sont encore vivants ainsi qu'à nos morts, à nos jeunes ainsi qu'à nos personnes âgées, à nos hommes ainsi qu'à nos femmes, aux personnes présentes ainsi qu'à celles qui sont absentes.",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Ya Allah, ampunilah yang hidup dan yang mati antara kami, yang kecil dan yang besar, yang lelaki dan yang perempuan, yang hadir dan yang tidak hadir.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "О Аллах, прости нашим живым и мёртвым, малым и старым, мужчинам и женщинам, присутствующим и отсутствующим.",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Allahım! Dirilerimizi ve ölülerimizi, küçüklerimizi ve büyüklerimizi, erkeklerimizi ve kadınlarımızı, burada bulunanlarımızı ve bulunmayanlarımızı bağışla!",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "اے اللہ! ہمارے زندہ اور مردہ کو، ہمارے چھوٹے اور بڑے کو، ہمارے مردوں اور عورتوں کو، ہمارے حاضر اور غائب سب کو بخش دے۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "76",
    arabic: "يُقَالُ لِصَاحِبِ الْقُرْآنِ اقْرَأْ وَارْتَقِ وَرَتِّلْ كَمَا كُنْتَ تُرَتِّلُ فِي الدُّنْيَا فَإِنَّ مَنْزِلَكَ عِنْدَ آخِرِ آيَةٍ تَقْرَؤُهَا",
    sourceLineAr: "رواه أبو داود ١٤٦٤ والترمذي ٢٩١٤",
    sourceLineEn: "Abu Dawud 1464, al-Tirmidhi 2914",
    kind: WordingKind.hadith,
    grading: "Hasan sahih (al-Tirmidhi, al-Albani)",
    meanings: {
      "en": CardMeaning(
        "It will be said to the one devoted to the Qur’an: Read, ascend, and recite with deliberation as you used to recite in the world. Your rank will be at the last verse you recite.",
        Review.hadeethEnc,
      ),
      "bn": CardMeaning(
        "কুরআনের ধারককে বলা হবে: তুমি পাঠ কর এবং উপরে উঠতে থাক। তারতীল সহকারে সুন্দর করে পাঠ করবে যেভাবে তুমি দুনিয়াতে তারতীল সহকারে সুন্দর করে পাঠ করতে। নিশ্চয় তোমার সর্বশেষ পাঠকৃত আয়াতের স্থানেই তোমার আবাসস্থল।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Es wird zum Träger/Gefährten des Quran gesagt: ›Lies, steige empor und rezitiere, wie du im Diesseits zu rezitieren pflegtest, denn deine Stufe ist beim letzten Vers, den du liest.‹",
        Review.hadeethEnc,
      ),
      "es": CardMeaning(
        "Se le dirá al devoto del Corán: Lee, asciende y recita como solías recitar en el mundo. Tu rango estará en el último verso que recites.",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "On dira au compagnon du Coran : \"Lis et monte ! Récite comme tu récitais en ce bas monde ! Ta position sera là où tu te trouves lors du dernier verset que tu récites !\"",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Dikatakan kepada sahabat al-Quran: Bacalah dan naiklah, serta bacalah al-Quran dengan tartil sepertimana kamu membacanya dengan tartil di dunia. Sesungguhnya kedudukanmu adalah pada ayat terakhir yang kamu baca.",
        Review.hadeethEnc,
      ),
      "ru": CardMeaning(
        "Знающему Коран будет сказано [в Судный день]: “Читай и возвышайся. Читай размеренно и хорошо, как читал ты в земной жизни, и место твоё будет там, где прочтёшь ты последний аят”.",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Her zaman Kur’an okuyan kimseye: Oku ve yüksel, dünyada tertil ile okuduğun gibi burada da tertil ile oku. Şüphesiz senin merteben, okuduğun son ayete kadardır, denilecektir.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "صاحب قرآن سے کہا جائے گا کہ پڑھتا جا اور چڑھتا جا اور اسی طرح ٹھہر ٹھہر کر پڑھ، جیسے کہ دنیا میں پڑھا کرتا تھا۔ جہاں آخری آیت ختم کرے گا، وہیں تیری منزل ہوگی۔",
        Review.hadeethEnc,
      ),
    },
  ),
  CardWording(
    id: "77",
    arabic: "مَنْ حَجَّ لِلهِ فَلَمْ يَرْفُثْ وَلَمْ يَفْسُقْ رَجَعَ كَيَوْمِ وَلَدَتْهُ أُمُّهُ",
    sourceLineAr: "متفق عليه",
    sourceLineEn: "al-Bukhari and Muslim",
    kind: WordingKind.hadith,
    grading: "Sahih (agreed upon)",
    meanings: {
      "en": CardMeaning(
        "Whoever performs Hajj for Allah, and speaks no indecency and does no wrong, returns as he was on the day his mother gave birth to him.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "যে ব্যক্তি আল্লাহর উদ্দেশ্যে হজ্জ পালন করলো এবং অশালীন কথা-কর্ম ও গুনাহ থেকে বিরত রইল, সে এমনভাবে (নিষ্পাপ অবস্থায়) ফিরে যাবে, যেন তার মা তাকে ঐদিনে প্রসব করেছে।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Wer den Hadsch für Allah vollzieht und dabei weder Unzüchtiges noch Frevelhaftes tut, kehrt zurück wie an dem Tag, an dem seine Mutter ihn gebar.",
        Review.draft,
      ),
      "es": CardMeaning(
        "Quien peregrina por Al-lah y no comete obscenidades ni transgresiones vuelve a su hogar como su madre lo dio a luz (libre de pecado).",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Quiconque accomplit le Hajj pour Allah, sans indécence ni désobéissance, revient comme au jour où sa mère l’a mis au monde.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Sesiapa yang mengerjakan haji kerana Allah dan tidak berkata buruk, dan tidak melakukan maksiat, maka dia kembali seperti hari dilahirkan oleh ibunya.",
        Review.hadeethEnc,
      ),
      "ru": CardMeaning(
        "Кто совершил хадж ради Аллаха, не совершая ничего непристойного и греховного, тот вернётся таким [же чистым от грехов], каким был он в тот день, когда его родила мать.",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "Kim Allah için hacceder de rafesten uzak durur ve büyük günah işlemezse, hacdan annesinden doğduğu günkü gibi (günahsız) olarak döner.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "جس نے اللہ کے لیے حج کیا اور اس میں نہ کوئی بے حیائی کی اور نہ گناہ، وہ ایسے لوٹتا ہے جیسے اس دن تھا جس دن اس کی ماں نے اسے جنا تھا۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "78",
    arabic: "إِنَّكَ لَنْ تَدَعَ شَيْئًا لِلَّهِ عَزَّ وَجَلَّ إِلَّا بَدَّلَكَ اللَّهُ بِهِ مَا هُوَ خَيْرٌ لَكَ مِنْهُ",
    sourceLineAr: "رواه أحمد ٢٣٠٧٤",
    sourceLineEn: "Ahmad 23074",
    kind: WordingKind.hadith,
    grading: "Sahih chain (Arna'ut, al-Albani)",
    meanings: {
      "en": CardMeaning(
        "You will not leave anything for the sake of Allah, the Mighty and Majestic, but that Allah will replace it for you with something better for you.",
        Review.draft,
      ),
      "bn": CardMeaning(
        "তুমি মহান ও পরাক্রমশালী আল্লাহর জন্য যা কিছুই ছেড়ে দেবে, আল্লাহ তার বদলে তোমাকে তোমার জন্য আরও উত্তম কিছু দেবেন।",
        Review.draft,
      ),
      "de": CardMeaning(
        "Du wirst nichts um Allahs willen, des Mächtigen und Erhabenen, aufgeben, ohne dass Allah es dir durch etwas ersetzt, das besser für dich ist.",
        Review.draft,
      ),
      "es": CardMeaning(
        "No dejarás nada por Al-lah, Poderoso y Majestuoso, sin que Al-lah te lo cambie por algo mejor para ti.",
        Review.draft,
      ),
      "fr": CardMeaning(
        "Tu ne délaisseras rien pour Allah, le Puissant et Majestueux, sans qu’Allah ne te le remplace par quelque chose de meilleur pour toi.",
        Review.draft,
      ),
      "ms": CardMeaning(
        "Sesungguhnya tidaklah engkau meninggalkan sesuatu kerana Allah Azza wa Jalla, melainkan Allah menggantikannya untukmu dengan sesuatu yang lebih baik bagimu.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Что бы ты ни оставил ради Аллаха, Могучего и Великого, Аллах непременно заменит тебе это тем, что лучше для тебя.",
        Review.draft,
      ),
      "tr": CardMeaning(
        "Azîz ve Celîl olan Allah için neyi bırakırsan bırak, Allah onun yerine sana mutlaka senin için daha hayırlısını verir.",
        Review.draft,
      ),
      "ur": CardMeaning(
        "تم اللہ عزوجل کے لیے جو چیز بھی چھوڑو گے، اللہ اس کے بدلے تمہیں وہ دے گا جو تمہارے لیے اس سے بہتر ہے۔",
        Review.draft,
      ),
    },
  ),
  CardWording(
    id: "79",
    arabic: "وَخَيْرُهُمَا الَّذِي يَبْدَأُ بِالسَّلَامِ",
    sourceLineAr: "متفق عليه",
    sourceLineEn: "al-Bukhari and Muslim",
    kind: WordingKind.hadith,
    grading: "Sahih (agreed upon)",
    quotedPartOf: true,
    meanings: {
      "en": CardMeaning(
        "The best of them is the one who starts by greeting the other.",
        Review.hadeethEnc,
      ),
      "bn": CardMeaning(
        "তাদের মধ্যে যে সর্বপ্রথম সালামের সূচনা করবে, সেই উত্তম ব্যক্তি।",
        Review.hadeethEnc,
      ),
      "de": CardMeaning(
        "Der Beste von diesen beiden ist derjenige, der mit dem Friedensgruß beginnt.",
        Review.hadeethEnc,
      ),
      "es": CardMeaning(
        "El mejor de los dos será el primero en saludar.",
        Review.hadeethEnc,
      ),
      "fr": CardMeaning(
        "Et le meilleur des deux est celui qui salue l’autre en premier.",
        Review.hadeethEnc,
      ),
      "ms": CardMeaning(
        "Dan yang terbaik antara keduanya ialah yang memulakan salam.",
        Review.draft,
      ),
      "ru": CardMeaning(
        "Лучшим из этих двоих окажется тот, кто первым поприветствует другого.",
        Review.hadeethEnc,
      ),
      "tr": CardMeaning(
        "O ikisinin en hayırlısı önce selam verendir.",
        Review.hadeethEnc,
      ),
      "ur": CardMeaning(
        "ان دونوں میں بہتر وہ شخص ہے، جو سلام میں پہل کر لے۔",
        Review.hadeethEnc,
      ),
    },
  ),
];
