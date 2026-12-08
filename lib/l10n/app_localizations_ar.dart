// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get onlyChannelsYou =>
      'لا يمكن إزالة إلا القنوات التي أضفتها. أخفِ هذه القناة بدلًا من ذلك.';

  @override
  String get music => 'موسيقى';

  @override
  String get nothingInThe => 'لا شيء في المكتبة يطابق ذلك.';

  @override
  String get chooseSongsOr => 'اختر أغاني أو مقاطع فيديو موسيقية.';

  @override
  String get blockChannel => 'قناة الفترة';

  @override
  String thisOverlapsOn(Object title, Object clash) {
    return 'يتداخل هذا مع «⁨$title⁩» (⁨$clash⁩) على القناة نفسها.';
  }

  @override
  String get chooseSomeShows => 'اختر برامج أو أفلامًا لتعرضها الفترة.';

  @override
  String nothingInThis(Object shortLabel) {
    return 'لا شيء في هذه التشكيلة مصنّف ⁨$shortLabel⁩ أو أعلى. اختر تصنيفًا أدنى أو برامج أخرى.';
  }

  @override
  String get theLineupsShows =>
      'برامج قائمة القنوات بلا حلقات. اختر برامج أخرى.';

  @override
  String get addAShow => 'أضف برنامجًا إلى قائمة القنوات.';

  @override
  String get chooseAChannel => 'اختر قناة.';

  @override
  String get theBlockHas => 'يجب أن تنتهي الفترة في وقت غير وقت بدايتها.';

  @override
  String get pickAtLeast => 'اختر يومًا واحدًا على الأقل.';

  @override
  String get giveTheBlock => 'أعطِ الفترة عنوانًا.';

  @override
  String get thisChannelDoesnt => 'ليست لهذه القناة فترات.';

  @override
  String get onlyShuffledChannels =>
      'لا يمكن إعادة الخلط إلا للقنوات المخلوطة.';

  @override
  String get chooseSomethingFor => 'اختر ما تعرضه القناة.';

  @override
  String get onlyChannelsYouAdded =>
      'لا يمكن تغيير ما تعرضه القناة إلا للقنوات التي أضفتها.';

  @override
  String get myChannel => 'قناتي';

  @override
  String get noneOfYour => 'تعذّر الوصول إلى أيٍّ من خوادمك.';

  @override
  String scanning(Object where) {
    return 'جارٍ فحص ⁨$where⁩…';
  }

  @override
  String get buildingChannels => 'جارٍ إنشاء القنوات…';

  @override
  String get notSignedIn => 'لم تسجّل الدخول.';

  @override
  String isAlreadyIn(Object name) {
    return '⁨$name⁩ موجود في هذا الملف الشخصي بالفعل';
  }

  @override
  String get thatServerIs => 'لم يعد ذلك الخادم في هذا الملف الشخصي';

  @override
  String get yourSessionExpired => 'انتهت جلستك. سجّل الدخول مرة أخرى.';

  @override
  String get m3uPlaylist => 'قائمة تشغيل M3U';

  @override
  String hasNoLive(Object serverName) {
    return 'لا توجد قنوات بث مباشر على ⁨$serverName⁩';
  }

  @override
  String couldntReach(Object serverName) {
    return 'تعذّر الوصول إلى ⁨$serverName⁩';
  }

  @override
  String liveTv(Object serverName) {
    return 'البث المباشر من ⁨$serverName⁩';
  }

  @override
  String liveTvIs(Object serverName) {
    return 'البث المباشر من ⁨$serverName⁩ مصدر بالفعل';
  }

  @override
  String get notSignedIn2 => 'لم تسجّل الدخول';

  @override
  String get newGroup => 'مجموعة جديدة';

  @override
  String get thisBackupIs =>
      'هذه النسخة الاحتياطية تالفة: تعذّرت قراءة أحد شعارات القنوات فيها.';

  @override
  String get thisBackupIsDamaged =>
      'هذه النسخة الاحتياطية تالفة: تعذّرت قراءة إعدادات تصدير البث المباشر فيها.';

  @override
  String thisBackupIsDamagedS(Object name, Object what) {
    return 'هذه النسخة الاحتياطية تالفة: تعذّرت قراءة ⁨$what⁩ الخاصة بـ⁨$name⁩.';
  }

  @override
  String get liveTvSources => 'مصادر البث المباشر';

  @override
  String thisBackupCant(Object problem) {
    return 'تعذّرت استعادة هذه النسخة الاحتياطية. ⁨$problem⁩';
  }

  @override
  String get thisBackupIsDamagedIts =>
      'هذه النسخة الاحتياطية تالفة: تعذّرت قراءة الملفات الشخصية فيها.';

  @override
  String get thisFileIs =>
      'هذا الملف أكبر من أن يكون نسخة احتياطية من Nightingale TV.';

  @override
  String get thisBackupWas =>
      'أُنشئت هذه النسخة الاحتياطية بإصدار أحدث من Nightingale TV.';

  @override
  String get thisFileIsnt =>
      'هذا الملف ليس نسخة احتياطية من Nightingale TV، أو أنه تالف.';

  @override
  String restoredTheBackup(Object toLocal) {
    return 'تمت استعادة النسخة الاحتياطية من ⁨$toLocal⁩.';
  }

  @override
  String couldntRestoreThe(Object e) {
    return 'تعذّرت استعادة النسخة الاحتياطية: ⁨$e⁩';
  }

  @override
  String couldntSaveA(Object e) {
    return 'تعذّر حفظ نسخة احتياطية أولًا: ⁨$e⁩';
  }

  @override
  String get automatic => 'تلقائي';

  @override
  String get nc1718 => 'NC-17 / 18 فما فوق';

  @override
  String get tvMaR => 'TV-MA / R فما فوق';

  @override
  String get tv14Pg => 'TV-14 / PG-13 فما فوق';

  @override
  String get off => 'إيقاف';

  @override
  String get nowAndThen => 'من حين لآخر';

  @override
  String get always => 'دائمًا';

  @override
  String get truncate => 'قطع';

  @override
  String get offlineImage => 'صورة عدم الاتصال';

  @override
  String get filler => 'مادة تعبئة';

  @override
  String get leastWatchedFirst => 'الأقل مشاهدة أولًا';

  @override
  String get shuffled => 'مخلوط';

  @override
  String get inOrderShows => 'بالترتيب (البرامج بالتناوب)';

  @override
  String get channelsWhereEverything =>
      'قنوات كل ما تعرضه، بما فيه الفترات، مصنّف TV-Y أو TV-Y7 أو TV-G أو G.';

  @override
  String get musicVideoAnd => 'قنوات الفيديو الموسيقي والراديو.';

  @override
  String get channelsThatPlay => 'قنوات تعرض أفلامًا بلا حلقات ولا موسيقى.';

  @override
  String get channelsFromYour => 'قنوات من مصادر البث المباشر لديك.';

  @override
  String get channelsYouMarked => 'قنوات وضعتها في المفضلة.';

  @override
  String get everyChannel => 'كل القنوات.';

  @override
  String get kids => 'أطفال';

  @override
  String get movies => 'أفلام';

  @override
  String get liveTv2 => 'البث المباشر';

  @override
  String get favorites => 'المفضلة';

  @override
  String get all => 'الكل';

  @override
  String get theAccentsAre => 'قيم ألوان التمييز: theme أو channel لكل منها.';

  @override
  String get thoseArentRetro => 'هذه ليست إعدادات المظهر القديم.';

  @override
  String get theOverlayTheme =>
      'سمة العناصر المعروضة هي standard أو vcr أو cableBox أو stationIdent.';

  @override
  String get theCrtEffect =>
      'تأثير CRT هو off أو softTube أو livingRoom أو arcade أو studioMonitor أو custom.';

  @override
  String get theSurroundImage => 'صورة الإطار اسم ملف.';

  @override
  String get theSurroundIs =>
      'الإطار هو black أو charcoal أو channel أو image.';

  @override
  String get thePictureShape => 'شكل الصورة هو original أو fill43 أو fit43.';

  @override
  String get channelColor => 'لون القناة';

  @override
  String get theme => 'السمة';

  @override
  String get stationIdent => 'شارة المحطة';

  @override
  String get cableBox => 'جهاز الكابل';

  @override
  String get vcr => 'جهاز الفيديو';

  @override
  String get standard => 'عادي';

  @override
  String get custom => 'مخصص';

  @override
  String get studioMonitor => 'شاشة الاستوديو';

  @override
  String get arcade => 'ألعاب الأركيد';

  @override
  String get livingRoom => 'غرفة المعيشة';

  @override
  String get softTube => 'أنبوب ناعم';

  @override
  String get customColorIs =>
      'اللون المخصص هو natural أو warm أو faded أو vivid.';

  @override
  String get customLinesIs => 'الخطوط المخصصة 240 أو 480.';

  @override
  String customIsOff(Object key) {
    return 'قيمة ⁨$key⁩ المخصصة هي off أو low أو medium أو high.';
  }

  @override
  String get thatIsntA => 'هذا ليس نمطًا مخصصًا.';

  @override
  String get vivid => 'زاهٍ';

  @override
  String get faded => 'باهت';

  @override
  String get warm => 'دافئ';

  @override
  String get natural => 'طبيعي';

  @override
  String get high => 'مرتفع';

  @override
  String get medium => 'متوسط';

  @override
  String get low => 'منخفض';

  @override
  String get image => 'صورة';

  @override
  String get charcoal => 'فحمي';

  @override
  String get black => 'أسود';

  @override
  String get n43Fit => 'احتواء 4:3';

  @override
  String get n43Fill => 'ملء 4:3';

  @override
  String get original => 'الأصلي';

  @override
  String get thisChannelIs => 'هذه القناة خارج البث';

  @override
  String get offAir => 'خارج البث';

  @override
  String get tail => 'تعبئة';

  @override
  String get postRoll => 'بعد العرض';

  @override
  String get midRoll => 'أثناء العرض';

  @override
  String get preRoll => 'قبل العرض';

  @override
  String get commercials => 'إعلانات';

  @override
  String get bumpers => 'فواصل تعريفية';

  @override
  String get pleaseStandBy => 'يُرجى الانتظار';

  @override
  String get offTheAir => 'خارج البث';

  @override
  String get wellBeRight => 'سنعود بعد قليل';

  @override
  String upNextAt(Object at) {
    return 'التالي في ⁨$at⁩';
  }

  @override
  String backOnThe(Object next, Object title) {
    return 'نعود إلى البث ⁨$next⁩ مع «⁨$title⁩»';
  }

  @override
  String get processor => 'المعالج';

  @override
  String get graphicsCardNvenc => 'بطاقة الرسومات (NVENC)';

  @override
  String get graphicsCardVaapi => 'بطاقة الرسومات (VAAPI)';

  @override
  String get signInTo =>
      'سجّل الدخول إلى هذا الملف الشخصي على التلفزيون لتصدير قنواته.';

  @override
  String get signInToThis =>
      'سجّل الدخول إلى هذا الملف الشخصي هنا لتصدير قنواته.';

  @override
  String portIsIn(Object port) {
    return 'المنفذ ⁨$port⁩ يستخدمه برنامج آخر. اختر منفذًا آخر، ثم حدّثه في Plex أو Jellyfin أو Emby.';
  }

  @override
  String anotherProfileAlready(Object port) {
    return 'يستخدم ملف شخصي آخر المنفذ ⁨$port⁩ بالفعل.';
  }

  @override
  String get pickAPort => 'اختر منفذًا بين 1024 و65535.';

  @override
  String get movie => 'فيلم';

  @override
  String backOnTheAir(Object start, Object title) {
    return 'نعود إلى البث ⁨$start⁩ مع «⁨$title⁩».';
  }

  @override
  String get images => 'الصور';

  @override
  String get couldNotRead =>
      'تعذّرت قراءة تلك الصورة. جرّب PNG أو JPG أو WebP أو SVG.';

  @override
  String get thatFileIs => 'هذا الملف ليس ملف SVG صالحًا.';

  @override
  String get thatImageIs =>
      'حجم تلك الصورة أكبر من 20 ميغابايت. اختر صورة أصغر.';

  @override
  String get other => 'أخرى';

  @override
  String get seasonsHolidays => 'المواسم والأعياد';

  @override
  String get newsWeather => 'الأخبار والطقس';

  @override
  String get sports => 'رياضة';

  @override
  String get genres => 'الأنواع';

  @override
  String get kidsFamily => 'الأطفال والعائلة';

  @override
  String get tvMovies => 'التلفزيون والأفلام';

  @override
  String get theServerWould => 'رفض الخادم تحويل هذا العنصر.';

  @override
  String get theServerHas =>
      'ليست لدى الخادم نسخة قابلة للتشغيل من هذا العنصر.';

  @override
  String get externalLabel => 'خارجية';

  @override
  String get scanningChannelSources => 'جارٍ فحص مصادر القنوات…';

  @override
  String didNotAnswer(Object serverUrl) {
    return 'لم يستجب ⁨$serverUrl⁩ كما يستجيب خادم Jellyfin.';
  }

  @override
  String noJellyfinServer(Object serverUrl, Object message) {
    return 'لم يُعثر على خادم Jellyfin في ⁨$serverUrl⁩. ⁨$message⁩';
  }

  @override
  String serverErrorOn(Object statusCode, Object path) {
    return 'خطأ في الخادم ⁨$statusCode⁩ في ⁨$path⁩.';
  }

  @override
  String get wrongUsernameOr =>
      'اسم المستخدم أو كلمة المرور غير صحيحة، أو انتهت الجلسة.';

  @override
  String couldNotReach(Object e) {
    return 'تعذّر الوصول إلى الخادم (⁨$e⁩).';
  }

  @override
  String get theServerTook => 'استغرق الخادم وقتًا طويلًا في الاستجابة.';

  @override
  String get theServerWouldNot => 'رفض الخادم تحويل هذه القناة.';

  @override
  String get musicVideo => 'فيديو موسيقي';

  @override
  String movie2(Object year) {
    return 'فيلم · ⁨$year⁩';
  }

  @override
  String get commercial => 'إعلان';

  @override
  String couldntReachThe(Object what) {
    return 'تعذّر الوصول إلى ⁨$what⁩';
  }

  @override
  String theIsToo(Object what) {
    return '⁨$what⁩ كبير جدًا';
  }

  @override
  String theSAddress(Object what) {
    return 'عنوان ⁨$what⁩ ليس عنوان ويب';
  }

  @override
  String get noGuideInformation => 'لا توجد معلومات في الدليل';

  @override
  String get serverLiveTv => 'البث المباشر من الخادم';

  @override
  String get theChannelHas => 'ليس للقناة عنوان بث.';

  @override
  String get couldntReadThe => 'تعذّرت قراءة الدليل';

  @override
  String get couldntReachTheGuide => 'تعذّر الوصول إلى الدليل';

  @override
  String get theSourceHas => 'ليست للمصدر قائمة تشغيل';

  @override
  String get couldntReachThePlaylist => 'تعذّر الوصول إلى قائمة التشغيل';

  @override
  String get couldntReadThePlaylist => 'تعذّرت قراءة ملف قائمة التشغيل';

  @override
  String couldntRefresh(Object name) {
    return 'تعذّر تحديث ⁨$name⁩';
  }

  @override
  String get thePlaylistHas => 'لا توجد قنوات في قائمة التشغيل';

  @override
  String get thatIsntAn => 'هذه ليست قائمة تشغيل M3U';

  @override
  String get thatIsntAnXmltv => 'هذا ليس دليل XMLTV';

  @override
  String get theGuideIs => 'الدليل كبير جدًا (أكثر من 1 غيغابايت)';

  @override
  String get nightingaleTvBackups => 'النسخ الاحتياطية من Nightingale TV';

  @override
  String get uninstallingThisApp =>
      'تؤدي إزالة هذا التطبيق إلى حذف ملفاته الشخصية وقنواته وإعداداته، ما لم تنسخها احتياطيًا أو تنقلها أولًا.';

  @override
  String theStoreVersion(Object officialName) {
    return 'يُثبَّت إصدار Google Play بجانب هذا الإصدار كتطبيق منفصل باسم «⁨$officialName⁩»، بإعداد خاص به. إنه مجاني لمدة 14 يومًا، ثم يدعم شراء لمرة واحدة المشروع. بعد تثبيته، يمكنك نقل إعدادك إليه من هنا.';
  }

  @override
  String updatesFromGoogle(Object ownBuildName) {
    return 'تُثبَّت التحديثات من Google Play وملفات APK الرسمية من Nightingale TV فوق هذا الإصدار وتحتفظ بإعدادك. أما الإصدار الذي تبنيه بنفسك فيُثبَّت كتطبيق منفصل باسم «⁨$ownBuildName⁩»، ويمكنك نقل إعدادك إليه من هنا.';
  }

  @override
  String get yourOwnBuild => 'إصدارك الخاص';

  @override
  String get officialNightingaleTv => 'ملف APK الرسمي من Nightingale TV';

  @override
  String get installedFromGoogle => 'مثبّت من Google Play';

  @override
  String get nightingaleTvOwn => 'Nightingale TV (إصدار خاص)';

  @override
  String get sleepTimerOff => 'مؤقت النوم متوقف';

  @override
  String get sleepAtEnd => 'النوم في نهاية البرنامج';

  @override
  String sleepInMin(Object minutes) {
    return 'النوم بعد ⁨$minutes⁩ د';
  }

  @override
  String get forced => 'إجبارية';

  @override
  String get unknownLanguage => 'لغة غير معروفة';

  @override
  String didntStart(Object name) {
    return 'لم يبدأ ⁨$name⁩';
  }

  @override
  String get thisDeviceCant => 'لا يستطيع هذا الجهاز تشغيل فيديو هذه القناة';

  @override
  String get thisChannelsStream => 'نوع بث هذه القناة غير مدعوم على هذا الجهاز';

  @override
  String refusedTheStream(Object name) {
    return 'رفض ⁨$name⁩ البث. ربما يُعرض على جهاز آخر.';
  }

  @override
  String yourAccountCant(Object server) {
    return 'لا يستطيع حسابك على ⁨$server⁩ مشاهدة هذه القناة';
  }

  @override
  String nameYou(Object name) {
    return '⁨$name⁩ (أنت)';
  }

  @override
  String nameRole(Object name, Object role) {
    return '⁨$name⁩ (⁨$role⁩)';
  }

  @override
  String twoSentences(Object first, Object second) {
    return '⁨$first⁩. ⁨$second⁩';
  }

  @override
  String cantReach(Object name) {
    return 'تعذّر الوصول إلى ⁨$name⁩';
  }

  @override
  String allOfS(Object server) {
    return 'كل موالفات ⁨$server⁩ قيد الاستخدام';
  }

  @override
  String lostTheSignal(Object name) {
    return 'انقطعت الإشارة على ⁨$name⁩';
  }

  @override
  String get couldntPlayThat => 'تعذّر تشغيل ذلك الجزء. عودة إلى البث المباشر';

  @override
  String get backToLive => 'عودة إلى البث المباشر';

  @override
  String get theServerTookToo =>
      'استغرق الخادم وقتًا طويلًا لبدء تحويل هذا البرنامج.';

  @override
  String get nothingToPlay => 'لا يوجد ما يُعرض على هذه القناة';

  @override
  String captionsOn(Object shown) {
    return 'الترجمة مفعّلة: ⁨$shown⁩';
  }

  @override
  String get captionsOn2 => 'الترجمة مفعّلة';

  @override
  String get captionsOnNo => 'الترجمة مفعّلة: لا توجد ترجمة لهذا البرنامج';

  @override
  String get captionsOff => 'الترجمة متوقفة';

  @override
  String get guest => 'ضيف';

  @override
  String get thereHasTo => 'يجب أن يكون هناك ملف شخصي واحد على الأقل لبالغ.';

  @override
  String kidProfilesNeedPins(Object names) {
    return 'ما دامت هناك ملفات شخصية للأطفال، يحتاج كل ملف شخصي لبالغ إلى رمز PIN حتى لا يتمكن الأطفال من التبديل إليه. عيّن رمز PIN لـ⁨$names⁩.';
  }

  @override
  String get switchToAnother => 'بدّل إلى ملف شخصي آخر قبل حذف هذا الملف.';

  @override
  String get me => 'أنا';

  @override
  String get couldntOpenA => 'تعذّر فتح منفذ شبكة لجهاز التحكم.';

  @override
  String get notPaired => 'غير مقترن';

  @override
  String get phone => 'الهاتف';

  @override
  String get thatCodeDoesnt =>
      'هذا الرمز غير مطابق. تحقق من الرمز على التلفزيون.';

  @override
  String get openMenuPhone =>
      'افتح القائمة › أجهزة أخرى › جهاز التحكم بالهاتف على التلفزيون للإقران';

  @override
  String yourAccountCantWatch(Object serverName) {
    return 'لا يستطيع حسابك على ⁨$serverName⁩ مشاهدة البث المباشر';
  }

  @override
  String get enterYourServer => 'أدخل عنوان الخادم.';

  @override
  String get needsSignIn => 'يتطلب تسجيل الدخول';

  @override
  String get cantBeReached => 'تعذّر الوصول إليه';

  @override
  String isNotAnswering(Object name) {
    return 'لا يستجيب ⁨$name⁩ على أيٍّ من عناوينه. هل هو قيد التشغيل؟';
  }

  @override
  String get everyServerOn =>
      'كل خوادم حساب Plex هذا موجودة في هذا الملف الشخصي بالفعل.';

  @override
  String get thisPlexAccount =>
      'لا توجد خوادم على حساب Plex هذا. اطلب من مالك الخادم مشاركته معك.';

  @override
  String quickConnectStopped(Object message) {
    return 'توقف Quick Connect: ⁨$message⁩';
  }

  @override
  String get enterYourUsername => 'أدخل اسم المستخدم.';

  @override
  String get plexDidNot => 'لم يبدّل Plex المستخدم.';

  @override
  String plexTvError(Object statusCode) {
    return 'خطأ من plex.tv ⁨$statusCode⁩.';
  }

  @override
  String get yourPlexSign => 'انتهى تسجيل دخولك إلى Plex.';

  @override
  String couldNotReachPlex(Object e) {
    return 'تعذّر الوصول إلى plex.tv (⁨$e⁩).';
  }

  @override
  String get plexTvTook => 'استغرق plex.tv وقتًا طويلًا في الاستجابة.';

  @override
  String sharedBy(Object name, Object ownerName) {
    return '⁨$name⁩ — بمشاركة ⁨$ownerName⁩';
  }

  @override
  String theServerWouldNotConvert(Object transcodeDecisionText) {
    return 'رفض الخادم تحويل هذا العنصر (⁨$transcodeDecisionText⁩).';
  }

  @override
  String get theServerHasNo => 'ليس لدى الخادم ملف لهذا العنصر؛ حدّث المكتبة.';

  @override
  String didNotAnswerLike(Object serverUrl) {
    return 'لم يستجب ⁨$serverUrl⁩ كما يستجيب خادم Plex.';
  }

  @override
  String noPlexServer(Object serverUrl, Object message) {
    return 'لم يُعثر على خادم Plex في ⁨$serverUrl⁩. ⁨$message⁩';
  }

  @override
  String get thePlexSign => 'انتهى تسجيل الدخول إلى Plex.';

  @override
  String channelIsNot(Object channelId) {
    return 'القناة ⁨$channelId⁩ ليست على أي جهاز تسجيل.';
  }

  @override
  String get noSuchUser => 'لا يوجد مستخدم بهذا الاسم.';

  @override
  String get yourCurrentPassword => 'كلمة المرور الحالية غير صحيحة.';

  @override
  String get signInFirst => 'سجّل الدخول أولًا.';

  @override
  String thereIsAlready(Object name) {
    return 'يوجد مستخدم باسم ⁨$name⁩ بالفعل.';
  }

  @override
  String get thisAccountIs => 'هذا الحساب معطّل.';

  @override
  String get chooseAnAdmin => 'اختر حساب مسؤول.';

  @override
  String useAtMost(Object maxNameLength) {
    return 'استخدم ⁨$maxNameLength⁩ حرفًا على الأكثر لاسم المستخدم.';
  }

  @override
  String get enterAUser => 'أدخل اسم مستخدم.';

  @override
  String useAtLeast(Object minPasswordLength) {
    return 'استخدم ⁨$minPasswordLength⁩ أحرف على الأقل.';
  }

  @override
  String get tooManyWrong =>
      'محاولات كثيرة بكلمة مرور خاطئة. أعد المحاولة بعد دقيقة.';

  @override
  String get wrongUserName => 'اسم المستخدم أو كلمة المرور غير صحيحة.';

  @override
  String get openTheSetup => 'افتح رابط الإعداد من سجل الخادم.';

  @override
  String get makeSomeoneElse => 'اجعل شخصًا آخر مسؤولًا أولًا.';

  @override
  String get noSuchProfile => 'لا يوجد ملف شخصي بهذا الاسم.';

  @override
  String get onlyAnAdmin => 'لا يستطيع فعل ذلك إلا المسؤول.';

  @override
  String get thatProfileIsnt => 'ذلك الملف الشخصي غير مخصص لك.';

  @override
  String get enterAGrown => 'أدخل رمز PIN لبالغ لتغيير إعدادات ملف شخصي لطفل.';

  @override
  String get enterThisProfiles => 'أدخل رمز PIN لهذا الملف الشخصي.';

  @override
  String get reloadThePage => 'أعد تحميل الصفحة وحاول مرة أخرى.';

  @override
  String somethingWentWrong(Object e) {
    return 'حدث خطأ: ⁨$e⁩';
  }

  @override
  String get signInToThisProfile => 'سجّل الدخول إلى هذا الملف الشخصي أولًا.';

  @override
  String get changedInAnother => 'تم التغيير في نافذة أخرى. يُعرض الأحدث.';

  @override
  String get wrongPin => 'رمز PIN غير صحيح.';

  @override
  String get tooManyWrongPins =>
      'محاولات كثيرة برمز PIN خاطئ. أعد المحاولة بعد دقيقة.';

  @override
  String get theRoleIs => 'الدور هو \"admin\" أو \"user\".';

  @override
  String get noSuchBackup => 'لا توجد نسخة احتياطية بهذا الاسم.';

  @override
  String get backupsAreOff => 'النسخ الاحتياطي متوقف.';

  @override
  String get noSuchEncoder => 'لا يوجد مُرمِّز بهذا الاسم.';

  @override
  String get allow1To => 'اسمح بما بين 1 و16 بثًا.';

  @override
  String get noSuchQuality => 'لا توجد جودة بهذا الاسم.';

  @override
  String get processorOnly => 'المعالج فقط';

  @override
  String get liveTvExport => 'تصدير البث المباشر لا يعمل.';

  @override
  String get thoseArentPremiere => 'هذه ليست إعدادات العرض الأول.';

  @override
  String get theLogoMode => 'وضع الشعار هو always أو nowAndThen أو off.';

  @override
  String get thatIsntAPicture => 'هذه ليست صورة في مجلد الشعارات المخصصة.';

  @override
  String couldntSaveBackupNothingReset(Object e) {
    return 'تعذّر حفظ نسخة احتياطية أولًا، لذا لم يُعَد ضبط أي شيء: ⁨$e⁩';
  }

  @override
  String get theKindIs => 'النوع هو \"block\" أو \"music\" أو \"custom\".';

  @override
  String get thatIsntAPlay => 'هذا ليس ترتيب تشغيل.';

  @override
  String get musicChannelsOnly => 'قنوات الموسيقى تُخلط فقط.';

  @override
  String get channelNumbersStart => 'تبدأ أرقام القنوات من 1.';

  @override
  String get slotLengthsAre =>
      'أطوال الفترات 15 أو 30 أو 60 أو 90 أو 120 دقيقة.';

  @override
  String get thatIsntAChannel => 'هذه ليست قناة.';

  @override
  String get noSuchChannel => 'لا توجد قناة بهذا الاسم.';

  @override
  String get thatPictureIs => 'تلك الصورة كبيرة جدًا (5 ميغابايت على الأكثر).';

  @override
  String get unknownAction => 'إجراء غير معروف.';

  @override
  String get noSuchServer => 'لا يوجد خادم بهذا الاسم.';

  @override
  String get startSigningIn => 'ابدأ تسجيل الدخول أولًا.';

  @override
  String get aRestoreIs => 'هناك استعادة قيد التشغيل بالفعل.';

  @override
  String get uploadTheBackup => 'ارفع النسخة الاحتياطية مرة أخرى.';

  @override
  String get discoveryIsOff =>
      'الاكتشاف متوقف، لذا أضف الموالف بعنوانه. شغّل الحاوية بشبكة المضيف لتفعيله.';

  @override
  String get sendKeys => 'أرسل المفاتيح.';

  @override
  String get enterThePlaylists =>
      'أدخل عنوان قائمة التشغيل، أو اختر ملف قائمة تشغيل';

  @override
  String get uploadTheFile => 'ارفع الملف مرة أخرى.';

  @override
  String get kidProfilesGet =>
      'لا تحصل ملفات الأطفال الشخصية على قنوات بث مباشر.';

  @override
  String liveTvIsAlready(Object name) {
    return 'البث المباشر من ⁨$name⁩ مضاف بالفعل';
  }

  @override
  String get noSuchSource => 'لا يوجد مصدر بهذا الاسم.';

  @override
  String get thatFileIsToo => 'ذلك الملف كبير جدًا (32 ميغابايت على الأكثر).';

  @override
  String get aPinIs => 'رمز PIN مكوّن من 4 أرقام.';

  @override
  String get noSuchRating => 'لا يوجد تصنيف بهذا الاسم.';

  @override
  String get noSuchKind => 'لا يوجد نوع بهذا الاسم.';

  @override
  String get onlyAnAdminCan => 'لا يستطيع تغيير ذلك إلا المسؤول.';

  @override
  String shouldBeA(Object key) {
    return 'يجب أن تكون \"⁨$key⁩\" قائمة نصوص.';
  }

  @override
  String shouldBeAn(Object key) {
    return 'يجب أن تكون \"⁨$key⁩\" كائنًا.';
  }

  @override
  String shouldBeTrue(Object key) {
    return 'يجب أن تكون \"⁨$key⁩\" true أو false.';
  }

  @override
  String shouldBeANumber(Object key) {
    return 'يجب أن تكون \"⁨$key⁩\" رقمًا.';
  }

  @override
  String shouldBeText(Object key) {
    return 'يجب أن تكون \"⁨$key⁩\" نصًا.';
  }

  @override
  String get expectedAJson => 'يُتوقع كائن JSON.';

  @override
  String get thatIsToo => 'هذا أكثر مما يمكن إرساله دفعة واحدة.';

  @override
  String get aQualityLimit => 'حد الجودة 500 كيلوبت/ث على الأقل.';

  @override
  String get orderShouldName => 'يجب أن يذكر \"order\" كل خادم مرة واحدة.';

  @override
  String get orderIsMissing => '\"order\" مفقود.';

  @override
  String get signOutOf => 'سجّل الخروج من الملف الشخصي لتغيير خادمه الرئيسي.';

  @override
  String get thoseArentPool => 'هذه ليست مجلدات مجموعة.';

  @override
  String get sendRoots => 'أرسل المجلدات الجذرية.';

  @override
  String get thatIsntAPool => 'هذا ليس نوع مجموعة.';

  @override
  String get giveThePool => 'أعطِ المجموعة اسمًا.';

  @override
  String get liveChannelsHave => 'قنوات البث المباشر بلا فواصل.';

  @override
  String get sendAPlan => 'أرسل خطة.';

  @override
  String get thatIsntABreak => 'هذه ليست خطة فواصل.';

  @override
  String get noSuchPool => 'لا توجد مجموعة بهذا الاسم.';

  @override
  String get thatIsntAProgramming => 'هذه ليست فترة برامجية.';

  @override
  String get noSuchBlock => 'لا توجد فترة بهذا الاسم.';

  @override
  String get sendEveryTab => 'أرسل كل علامة تبويب مرة واحدة.';

  @override
  String get sendChannelids => 'أرسل channelIds.';

  @override
  String get giveTheGroup => 'أعطِ المجموعة اسمًا.';

  @override
  String get noSuchGroup => 'لا توجد مجموعة بهذا الاسم.';

  @override
  String get restoringBringsBack =>
      'تعيد الاستعادة ملفاتك الشخصية وقنواتك وفتراتك وإعداداتك. يسجّل كل ملف شخصي الدخول إلى خادمه مرة واحدة.';

  @override
  String channels(Object profiles, int channels) {
    String _temp0 = intl.Intl.pluralLogic(
      channels,
      locale: localeName,
      other: '⁨$profiles⁩ · $channels قناة',
      many: '⁨$profiles⁩ · $channels قناة',
      few: '⁨$profiles⁩ · $channels قنوات',
      two: '⁨$profiles⁩ · قناتان',
      one: '⁨$profiles⁩ · قناة واحدة',
      zero: '⁨$profiles⁩ · لا قنوات',
    );
    return '$_temp0';
  }

  @override
  String get theresABackup => 'توجد نسخة احتياطية من إعدادك على هذا الجهاز:';

  @override
  String get welcomeBack => 'مرحبًا بعودتك';

  @override
  String get moveOkSelect => '◀▶ تنقّل    OK اختيار';

  @override
  String get startFresh => 'ابدأ من جديد';

  @override
  String get restoreIt => 'استعدها';

  @override
  String get couldntRestore => 'تعذّرت الاستعادة';

  @override
  String get cancel => 'إلغاء';

  @override
  String get useYourPhone => 'استخدم هاتفك أو حاسوبك';

  @override
  String get openABackup => 'افتح ملف نسخة احتياطية';

  @override
  String get setUpThis =>
      'أعدّ هذا التلفزيون من نسخة احتياطية من Nightingale TV: ملفاتك الشخصية وقنواتك وفتراتك وإعداداتك. يسجّل كل ملف شخصي الدخول إلى خادمه مرة واحدة.';

  @override
  String get restoreFromA => 'الاستعادة من نسخة احتياطية';

  @override
  String get close => 'إغلاق';

  @override
  String get thereYouCan =>
      'هناك يمكنك تنزيل نسخة احتياطية من هذا التلفزيون، أو إرسال نسخة لاستعادتها هنا. يُؤكَّد أي شيء يُرسَل على هذا التلفزيون أولًا. تُغلق الصفحة مع هذه النافذة.';

  @override
  String get onAPhone =>
      'على هاتف أو جهاز لوحي أو حاسوب متصل بشبكة Wi-Fi نفسها التي يتصل بها هذا التلفزيون، امسح الرمز أو افتح:';

  @override
  String get couldntOpenANetwork => 'تعذّر فتح منفذ شبكة للصفحة.';

  @override
  String get thePageStopped =>
      'توقفت الصفحة بعد 15 دقيقة من دون نشاط. أغلق هذه النافذة وافتحها مرة أخرى.';

  @override
  String and(Object namesCount, Object last) {
    return '⁨$namesCount⁩ و⁨$last⁩';
  }

  @override
  String get listSeparator => '، ';

  @override
  String labelValue(Object label, Object value) {
    return '⁨$label⁩: ⁨$value⁩';
  }

  @override
  String get restore => 'استعادة';

  @override
  String get liveTvExportMoves =>
      'ينتقل تصدير البث المباشر إلى هذا الجهاز؛ أوقفه على الجهاز القديم.';

  @override
  String willNeedTo(Object need) {
    return 'سيحتاج ⁨$need⁩ إلى تسجيل الدخول إلى خوادمهم مرة أخرى.';
  }

  @override
  String get itSetsUp => 'يُعدّ هذا التلفزيون كما هو في النسخة الاحتياطية.';

  @override
  String get itReplacesEverything =>
      'يستبدل كل شيء على هذا التلفزيون. يُنسخ إعدادك الحالي احتياطيًا أولًا.';

  @override
  String restoreTheBackup(Object toLocal) {
    return 'هل تريد استعادة النسخة الاحتياطية من ⁨$toLocal⁩؟';
  }

  @override
  String get delete => 'حذف';

  @override
  String get saveToFile => 'حفظ في ملف';

  @override
  String get moveOkSelectEsc => '▲▼◀▶ تنقّل    OK اختيار    ESC رجوع';

  @override
  String get backupRestore => 'النسخ الاحتياطي والاستعادة';

  @override
  String get aBackupHolds =>
      'تضم النسخة الاحتياطية كل ملف شخصي بقنواته وفتراته وإعلاناته وإعداداته. وتُحدَّث كلما تغيّر شيء. لا تتضمن أبدًا كلمات مرور تسجيل الدخول.';

  @override
  String couldntSaveThe(Object e) {
    return 'تعذّر حفظ النسخة الاحتياطية: ⁨$e⁩';
  }

  @override
  String thatDidntWork(Object e) {
    return 'لم ينجح ذلك: ⁨$e⁩';
  }

  @override
  String get aNewChannel =>
      'تكون القناة الجديدة خارج البث خارج وقت الفترة، مثل قناة تنهي بثها ليلًا.';

  @override
  String get aNewChannelJust => 'قناة جديدة لهذه الفترة فقط';

  @override
  String get moveOkChoose => '▲▼ تنقّل    OK اختيار    ESC رجوع';

  @override
  String get chooseAChannel2 => 'اختر قناة';

  @override
  String episodes(Object keyCount) {
    return '⁨$keyCount⁩ حلقة';
  }

  @override
  String get moveOkAdd => '▲▼ تنقّل    OK إضافة    ESC رجوع';

  @override
  String get addAShow2 => 'أضف برنامجًا';

  @override
  String get remove => 'إزالة';

  @override
  String episodes2(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count حلقة',
      many: '$count حلقة',
      few: '$count حلقات',
      two: 'حلقتان',
      one: 'حلقة واحدة',
      zero: 'لا حلقات',
    );
    return '$_temp0';
  }

  @override
  String get month => '+ شهر';

  @override
  String get day => '+ يوم';

  @override
  String get day2 => '− يوم';

  @override
  String get month2 => '− شهر';

  @override
  String get save => 'حفظ';

  @override
  String get everyDay => 'كل يوم';

  @override
  String get weekends => 'عطلات نهاية الأسبوع';

  @override
  String get weekdays => 'أيام الأسبوع';

  @override
  String get days => 'الأيام';

  @override
  String get starts => 'البداية';

  @override
  String get time => 'الوقت';

  @override
  String get premieresAreOff => 'العروض الأولى متوقفة';

  @override
  String get premieresAreOn => 'العروض الأولى مفعّلة';

  @override
  String get onTheAir => 'على الهواء';

  @override
  String get episodesAddedTo =>
      'تُعرض الحلقات المضافة إلى خادمك خلال الأسبوعين الأخيرين عرضًا أول في فترة ليلية على قناة برنامجها: حلقة جديدة واحدة لكل برنامج كل ليلة، لمدة تصل إلى ساعتين، بعلامة جديد. وللفترات البرامجية الأولوية.';

  @override
  String get moveOkSelectEscCancel => '▲▼◀▶ تنقّل    OK اختيار    ESC إلغاء';

  @override
  String get newEpisodePremieres => 'العروض الأولى للحلقات الجديدة';

  @override
  String get theChannelGoes =>
      'تعود القناة إلى برامجها المعتادة في هذه الأوقات.';

  @override
  String delete2(Object title) {
    return 'هل تريد حذف «⁨$title⁩»؟';
  }

  @override
  String get addAnotherShow => 'أضف برنامجًا آخر';

  @override
  String get missingShow => 'برنامج مفقود';

  @override
  String runsThenStarts(Object start) {
    return 'يستمر ⁨$start⁩، ثم يبدأ من جديد.';
  }

  @override
  String get fillsTheBlock => 'يملأ الفترة.';

  @override
  String longerThanThe(Object end, Object title) {
    return 'أطول من الفترة: ينتهي في ⁨$end⁩، فيقطع «⁨$title⁩».';
  }

  @override
  String get onTheAirNow => 'على الهواء الآن';

  @override
  String nextAiring(Object start) {
    return 'العرض التالي · ⁨$start⁩';
  }

  @override
  String inAll(Object runtime) {
    return '⁨$runtime⁩ في المجموع';
  }

  @override
  String movies2(int movies) {
    String _temp0 = intl.Intl.pluralLogic(
      movies,
      locale: localeName,
      other: '$movies فيلم',
      many: '$movies فيلمًا',
      few: '$movies أفلام',
      two: 'فيلمان',
      one: 'فيلم واحد',
      zero: 'لا أفلام',
    );
    return '$_temp0';
  }

  @override
  String shows(int showsCount) {
    String _temp0 = intl.Intl.pluralLogic(
      showsCount,
      locale: localeName,
      other: '$showsCount برنامج',
      many: '$showsCount برنامجًا',
      few: '$showsCount برامج',
      two: 'برنامجان',
      one: 'برنامج واحد',
      zero: 'لا برامج',
    );
    return '$_temp0';
  }

  @override
  String get nothingYetChoose => 'لا شيء بعد. اختر برامج أو أفلامًا.';

  @override
  String get nothingYetAdd => 'لا شيء بعد. أضف برامج إلى قائمة القنوات.';

  @override
  String get plays => 'يعرض';

  @override
  String onLabel(Object number, Object name) {
    return 'على ⁨$number⁩ ⁨$name⁩';
  }

  @override
  String get noChannelChosen => 'لم تُختر قناة';

  @override
  String get onANew => 'على قناة جديدة (خارج البث في الأوقات الأخرى)';

  @override
  String get untitledBlock => 'فترة بلا عنوان';

  @override
  String get deleteBlock => 'حذف الفترة';

  @override
  String get blockIsOff => 'الفترة متوقفة';

  @override
  String get blockIsOn => 'الفترة مفعّلة';

  @override
  String get onlyShowsAnd =>
      'البرامج والأفلام المصنّفة بهذا التصنيف أو أعلى فقط. تُستبعد غير المصنّفة.';

  @override
  String get anyRating => 'أي تصنيف';

  @override
  String get minimumRating => 'الحد الأدنى للتصنيف';

  @override
  String get chooseShowsMovies => 'اختر برامج وأفلامًا';

  @override
  String get showsAndMovies => 'برامج وأفلام تختارها، بالترتيب أو مخلوطة.';

  @override
  String get yourShowsIn =>
      'برامجك بهذا الترتيب، يعرض كل منها حلقته التالية في كل عرض. وإن تبقّى وقت، تبدأ القائمة من جديد.';

  @override
  String get aLineup => 'قائمة برامج';

  @override
  String get aMix => 'تشكيلة';

  @override
  String get whatItPlays => 'ما تعرضه';

  @override
  String get repeatsEveryYear => 'يتكرر كل عام.';

  @override
  String get to => 'إلى';

  @override
  String get from => 'من';

  @override
  String get onlyBetweenDates => 'بين تاريخين فقط';

  @override
  String get allYear => 'طوال العام';

  @override
  String get dates => 'التواريخ';

  @override
  String get nextDay => ' (اليوم التالي)';

  @override
  String get ends => 'النهاية';

  @override
  String get channel => 'القناة';

  @override
  String get saturdayMorningCartoons => 'رسوم صباح السبت المتحركة';

  @override
  String get title => 'العنوان';

  @override
  String get newProgrammingBlock => 'فترة برامجية جديدة';

  @override
  String get newLateNight => 'فترة سهرة جديدة';

  @override
  String get editProgrammingBlock => 'تعديل الفترة البرامجية';

  @override
  String next(Object next, Object next2) {
    return 'التالي: ⁨$next⁩ ⁨$next2⁩';
  }

  @override
  String get onTheAirNow2 => 'على الهواء الآن';

  @override
  String get noUpcomingAirings => 'لا توجد عروض قادمة';

  @override
  String get itsChannelIs => 'قناتها لم تعد موجودة. اختر قناة جديدة.';

  @override
  String get turnedOff => 'متوقفة';

  @override
  String get blocksTakeOver =>
      'تتولى الفترات قناة في الأيام والأوقات التي تختارها، مثل رسوم صباح السبت المتحركة. ويكمل كل عرض من حيث توقف العرض السابق.';

  @override
  String get moveOkEdit => '▲▼ تنقّل    OK تعديل    ESC رجوع';

  @override
  String get programmingBlocks => 'الفترات البرامجية';

  @override
  String get newlyAddedEpisodes => 'الحلقات المضافة حديثًا، على قناة برنامجها';

  @override
  String get onLabel2 => 'تشغيل';

  @override
  String clips(Object name, int clips) {
    String _temp0 = intl.Intl.pluralLogic(
      clips,
      locale: localeName,
      other: '⁨$name⁩  ·  $clips مقطع',
      many: '⁨$name⁩  ·  $clips مقطعًا',
      few: '⁨$name⁩  ·  $clips مقاطع',
      two: '⁨$name⁩  ·  مقطعان',
      one: '⁨$name⁩  ·  مقطع واحد',
      zero: '⁨$name⁩  ·  لا مقاطع',
    );
    return '$_temp0';
  }

  @override
  String get n100MinMovie => 'فيلم مدته 100 دقيقة';

  @override
  String get n44MinDrama => 'دراما مدتها 44 دقيقة';

  @override
  String get n22MinSitcom => 'كوميديا مدتها 22 دقيقة';

  @override
  String breaksInside(int midCount) {
    String _temp0 = intl.Intl.pluralLogic(
      midCount,
      locale: localeName,
      other: '، $midCount فاصل داخلي',
      many: '، $midCount فاصلًا داخليًا',
      few: '، $midCount فواصل داخلية',
      two: '، فاصلان داخليان',
      one: '، فاصل داخلي واحد',
      zero: '، بلا فواصل داخلية',
    );
    return '$_temp0';
  }

  @override
  String noBreaks(Object name) {
    return '⁨$name⁩: بلا فواصل';
  }

  @override
  String get openAndClose =>
      'فواصل الافتتاح والختام، من المجموعات المضبوطة على الفواصل التعريفية';

  @override
  String get bumpers2 => 'الفواصل التعريفية';

  @override
  String get toTheHalf => 'حتى نصف الساعة';

  @override
  String get toTheHour => 'حتى رأس الساعة';

  @override
  String get padsEachSlot => 'يملأ كل فترة حتى الساعة، فتبدأ البرامج في موعدها';

  @override
  String get tail2 => 'التعبئة';

  @override
  String get afterEachProgram => 'بعد كل برنامج';

  @override
  String get postRoll2 => 'بعد العرض';

  @override
  String get length => 'المدة';

  @override
  String get every => 'كل';

  @override
  String min(Object inMinutes) {
    return '⁨$inMinutes⁩ د';
  }

  @override
  String get breaksInsideShows =>
      'فواصل داخل البرامج والأفلام، عند فواصل المشاهد حين يمكن العثور عليها';

  @override
  String get midRoll2 => 'أثناء العرض';

  @override
  String get beforeEachProgram => 'قبل كل برنامج';

  @override
  String get preRoll2 => 'قبل العرض';

  @override
  String get onePool => 'مجموعة واحدة…';

  @override
  String get allBumperPools => 'كل مجموعات الفواصل التعريفية';

  @override
  String get none => 'لا شيء';

  @override
  String clipsFrom(Object pool) {
    return 'مقاطع من: ⁨$pool⁩';
  }

  @override
  String get allPools => 'كل المجموعات';

  @override
  String clips2(Object label) {
    return 'مقاطع ⁨$label⁩';
  }

  @override
  String get leave => 'مغادرة';

  @override
  String get yourChangesTo => 'ستضيع تغييراتك على إعدادات الفواصل.';

  @override
  String get leaveWithoutSaving => 'هل تريد المغادرة دون حفظ؟';

  @override
  String get size => 'الحجم';

  @override
  String get captions => 'الترجمة';

  @override
  String get sampleCaption => 'مثال على الترجمة';

  @override
  String get theServerDraws =>
      'يرسم الخادم هذه الترجمة داخل الصورة، لذا لا يمكن تغيير حجمها هنا.';

  @override
  String get findingSubtitles => 'جارٍ البحث عن ترجمة…';

  @override
  String get noSubtitlesFor => 'لا توجد ترجمة لهذا البرنامج';

  @override
  String hrMin(Object inHours, Object inMinutes) {
    return '⁨$inHours⁩ س ⁨$inMinutes⁩ د';
  }

  @override
  String days2(Object toStringAsFixed) {
    return '⁨$toStringAsFixed⁩ يوم';
  }

  @override
  String get theChannelGoesAway =>
      'ستُزال القناة، مع فتراتها البرامجية ومواضعها في مجموعات القنوات.';

  @override
  String remove2(Object name) {
    return 'هل تريد إزالة «⁨$name⁩»؟';
  }

  @override
  String contentOf(Object name) {
    return 'محتوى ⁨$name⁩';
  }

  @override
  String get newChannel => 'قناة جديدة';

  @override
  String get defaultCard => 'البطاقة الافتراضية';

  @override
  String get changeOfflineImage => 'تغيير صورة عدم الاتصال…';

  @override
  String get offlineImage2 => 'صورة عدم الاتصال…';

  @override
  String fillerPool(Object poolName) {
    return 'مجموعة التعبئة: ⁨$poolName⁩';
  }

  @override
  String get slotLength => 'طول الفترة';

  @override
  String get hideFromGuide => 'إخفاء من الدليل';

  @override
  String get showInGuide => 'إظهار في الدليل';

  @override
  String get favorite => 'إضافة إلى المفضلة';

  @override
  String get unfavorite => 'إزالة من المفضلة';

  @override
  String mainSetting(Object label) {
    return 'الإعداد الرئيسي (⁨$label⁩)';
  }

  @override
  String get channelLogo => 'شعار القناة';

  @override
  String breaksOn(Object name) {
    return 'الفواصل على ⁨$name⁩';
  }

  @override
  String get custom2 => 'مخصص…';

  @override
  String get commercials2 => 'الإعلانات';

  @override
  String get removeChannel => 'إزالة القناة';

  @override
  String get reshuffle => 'إعادة الخلط';

  @override
  String get editContent => 'تعديل المحتوى';

  @override
  String get number => 'الرقم +';

  @override
  String get number2 => 'الرقم −';

  @override
  String get sourcesLogo => 'شعار المصدر';

  @override
  String get changeIcon => 'تغيير الأيقونة';

  @override
  String get rename => 'إعادة التسمية';

  @override
  String get channelName => 'اسم القناة';

  @override
  String programmingBlocks2(int blockCount) {
    String _temp0 = intl.Intl.pluralLogic(
      blockCount,
      locale: localeName,
      other: '$blockCount فترة برامجية',
      many: '$blockCount فترة برامجية',
      few: '$blockCount فترات برامجية',
      two: 'فترتان برامجيتان',
      one: 'فترة برامجية واحدة',
      zero: 'لا فترات برامجية',
    );
    return '$_temp0';
  }

  @override
  String repeatsEvery(Object loop) {
    return 'يتكرر كل ⁨$loop⁩';
  }

  @override
  String programs(Object playlistCount) {
    return '⁨$playlistCount⁩ برنامج';
  }

  @override
  String get programmingBlocksOnly => 'الفترات البرامجية فقط';

  @override
  String channelThere(Object n) {
    return 'القناة ⁨$n⁩ هناك';
  }

  @override
  String channel2(Object number) {
    return 'القناة ⁨$number⁩';
  }

  @override
  String get noChannelsYet => 'لا توجد قنوات بعد';

  @override
  String get guideRange => 'مدى الدليل';

  @override
  String get channelsEditOk => '▲▼ القنوات    ◀ تعديل    OK اختيار    ESC رجوع';

  @override
  String get channelsIcons => 'القنوات والأيقونات';

  @override
  String get howFarAhead =>
      'إلى أي مدى يعرض الدليل البرامج القادمة، بدءًا من الآن.';

  @override
  String hours(Object hours) {
    return '⁨$hours⁩ ساعة';
  }

  @override
  String get theChannelLogo =>
      'شعار القناة في زاوية الصورة، على التلفزيون وفي تصدير البث المباشر.';

  @override
  String get name => 'الاسم';

  @override
  String get ok => 'موافق';

  @override
  String get channels2 => 'القنوات';

  @override
  String get groupName => 'اسم المجموعة';

  @override
  String group(Object name) {
    return 'المجموعة: ⁨$name⁩';
  }

  @override
  String get deleteGroup => 'حذف المجموعة';

  @override
  String get itsTabLeaves =>
      'تُزال علامة تبويبها من الدليل. تبقى القنوات في قائمة قنواتك.';

  @override
  String channels3(int membersCount) {
    String _temp0 = intl.Intl.pluralLogic(
      membersCount,
      locale: localeName,
      other: '$membersCount قناة',
      many: '$membersCount قناة',
      few: '$membersCount قنوات',
      two: 'قناتان',
      one: 'قناة واحدة',
      zero: 'لا قنوات',
    );
    return '$_temp0';
  }

  @override
  String get channelsYouPicked => 'قنوات اخترتها.';

  @override
  String get theTabsAt =>
      'علامات التبويب في أعلى الدليل، بهذا الترتيب. لا تظهر علامات التبويب المخفية ولا التي بلا قنوات.';

  @override
  String get channelGroups => 'مجموعات القنوات';

  @override
  String get shown => 'ظاهرة';

  @override
  String get down => 'لأسفل';

  @override
  String get up => 'لأعلى';

  @override
  String get automatic2 => '· تلقائية';

  @override
  String channels4(Object channelIdsCount) {
    return '· ⁨$channelIdsCount⁩ قناة';
  }

  @override
  String get create => 'إنشاء';

  @override
  String get commercialsNeverShow =>
      'لا تظهر الإعلانات أبدًا في سجل المشاهدة على خادمك.';

  @override
  String get theSameAds => 'تُعرض الإعلانات نفسها للجميع، في كل مرة.';

  @override
  String get bumperPoolsClips =>
      'مقاطع مجموعات الفواصل التعريفية تفتتح الفواصل وتختمها، ولا تُعرض أبدًا كإعلانات.';

  @override
  String get howBreaksWork => 'كيف تعمل الفواصل';

  @override
  String get withATail => 'مع التعبئة، تُملأ الفترات حتى الساعة.';

  @override
  String get adsShrinkTo =>
      'تتقلص الإعلانات لتناسب الفترة، ولا يتجاوز أي فاصل 5 دقائق.';

  @override
  String get aShortBreak =>
      'فاصل قصير قبل البرنامج، وفاصل كل 10 دقائق داخله (12 للأفلام)، عند فواصل المشاهد حين يمكن العثور عليها، والباقي بعده.';

  @override
  String get pickAutomaticFor =>
      'اختر تلقائي لفواصل مثل التلفزيون العادي، أو مخصص لإعدادها بنفسك.';

  @override
  String workingOn(Object current) {
    return 'جارٍ العمل على ⁨$current⁩…';
  }

  @override
  String get analysis => 'التحليل';

  @override
  String couldNotBe(Object failed) {
    return 'تعذّر تحليل ⁨$failed⁩ (تُعاد المحاولة إذا تغيّر الملف)';
  }

  @override
  String programsWithBreak(Object programsDone, Object programsTotal) {
    return 'برامج بنقاط فواصل: ⁨$programsDone⁩ من ⁨$programsTotal⁩';
  }

  @override
  String longVideosSplit(Object reelsDone, Object reelsTotal) {
    return 'مقاطع طويلة مقسّمة: ⁨$reelsDone⁩ من ⁨$reelsTotal⁩';
  }

  @override
  String folders(int folders, Object idCount) {
    String _temp0 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: '$folders مجلد  ·  ⁨$idCount⁩',
      many: '$folders مجلدًا  ·  ⁨$idCount⁩',
      few: '$folders مجلدات  ·  ⁨$idCount⁩',
      two: 'مجلدان  ·  ⁨$idCount⁩',
      one: 'مجلد واحد  ·  ⁨$idCount⁩',
      zero: 'لا مجلدات  ·  ⁨$idCount⁩',
    );
    return '$_temp0';
  }

  @override
  String fromCommercialPools(Object clips, int used) {
    String _temp0 = intl.Intl.pluralLogic(
      used,
      locale: localeName,
      other: '⁨$clips⁩ من $used مجموعة إعلانات.',
      many: '⁨$clips⁩ من $used مجموعة إعلانات.',
      few: '⁨$clips⁩ من $used مجموعات إعلانات.',
      two: '⁨$clips⁩ من مجموعتي إعلانات.',
      one: '⁨$clips⁩ من مجموعة إعلانات واحدة.',
      zero: '⁨$clips⁩ من دون مجموعات إعلانات.',
    );
    return '$_temp0';
  }

  @override
  String get breaksStartOnce =>
      'تبدأ الفواصل حين تحتوي مجموعة على مقاطع. أضف مجلدات فيها مقاطع فيديو إلى مجموعة.';

  @override
  String get breaksStartOnceA =>
      'تبدأ الفواصل حين تحتوي مجموعة على مقاطع. يجري الآن تقسيم مقاطعها الطويلة.';

  @override
  String get breaksStartOnceAPool =>
      'تبدأ الفواصل حين تحتوي مجموعة على مقاطع. أنشئ مجموعة أدناه.';

  @override
  String breaksAreOff(Object clips) {
    return 'الفواصل متوقفة. ⁨$clips⁩ جاهزة في مجموعاتك.';
  }

  @override
  String get breaksAreOff2 => 'الفواصل متوقفة.';

  @override
  String clips3(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n مقطع',
      many: '$n مقطعًا',
      few: '$n مقاطع',
      two: 'مقطعان',
      one: 'مقطع واحد',
      zero: 'لا مقاطع',
    );
    return '$_temp0';
  }

  @override
  String lastScanFailed(Object syncError) {
    return 'فشل آخر فحص: ⁨$syncError⁩';
  }

  @override
  String get newPool => 'مجموعة جديدة';

  @override
  String get pickTheFolders =>
      'اختر المجلدات على خادمك التي تضم الإعلانات والفواصل التعريفية. تخرج مقاطعها من قنواتك المعتادة وتملأ الفواصل بدلًا من ذلك. اضبط نوع المجموعة على الفواصل التعريفية لتفتتح مقاطعها الفواصل وتختمها.';

  @override
  String get pools => 'المجموعات';

  @override
  String get breakSettings => 'إعدادات الفواصل…';

  @override
  String get commercialBreaks => 'الفواصل الإعلانية';

  @override
  String get breakSettings2 => 'إعدادات الفواصل';

  @override
  String breakPointsAlso(Object ffmpegWarning, Object count) {
    return '⁨$ffmpegWarning⁩⁨$count⁩ تقع نقاط الفواصل أيضًا في مواضع أكثر طبيعية معه.';
  }

  @override
  String waiting(Object waiting) {
    return ' (⁨$waiting⁩ في الانتظار).';
  }

  @override
  String get fullStop => '.';

  @override
  String get longCommercialVideos =>
      'لا يمكن تقسيم مقاطع الإعلانات الطويلة التي بلا فصول على هذا الجهاز';

  @override
  String get installFfmpegTo => 'ثبّت ffmpeg لتقسيم مقاطع الإعلانات الطويلة';

  @override
  String get picturesOnThis =>
      'الصور على هذا الجهاز، الأحدث أولًا. تُصغَّر الكبيرة إلى 512 بكسل.';

  @override
  String get noPicturesOn =>
      'لا توجد صور على هذا الجهاز بعد. انسخ ملف PNG أو JPG إلى مجلد التنزيلات فيه أو إلى قرص USB، ثم حاول مرة أخرى.';

  @override
  String get lookingForPictures => 'جارٍ البحث عن صور…';

  @override
  String get couldntReadThePictures => 'تعذّرت قراءة الصور على هذا الجهاز.';

  @override
  String get nightingaleTvIsnt =>
      'لا يُسمح لـNightingale TV برؤية الصور على هذا الجهاز. اسمح له بـ\"الصور والفيديوهات\" من الإعدادات › التطبيقات › Nightingale TV › الأذونات في Android، ثم حاول مرة أخرى.';

  @override
  String get moveOkChooseEsc => '◀▶▲▼ تنقّل    OK اختيار    ESC إلغاء';

  @override
  String get chooseAPicture => 'اختر صورة';

  @override
  String thePoolHasnt(Object error) {
    return '⁨$error⁩  لم تتغير المجموعة.';
  }

  @override
  String nothingHasChanged(Object error) {
    return '⁨$error⁩  لم يتغير شيء.';
  }

  @override
  String get couldntReachTheServer => 'تعذّر الوصول إلى الخادم';

  @override
  String get tryAgain => 'حاول مرة أخرى';

  @override
  String get nothingInside => 'فارغ';

  @override
  String get noMovies => 'لا أفلام';

  @override
  String inside(Object childrenCount) {
    return '⁨$childrenCount⁩ بالداخل';
  }

  @override
  String get video => 'فيديو';

  @override
  String collection(Object name) {
    return '⁨$name⁩ (مجموعة)';
  }

  @override
  String get included => 'مضمّن';

  @override
  String get nothingInside2 => 'فارغ.';

  @override
  String get loadingFolders => 'جارٍ تحميل المجلدات…';

  @override
  String get pressOnA => 'اضغط ◀ على مكتبة لترى محتواها.';

  @override
  String get done => 'تم';

  @override
  String ticked(Object _pickedCount) {
    return 'تم تحديد ⁨$_pickedCount⁩';
  }

  @override
  String get nothingTickedYet =>
      'لم يُحدَّد شيء بعد. حدّد مكتبة لاستخدامها كلها، أو اضغط ◀ لتختار من محتواها.';

  @override
  String get wholeLibrary => 'المكتبة كلها';

  @override
  String get libraries => 'المكتبات';

  @override
  String get loadingLibraries => 'جارٍ تحميل المكتبات…';

  @override
  String get moveOkTick =>
      '▲▼ تنقّل    OK تحديد    ◀ فتح    ▶ رجوع للأعلى    ESC إلغاء';

  @override
  String foldersFor(Object poolName) {
    return 'مجلدات ⁨$poolName⁩';
  }

  @override
  String get chooseFolders => 'اختر المجلدات';

  @override
  String get chooseWhatPlays => 'اختر ما يُعرض على هذه القناة';

  @override
  String get endsEarly => 'ينتهي مبكرًا';

  @override
  String get madeFromThis =>
      'مُنشأة من برامج هذه القناة وأفلامها، وتُحدَّث مع المكتبة. غيّر أي شيء فتصبح لك.';

  @override
  String get fromTheLineup => 'من قائمة القنوات';

  @override
  String yesterday(Object t) {
    return 'أمس ⁨$t⁩';
  }

  @override
  String today(Object t) {
    return 'اليوم ⁨$t⁩';
  }

  @override
  String behind(Object d) {
    return 'متأخر ⁨$d⁩';
  }

  @override
  String hr(Object h) {
    return '⁨$h⁩ س';
  }

  @override
  String get underAMinute => 'أقل من دقيقة';

  @override
  String get noProgramming => 'لا برامج';

  @override
  String get today2 => 'اليوم';

  @override
  String get tuning => 'جارٍ الضبط…';

  @override
  String get offAir2 => 'خارج البث';

  @override
  String get noSignal => 'لا إشارة';

  @override
  String left(Object now) {
    return 'متبقٍ ⁨$now⁩';
  }

  @override
  String get nothingScheduled => 'لا شيء مُجدول';

  @override
  String get back => 'رجوع';

  @override
  String get sleep => 'النوم';

  @override
  String get menu => 'القائمة';

  @override
  String get nightingaleTvGuide => 'دليل NIGHTINGALE TV';

  @override
  String nowPlaying(Object title) {
    return 'يُعرض الآن: ⁨$title⁩';
  }

  @override
  String get mMenu => 'M القائمة';

  @override
  String get escBackTo => 'ESC العودة إلى التلفزيون';

  @override
  String get channelsTabsTime =>
      '▲▼ القنوات     ▲ علامات التبويب     ◀▶ الوقت     OK مشاهدة     ';

  @override
  String get color => 'اللون';

  @override
  String get channelsUsingIt =>
      'تعود القنوات التي تستخدمها إلى أيقونة افتراضية.';

  @override
  String get deleteThisIcon => 'هل تريد حذف هذه الأيقونة؟';

  @override
  String get uploadImage => 'رفع صورة…';

  @override
  String get pngJpgWebp =>
      'PNG أو JPG أو WebP أو GIF أو SVG. تُصغَّر الصور الكبيرة إلى 512 بكسل تلقائيًا.';

  @override
  String get genericBadgesOnly =>
      'شارات عامة فقط. ارفع شعار شبكة حقيقيًا ضمن \"أيقوناتي\".';

  @override
  String get tv => 'تلفزيون';

  @override
  String get useThisBadge => 'استخدام هذه الشارة';

  @override
  String get preview => 'معاينة';

  @override
  String get shape => 'الشكل';

  @override
  String get callLettersUp => 'رمز المحطة (حتى 5 أحرف)';

  @override
  String iconFor(Object name) {
    return 'أيقونة ⁨$name⁩';
  }

  @override
  String get couldntReadThat => 'تعذّرت قراءة تلك الصورة. جرّب صورة أخرى.';

  @override
  String get myIcons => 'أيقوناتي';

  @override
  String get showLogos => 'شعارات البرامج';

  @override
  String get badges => 'الشارات';

  @override
  String get builtIn => 'مدمجة';

  @override
  String get couldntMoveThe => 'تعذّر نقل الإعداد';

  @override
  String get send => 'إرسال';

  @override
  String thisBacksUp(Object counterpartName) {
    return 'ينسخ هذا ملفاتك الشخصية وقنواتك وإعداداتك احتياطيًا الآن ويفتحها في ⁨$counterpartName⁩، الذي يسألك قبل استعادتها. لا يتغير شيء هنا.';
  }

  @override
  String sendYourSetup(Object counterpartName) {
    return 'هل تريد إرسال إعدادك إلى ⁨$counterpartName⁩؟';
  }

  @override
  String get parentalControls => 'المراقبة الأبوية';

  @override
  String get notNow => 'ليس الآن';

  @override
  String bringMySetup(Object counterpartName) {
    return 'أحضر إعدادي إلى هنا من ⁨$counterpartName⁩';
  }

  @override
  String moveMySetup(Object counterpartName) {
    return 'انقل إعدادي إلى ⁨$counterpartName⁩';
  }

  @override
  String get uninstallingEitherOne =>
      'إزالة أيٍّ منهما قبل نقل الإعداد الذي تريد الاحتفاظ به تحذف ذلك الإعداد.';

  @override
  String andAreSeparate(Object appName, Object counterpartName) {
    return '⁨$appName⁩ و⁨$counterpartName⁩ تطبيقان منفصلان، لكل منهما ملفاته الشخصية وقنواته وإعداداته.';
  }

  @override
  String get thankYouFor => 'شكرًا لدعمك Nightingale TV!';

  @override
  String isAlsoOn(Object counterpartName) {
    return '⁨$counterpartName⁩ موجود أيضًا على هذا الجهاز';
  }

  @override
  String get aboutThisInstall => 'حول هذا التثبيت';

  @override
  String couldntOpen(Object counterpartName) {
    return 'تعذّر فتح ⁨$counterpartName⁩.';
  }

  @override
  String get nothingIsSet => 'لم يُعدّ شيء هنا بعد، لذا لا يوجد إعداد لنقله.';

  @override
  String yourSetupIs(Object counterpartName) {
    return 'إعدادك في طريقه إلى ⁨$counterpartName⁩';
  }

  @override
  String get guide => 'الدليل';

  @override
  String ofLabel(Object n, Object keysCount) {
    return '⁨$n⁩ من ⁨$keysCount⁩';
  }

  @override
  String get saving => 'جارٍ الحفظ…';

  @override
  String ofChosen(Object _checkedCount, Object total) {
    return 'تم اختيار ⁨$_checkedCount⁩ من ⁨$total⁩';
  }

  @override
  String get channelOrGroup => 'اسم القناة أو المجموعة';

  @override
  String get search => 'بحث';

  @override
  String get moveOkCheck => '▲▼ تنقّل    OK تحديد    ESC رجوع';

  @override
  String chooseChannels(Object name) {
    return 'اختر القنوات: ⁨$name⁩';
  }

  @override
  String get add => 'إضافة';

  @override
  String get readingThePlaylist => 'جارٍ قراءة قائمة التشغيل…';

  @override
  String nowThePlaylists(Object guideUrl) {
    return 'الحالي: دليل قائمة التشغيل، ⁨$guideUrl⁩';
  }

  @override
  String get leaveEmptyTo =>
      'اتركه فارغًا لاستخدام الدليل الذي تحدده قائمة التشغيل';

  @override
  String get xmltvGuideAddress => 'عنوان دليل XMLTV';

  @override
  String get guideOptional => 'الدليل (اختياري)';

  @override
  String get httpProviderExample =>
      'http://provider.example/get.php?username=…&type=m3u_plus';

  @override
  String get playlistAddress => 'عنوان قائمة التشغيل';

  @override
  String get playlist => 'قائمة التشغيل';

  @override
  String get myIptv => 'IPTV الخاص بي';

  @override
  String get useAnAddress => 'استخدم عنوانًا بدلًا من ذلك';

  @override
  String get chooseAFile => 'اختر ملفًا';

  @override
  String get chooseAnotherFile => 'اختر ملفًا آخر';

  @override
  String get moveOkSelectEscBack => '▲▼ تنقّل    OK اختيار    ESC رجوع';

  @override
  String edit(Object name) {
    return 'تعديل ⁨$name⁩';
  }

  @override
  String get addAnM3u => 'إضافة قائمة تشغيل M3U';

  @override
  String get m3uPlaylists => 'قوائم تشغيل M3U';

  @override
  String get xmltvGuides => 'أدلة XMLTV';

  @override
  String get anIptvPlaylist =>
      'قائمة تشغيل IPTV (عنوان ويب أو ملف)، مع دليل XMLTV إن كان لديك.';

  @override
  String get theChannelsAnd =>
      'قنوات موالف خادمك ودليله (هوائي أو جهاز كابل أو IPTV متصل به).';

  @override
  String readingSChannels(Object server) {
    return 'جارٍ قراءة قنوات ⁨$server⁩…';
  }

  @override
  String checkingLiveTv(Object server) {
    return 'جارٍ التحقق من البث المباشر على ⁨$server⁩…';
  }

  @override
  String get addALive => 'إضافة مصدر بث مباشر';

  @override
  String get itsChannelsLeave =>
      'تُزال قنواته من الدليل ومن مجموعاتها والمفضلة.';

  @override
  String get renameSource => 'إعادة تسمية المصدر';

  @override
  String get edit2 => 'تعديل';

  @override
  String get refreshNow => 'تحديث الآن';

  @override
  String get chooseChannels2 => 'اختر القنوات';

  @override
  String get playlistFile => 'ملف قائمة التشغيل';

  @override
  String get notRefreshedYet => 'لم يُحدَّث بعد';

  @override
  String refreshed(Object lastRefresh) {
    return 'حُدِّث ⁨$lastRefresh⁩';
  }

  @override
  String lastRefreshFailed(Object lastError) {
    return 'فشل آخر تحديث: ⁨$lastError⁩';
  }

  @override
  String get refreshing => 'جارٍ التحديث…';

  @override
  String ofChannels(Object label, Object keyCount, Object channelsCount) {
    return '⁨$label⁩ · ⁨$keyCount⁩ من ⁨$channelsCount⁩ قناة';
  }

  @override
  String get noSourcesYet => 'لا توجد مصادر بعد.';

  @override
  String get addSource => 'إضافة مصدر';

  @override
  String get realBroadcastsAnd =>
      'بث حقيقي وIPTV في دليلك: البث المباشر من خادمك، أو قائمة تشغيل M3U مع دليل XMLTV. تنضم قنواتها إلى القائمة بعد قنواتك.';

  @override
  String notStreamingOf(Object runningCount, Object streamLimit) {
    return 'لا يوجد بث. ⁨$runningCount⁩ من ⁨$streamLimit⁩ بث قيد الاستخدام.';
  }

  @override
  String get savePort => 'حفظ المنفذ';

  @override
  String get port => 'المنفذ';

  @override
  String get xmltv => 'XMLTV';

  @override
  String get tuner => 'الموالف';

  @override
  String get enterAPort => 'أدخل رقم منفذ.';

  @override
  String pinFor(Object name) {
    return 'رمز PIN لـ⁨$name⁩';
  }

  @override
  String get letPlexFind => 'دع Plex يعثر عليه تلقائيًا';

  @override
  String get discovery => 'الاكتشاف';

  @override
  String get encoder => 'المُرمِّز';

  @override
  String nowAtOnce(Object streamLimit) {
    return 'الحالي: ⁨$streamLimit⁩ في آن واحد. كل قناة تُشاهَد في مكان آخر تُحسب بثًا واحدًا.';
  }

  @override
  String get streamsAtOnce => 'عدد البث في آن واحد';

  @override
  String get quality => 'الجودة';

  @override
  String get lineups => 'قوائم القنوات';

  @override
  String get liveTvExport2 => 'تصدير البث المباشر';

  @override
  String get automaticDiscoveryIsnt =>
      'الاكتشاف التلقائي غير متاح على هذا الحاسوب. أضف الموالف في Plex أو Jellyfin أو Emby بعنوانه.';

  @override
  String get anyoneOnYour =>
      'يستطيع أي شخص على شبكتك المنزلية مشاهدة هذه القائمة.';

  @override
  String get watchYourChannels =>
      'شاهد قنواتك في Plex أو Jellyfin أو Emby أو أي تطبيق IPTV على شبكتك المنزلية. يجب أن يبقى Nightingale TV مفتوحًا لتُعرض.';

  @override
  String get offline => 'غير متصل';

  @override
  String get online => 'متصل';

  @override
  String get added => 'تمت الإضافة';

  @override
  String get chooseAServer => 'اختر خادمًا';

  @override
  String get whosSigningIn => 'من يسجّل الدخول؟';

  @override
  String get openPlexTv => 'افتح plex.tv/link';

  @override
  String get waitingForThe => 'في انتظار ربط الرمز…';

  @override
  String get goToPlex =>
      'انتقل إلى plex.tv/link على هاتفك أو حاسوبك وأدخل هذا الرمز.';

  @override
  String get signInWith => 'تسجيل الدخول باستخدام Plex';

  @override
  String get waitingForApproval => 'في انتظار الموافقة…';

  @override
  String onYourPhone(Object label) {
    return 'على هاتفك أو حاسوبك، افتح ⁨$label⁩ › ملفك الشخصي › Quick Connect، وأدخل هذا الرمز:';
  }

  @override
  String get quickConnect => 'Quick Connect';

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get password => 'كلمة المرور';

  @override
  String get username => 'اسم المستخدم';

  @override
  String signInTo2(Object name) {
    return 'تسجيل الدخول إلى ⁨$name⁩';
  }

  @override
  String get differentServer => 'خادم آخر';

  @override
  String get signInWithPassword => 'تسجيل الدخول بكلمة المرور';

  @override
  String get quickConnectUse => 'Quick Connect (استخدم هاتفك)';

  @override
  String get connect => 'اتصال';

  @override
  String get serverAddress => 'عنوان الخادم';

  @override
  String get connectToYour => 'اتصل بخادمك';

  @override
  String get nightingaleTvTurns =>
      'يحوّل Nightingale TV مقاطع الفيديو لديك إلى قنوات تعمل طوال الوقت مع دليل برامج. اتصل بـJellyfin أو Emby أو Plex أو YouTube أو بمجلد SMB مشترك، مثل جهاز NAS. تنقّل بين القنوات وشاهد ما يُعرض.';

  @override
  String get yourLibraryOn => 'مكتبتك.\nعلى الهواء، على مدار الساعة.';

  @override
  String get welcomeToNightingale => 'مرحبًا بك في Nightingale TV';

  @override
  String signInFor(Object name) {
    return 'تسجيل الدخول لـ⁨$name⁩';
  }

  @override
  String signInToAgain(Object name) {
    return 'تسجيل الدخول إلى ⁨$name⁩ مرة أخرى';
  }

  @override
  String get addAServer => 'إضافة خادم';

  @override
  String foundNewPrograms(Object list) {
    return 'عُثر على ⁨$list⁩. تبدأ البرامج الجديدة في العرض على قنواتها بعد ما يُعرض الآن مباشرة.';
  }

  @override
  String get libraryRefreshed => 'تم تحديث المكتبة';

  @override
  String get nothingNew => 'لا جديد';

  @override
  String get yourChannelsAre => 'قنواتك محدّثة.';

  @override
  String get refreshFailed => 'فشل التحديث';

  @override
  String get moveOkSelectEscBackTo =>
      '▲▼ تنقّل    OK اختيار    ESC العودة إلى التلفزيون';

  @override
  String get noPoolsYet => 'لا توجد مجموعات بعد';

  @override
  String updatedAt(Object fetchedAt, Object fetchedAt2) {
    return 'حُدِّث ⁨$fetchedAt⁩ في ⁨$fetchedAt2⁩';
  }

  @override
  String get libraryLabel => 'المكتبة';

  @override
  String get account => 'الحساب';

  @override
  String get mediaServer => 'خادم الوسائط';

  @override
  String get watching => 'المشاهدة';

  @override
  String get exitNightingaleTv => 'الخروج من Nightingale TV';

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get yourChannelLineup =>
      'ستُمسح قائمة قنواتك. تُحفظ الأيقونات المخصصة.';

  @override
  String get signOut2 => 'هل تريد تسجيل الخروج؟';

  @override
  String get nothingWasReset => 'لم يُعَد ضبط أي شيء';

  @override
  String get reset => 'إعادة الضبط';

  @override
  String get rebuildsTheDefault =>
      'يعيد إنشاء القنوات الافتراضية من مكتبتك. تُعاد الأسماء والأيقونات والأرقام التي غيّرتها إلى الافتراضي. تُحفظ القنوات التي أضفتها. تُحفظ نسخة احتياطية أولًا، فيمكنك استعادتها من النسخ الاحتياطي والاستعادة.';

  @override
  String get resetChannelLineup => 'هل تريد إعادة ضبط قائمة القنوات؟';

  @override
  String get resetChannelLineup2 => 'إعادة ضبط قائمة القنوات';

  @override
  String get refreshLibrary => 'تحديث المكتبة';

  @override
  String get refreshingLibrary => 'جارٍ تحديث المكتبة…';

  @override
  String get servers => 'الخوادم';

  @override
  String get manageServers => 'إدارة الخوادم';

  @override
  String get phoneRemote => 'جهاز التحكم بالهاتف';

  @override
  String get profiles => 'الملفات الشخصية';

  @override
  String get retroLook => 'المظهر القديم';

  @override
  String get playback => 'التشغيل';

  @override
  String get switchProfile => 'تبديل الملف الشخصي';

  @override
  String get sleepTimer => 'مؤقت النوم';

  @override
  String get backToTv => 'العودة إلى التلفزيون';

  @override
  String get removeAll => 'إزالة الكل';

  @override
  String pairedLastUsed(Object paired, Object lastUsed) {
    return 'اقتُرن ⁨$paired⁩ · آخر استخدام ⁨$lastUsed⁩';
  }

  @override
  String get noPhonesPaired => 'لا توجد هواتف مقترنة بعد.';

  @override
  String get pairedPhones => 'الهواتف المقترنة';

  @override
  String get blockedByThis => 'محظور بجدار الحماية في هذا الحاسوب';

  @override
  String get someWiFi =>
      'تفصل بعض شبكات Wi-Fi الأجهزة عن بعضها (وتُسمى عزل نقطة الوصول أو عزل العملاء). إن ظل الهاتف غير قادر على الاتصال، أوقف هذا الإعداد في شبكة Wi-Fi لديك.';

  @override
  String get thePhoneHas =>
      'يجب أن يكون الهاتف على شبكة Wi-Fi نفسها التي يتصل بها هذا التلفزيون، لا على شبكة ضيوف أو بيانات الجوال.';

  @override
  String get ifThePhone =>
      'إن لم يتمكن الهاتف من الاتصال، فربما يحظره جدار الحماية في هذا الحاسوب. افتح نافذة الأوامر على هذا الحاسوب وشغّل:';

  @override
  String get checkAgain => 'تحقق مرة أخرى';

  @override
  String get thenChooseCheck => 'ثم اختر تحقق مرة أخرى.';

  @override
  String get thisComputersFirewall =>
      'يمنع جدار الحماية في هذا الحاسوب الهواتف من الوصول إلى جهاز التحكم. للسماح لها، افتح نافذة الأوامر على هذا الحاسوب وشغّل:';

  @override
  String get notConfirmedYet => 'لم يُتحقق بعد · لم يتصل أي هاتف';

  @override
  String get working => 'يعمل';

  @override
  String workingLastUsed(Object name, Object lastUsed) {
    return 'يعمل · آخر استخدام من ⁨$name⁩، ⁨$lastUsed⁩';
  }

  @override
  String get theRemoteIs => 'جهاز التحكم متوقف.';

  @override
  String get orScanThe => 'أو امسح الرمز بكاميرا الهاتف.';

  @override
  String get andEnter => 'وأدخل  ';

  @override
  String get onYourPhoneOpen => 'على هاتفك، افتح';

  @override
  String get useYourPhoneAs =>
      'استخدم هاتفك جهاز تحكم: افتح صفحة ويب عليه لتغيير القنوات أو عرض الدليل أو الضغط على قناة لمشاهدتها. لا حاجة إلى تثبيت أي شيء.';

  @override
  String get everyPairedPhone =>
      'يتوقف كل هاتف مقترن عن العمل كجهاز تحكم حتى يمسح الرمز على هذه الشاشة مرة أخرى.';

  @override
  String get removeAllPhones => 'هل تريد إزالة كل الهواتف؟';

  @override
  String get thoseDidntMatch => 'الرمزان غير متطابقين. حاول مرة أخرى.';

  @override
  String get enterTheSame => 'أدخل الأرقام الأربعة نفسها مرة أخرى.';

  @override
  String get choose4Digits => 'اختر 4 أرقام.';

  @override
  String get thatPinIsnt => 'رمز PIN غير صحيح. حاول مرة أخرى.';

  @override
  String get clock => 'الساعة';

  @override
  String get captions2 => 'الترجمة';

  @override
  String get audio => 'الصوت';

  @override
  String get maximumStreamingBitrate => 'الحد الأقصى لمعدل البث';

  @override
  String get converting => 'التحويل';

  @override
  String get afterThisLong =>
      'بعد هذه المدة دون الضغط على أي زر، يسأل Nightingale TV إن كان أحد يشاهد. وإن لم تأتِ إجابة خلال دقيقة، يدخل في وضع النوم: يتوقف التشغيل ويتوقف خادمك عن البث. لا يحدث هذا أثناء ضبط مؤقت النوم.';

  @override
  String get askIfIm => 'اسألني إن كنت ما زلت أشاهد';

  @override
  String get liveTvStill => 'يظل البث المباشر ظاهرًا في لوحة التحكم.';

  @override
  String get offWhatYou =>
      'عند الإيقاف: ما تشاهده هنا لا يغيّر أبدًا عدد مرات التشغيل أو علامات المشاهدة أو نقاط الاستئناف على خادمك، ولا يظهر في لوحة تحكمه.';

  @override
  String get pauseSkipAnd =>
      'أوقف ما يُعرض مؤقتًا أو تخطَّ فيه أو أعد تشغيله. عند الإيقاف: تبقى كل قناة على مواعيدها، مثل التلفزيون الذي يعمل دائمًا.';

  @override
  String get pauseAndRewind => 'الإيقاف المؤقت والإرجاع';

  @override
  String get showsTheTime => 'يعرض الوقت في زاوية الصورة.';

  @override
  String get onScreenClock => 'ساعة على الشاشة';

  @override
  String get showACountdown =>
      'اعرض عدًّا تنازليًا قبل بدء الإعلانات وقبل عودة البرنامج.';

  @override
  String get breakNotices => 'تنبيهات الفواصل';

  @override
  String get theSizeOf => 'حجم الترجمة في كل البرامج والقنوات.';

  @override
  String get whileItsOn =>
      'أثناء تفعيله، يفك هذا الجهاز ترميز الصوت المحيطي (Dolby وDTS) بدلًا من تمريره إلى جهاز الاستقبال.';

  @override
  String get evensOutThe =>
      'يوازن مستوى الصوت أثناء المشاهدة: يُخفض صوت الإعلانات والبرامج الصاخبة ويُرفع صوت الهادئة، فلا تحتاج إلى جهاز التحكم.';

  @override
  String get volumeLeveling => 'موازنة مستوى الصوت';

  @override
  String get pickALower =>
      'اختر معدلًا أقل إن كانت البرامج تتقطع أو تتوقف للتحميل عبر Wi-Fi أو اتصال بعيد. الأصلي لا يُحوَّل أبدًا بسبب المعدل.';

  @override
  String get connectedThroughPlex => 'متصل عبر Plex Relay؛ الجودة محدودة.';

  @override
  String get offNightingaleTv =>
      'عند الإيقاف: يشغّل Nightingale TV ملفاتك الأصلية دائمًا بجودتها الكاملة، ولا يقوم خادمك بأي عمل إضافي. عند التفعيل: يحوّل خادمك البرنامج أو الفيلم فقط حين يتجاوز الحد الأقصى للمعدل، أو حين لا يمكن تشغيل الملف الأصلي. يستخدم التحويل معالج خادمك أو بطاقة رسوماته. تُعرض الإعلانات دائمًا بملفاتها الأصلية.';

  @override
  String get transcodeOnlyIf => 'التحويل عند الحاجة فقط (تجريبي)';

  @override
  String get longerVideosAd =>
      'تُقسَّم المقاطع الأطول (مجموعات الإعلانات) إلى إعلاناتها، عند الفصول أو حيث تصبح الصورة سوداء وصامتة.';

  @override
  String get videosOf5 => 'كل مقطع من 5 ثوانٍ إلى 3 دقائق يُعد إعلانًا واحدًا.';

  @override
  String get commercialsFillBreaks =>
      'تملأ الإعلانات الفواصل. اضبط النوع على الفواصل التعريفية لشارات المحطات ومقاطع \"سنعود بعد قليل\".';

  @override
  String get bumpersTakeAt =>
      'تشغل الفواصل التعريفية نصف الفاصل على الأكثر، إلا قبل العرض. ويُتخطى ما يتجاوز ذلك.';

  @override
  String stillToSplit(Object unsplit) {
    return '⁨$unsplit⁩ لم تُقسَّم بعد';
  }

  @override
  String longOnesSplit(int reelsCount) {
    String _temp0 = intl.Intl.pluralLogic(
      reelsCount,
      locale: localeName,
      other: '$reelsCount مقطع طويل قُسِّم إلى مقاطع',
      many: '$reelsCount مقطعًا طويلًا قُسِّم إلى مقاطع',
      few: '$reelsCount مقاطع طويلة قُسِّمت إلى مقاطع',
      two: 'مقطعان طويلان قُسِّما إلى مقاطع',
      one: 'مقطع طويل واحد قُسِّم إلى مقاطع',
      zero: 'لم يُقسَّم أي مقطع طويل',
    );
    return '$_temp0';
  }

  @override
  String get deletePool => 'حذف المجموعة';

  @override
  String get addFolders => 'إضافة مجلدات…';

  @override
  String get libraryLabel2 => 'المكتبة';

  @override
  String get noFoldersYet => 'لا توجد مجلدات بعد.';

  @override
  String get folders2 => 'المجلدات';

  @override
  String get type => 'النوع';

  @override
  String get poolName => 'اسم المجموعة';

  @override
  String get commercialPool => 'مجموعة إعلانات';

  @override
  String get itsVideosGo =>
      'تعود مقاطعها إلى قنواتك المعتادة. والفواصل التي كانت تأخذ منها تستخدم كل المجموعات بدلًا من ذلك.';

  @override
  String get now => 'الآن';

  @override
  String get watch => 'مشاهدة';

  @override
  String get tuning2 => 'جارٍ الضبط…';

  @override
  String get fullScreen => 'ملء الشاشة';

  @override
  String get noChannels => 'لا قنوات';

  @override
  String get theirChannelsProgramming =>
      'تُحذف قنواته وفتراته البرامجية وإعداداته، ويُسجَّل خروج هذا التلفزيون من خادمه.';

  @override
  String delete3(Object name) {
    return 'هل تريد حذف ⁨$name⁩؟';
  }

  @override
  String get giveTheProfile => 'أعطِ الملف الشخصي اسمًا.';

  @override
  String get deleteProfile => 'حذف الملف الشخصي';

  @override
  String get removePin => 'إزالة رمز PIN';

  @override
  String get setAPin => 'تعيين رمز PIN';

  @override
  String get changePin => 'تغيير رمز PIN';

  @override
  String get noPinAnyone => 'بلا رمز PIN. يمكن لأي شخص فتح هذا الملف الشخصي.';

  @override
  String get lockedThePin => 'مقفل. يلزم رمز PIN لفتح هذا الملف الشخصي.';

  @override
  String get pin => 'رمز PIN';

  @override
  String get showsAndMoviesWith => 'تُستبعد البرامج والأفلام غير المصنّفة.';

  @override
  String get allowedToWatch => 'المسموح بمشاهدته';

  @override
  String get kid => 'طفل';

  @override
  String get grownUp => 'بالغ';

  @override
  String get whoItsFor => 'لمن هذا الملف';

  @override
  String get color2 => 'اللون';

  @override
  String get editProfile => 'تعديل الملف الشخصي';

  @override
  String get newProfile => 'ملف شخصي جديد';

  @override
  String get watchingNow => 'يشاهد الآن';

  @override
  String get noPin => 'بلا رمز PIN';

  @override
  String get pinLocked => 'مقفل برمز PIN';

  @override
  String kid2(Object label, Object description) {
    return 'طفل · ⁨$label⁩ (⁨$description⁩)';
  }

  @override
  String get addProfile => 'إضافة ملف شخصي';

  @override
  String get everyoneGetsTheir =>
      'لكل شخص تسجيل دخوله إلى الخادم وقنواته وفتراته البرامجية. لا ترى ملفات الأطفال الشخصية إلا البرامج والأفلام المصنّفة لأعمارهم.';

  @override
  String enterSPin(Object name) {
    return 'أدخل رمز PIN لـ⁨$name⁩';
  }

  @override
  String get whosWatching => 'من يشاهد؟';

  @override
  String get moveOkChoose2 => '◀▶ تنقّل    OK اختيار';

  @override
  String get enterAGrownUps => 'أدخل رمز PIN لبالغ.';

  @override
  String get grownUpsOnly => 'للبالغين فقط';

  @override
  String get yourChannelYour => 'قناتك، بمظهرك';

  @override
  String get testPattern => 'نمط الاختبار';

  @override
  String get upNext8 => 'التالي  ·  8:00 م';

  @override
  String get thisDevice => 'هذا الجهاز';

  @override
  String get glow => 'التوهج';

  @override
  String get curvature => 'الانحناء';

  @override
  String get vignette => 'تعتيم الأطراف';

  @override
  String get mask => 'القناع';

  @override
  String get lines => 'الخطوط';

  @override
  String get scanlines => 'خطوط المسح';

  @override
  String get customCrtStyle => 'نمط CRT مخصص';

  @override
  String accent(Object label) {
    return 'لون التمييز (⁨$label⁩)';
  }

  @override
  String get overlayTheme => 'سمة العناصر المعروضة';

  @override
  String get crtEffect => 'تأثير CRT';

  @override
  String get surround => 'الإطار';

  @override
  String get pictureShape => 'شكل الصورة';

  @override
  String get surroundImage => 'صورة الإطار';

  @override
  String get notAvailableOn => 'غير متاح على هذا الجهاز';

  @override
  String get offTurnsOff =>
      'يوقف الإيقاف كل تأثيرات CRT على هذا الجهاز فقط. يبقى شكل الصورة والإطار وسمات العناصر المعروضة كما هي.';

  @override
  String get effectsOnThis => 'التأثيرات على هذا الجهاز';

  @override
  String get retroLook2 => 'المظهر القديم';

  @override
  String get theseSettingsApply =>
      'تنطبق هذه الإعدادات على الشاشات التي تشغّل التطبيق. ولا تنطبق على تصدير البث المباشر.';

  @override
  String get sameAsThe => 'مثل الملف الشخصي';

  @override
  String get streamsFromThis =>
      'يبقى البث من هذا الخادم دون هذا الحد. ويظل حد الملف الشخصي نفسه (التشغيل) ساريًا؛ ويُطبَّق الأقل منهما.';

  @override
  String qualityLimit(Object name) {
    return 'حد الجودة · ⁨$name⁩';
  }

  @override
  String mbps(Object toStringAsFixed) {
    return '⁨$toStringAsFixed⁩ ميغابت/ث';
  }

  @override
  String get itsProgramsLeave =>
      'تُزال برامجه من قنواتك، التي تحتفظ بأرقامها. تظهر المصادر ومجلدات الإعلانات الموجودة عليه كغير موجودة حتى تغيّرها.';

  @override
  String remove3(Object name) {
    return 'هل تريد إزالة ⁨$name⁩؟';
  }

  @override
  String get signingOutOf =>
      'تسجيل الخروج من هذا الملف الشخصي يغيّر خادمه الرئيسي.';

  @override
  String signedInAs(Object user) {
    return 'مسجّل الدخول باسم ⁨$user⁩';
  }

  @override
  String get mainServer => 'الخادم الرئيسي';

  @override
  String get qualityLimit2 => 'حد الجودة';

  @override
  String get moveDown => 'نقل لأسفل';

  @override
  String get moveUp => 'نقل لأعلى';

  @override
  String get signInAgain => 'تسجيل الدخول مرة أخرى';

  @override
  String get programsFromEvery =>
      'تنضم البرامج من كل الخوادم إلى قائمة واحدة. ويُشغَّل العنوان الموجود على عدة خوادم من أول خادم يستجيب في هذه القائمة (التشغيل من)؛ وإن توقف عن الاستجابة، يتولى التالي.';

  @override
  String get sleepingPressAny => 'في وضع النوم · اضغط أي زر للمشاهدة';

  @override
  String goingToSleep(Object seconds) {
    return 'الدخول في وضع النوم بعد ⁨$seconds⁩';
  }

  @override
  String get goingToSleep2 => 'الدخول في وضع النوم';

  @override
  String goingToSleepIn(Object hint) {
    return 'الدخول في وضع النوم بعد دقيقة واحدة. ⁨$hint⁩';
  }

  @override
  String get pressAnyButton => 'اضغط أي زر لمواصلة المشاهدة';

  @override
  String goingToSleepIn0(Object padLeft) {
    return 'الدخول في وضع النوم بعد 0:⁨$padLeft⁩';
  }

  @override
  String get keepWatching => 'مواصلة المشاهدة';

  @override
  String get areYouStill => 'هل ما زلت تشاهد؟';

  @override
  String sleepTimerMin(Object left) {
    return 'مؤقت النوم · متبقٍ ⁨$left⁩ د';
  }

  @override
  String get whatsOnNow => 'ما يُعرض الآن ليس له وقت انتهاء محدد.';

  @override
  String endOfThis(Object programEnd) {
    return 'نهاية هذا البرنامج · ⁨$programEnd⁩';
  }

  @override
  String get endOfThisProgram => 'نهاية هذا البرنامج';

  @override
  String get moveOkToggle => '▲▼◀▶ تنقّل    OK تبديل    ESC إلغاء';

  @override
  String get usedWhenNo =>
      'يُستخدم حين لا تُختار برامج. ويضيّق أيضًا نطاق الأفلام.';

  @override
  String get genres2 => 'الأنواع';

  @override
  String get includeMovies => 'تضمين الأفلام';

  @override
  String get add2 => 'إضافة…';

  @override
  String get notFoundOn => 'غير موجود على الخادم';

  @override
  String get collectionsFolders => 'المجموعات والمجلدات';

  @override
  String get playOrder => 'ترتيب التشغيل';

  @override
  String get clear => 'مسح';

  @override
  String get shows2 => 'البرامج';

  @override
  String get pickSomethingTo => 'اختر شيئًا لتشغيله.';

  @override
  String everyMovie(Object genreText) {
    return 'كل أفلام ⁨$genreText⁩';
  }

  @override
  String placedMovies(Object genreText) {
    return 'أفلام ⁨$genreText⁩';
  }

  @override
  String get placedMovies2 => 'أفلام';

  @override
  String get everyMovie2 => 'كل الأفلام';

  @override
  String everyShow(Object genreText) {
    return 'كل برامج ⁨$genreText⁩';
  }

  @override
  String placedShows(Object genreText) {
    return 'برامج ⁨$genreText⁩';
  }

  @override
  String get placedShows2 => 'برامج';

  @override
  String or(Object genresCount, Object last) {
    return '⁨$genresCount⁩ أو ⁨$last⁩';
  }

  @override
  String decadesGenres(Object decades, Object genres) {
    return '⁨$genres⁩ ⁨$decades⁩';
  }

  @override
  String get settingUpYour => 'جارٍ إعداد قنواتك';

  @override
  String get couldntLoadYour => 'تعذّر تحميل مكتبتك';

  @override
  String upNext(Object title) {
    return 'التالي: ⁨$title⁩';
  }

  @override
  String firstUp(Object title) {
    return 'أولًا: ⁨$title⁩';
  }

  @override
  String backTo(Object title) {
    return 'العودة إلى ⁨$title⁩';
  }

  @override
  String programmingResumesIn(Object left) {
    return 'تُستأنف البرامج بعد ⁨$left⁩';
  }

  @override
  String inLabel(Object commercialBreakLabel, Object left) {
    return '⁨$commercialBreakLabel⁩ بعد ⁨$left⁩';
  }

  @override
  String startingWith(Object title) {
    return 'بدءًا بـ⁨$title⁩';
  }

  @override
  String upNext2(Object start) {
    return 'التالي  ·  ⁨$start⁩';
  }

  @override
  String next2(Object start, Object title) {
    return 'التالي ⁨$start⁩: ⁨$title⁩';
  }

  @override
  String backOn(Object backOnAir) {
    return 'العودة ⁨$backOnAir⁩';
  }

  @override
  String get offTheAir2 => 'خارج البث';

  @override
  String get commercialBreak => 'فاصل إعلاني';

  @override
  String tryingAgainAt(Object end) {
    return 'إعادة المحاولة في ⁨$end⁩';
  }

  @override
  String get exitFullScreen => 'الخروج من ملء الشاشة';

  @override
  String get guide2 => 'الدليل';

  @override
  String thereIsNo(Object number) {
    return 'لا توجد قناة ⁨$number⁩';
  }

  @override
  String get liveChannelsCant => 'لا يمكن إيقاف قنوات البث المباشر مؤقتًا';

  @override
  String get curvatureAndGlow =>
      'الانحناء والتوهج متوقفان: لا يستطيع هذا الجهاز مواكبتهما';

  @override
  String get pressBackAgain => 'اضغط رجوع مرة أخرى للخروج';

  @override
  String backAt(Object backAt) {
    return 'العودة في ⁨$backAt⁩';
  }

  @override
  String get live => 'مباشر';

  @override
  String get newLabel => 'جديد';

  @override
  String nowPlayingOn(Object name) {
    return 'يُعرض الآن على ⁨$name⁩';
  }

  @override
  String ch(Object padLeft) {
    return 'قناة ⁨$padLeft⁩';
  }

  @override
  String get paused => 'متوقف مؤقتًا';

  @override
  String get seekBar => 'شريط التقدم';

  @override
  String get live2 => 'مباشر';

  @override
  String get forward30 => 'تقديم 30';

  @override
  String get pause => 'إيقاف مؤقت';

  @override
  String get play => 'تشغيل';

  @override
  String get back10 => 'إرجاع 10';

  @override
  String get restart => 'من البداية';

  @override
  String somethingWentWrong2(Object status) {
    return 'حدث خطأ (⁨$status⁩).';
  }

  @override
  String get thatIsTooBig => 'هذا كبير جدًا.';

  @override
  String get notFound => 'غير موجود.';

  @override
  String get youCantDo => 'لا يمكنك فعل ذلك.';

  @override
  String get cantReachThe => 'تعذّر الوصول إلى الخادم. تحقق من أنه يعمل.';

  @override
  String signOut3(Object userName) {
    return 'تسجيل خروج ⁨$userName⁩';
  }

  @override
  String get changePassword => 'تغيير كلمة المرور';

  @override
  String get users => 'المستخدمون';

  @override
  String get backups2 => 'النسخ الاحتياطية';

  @override
  String get serverAndSign => 'الخادم وتسجيل الدخول';

  @override
  String get channels5 => 'القنوات';

  @override
  String get thatProfileIsntYours =>
      'ذلك الملف الشخصي ليس لك، أو لم يعد موجودًا.';

  @override
  String get download => 'تنزيل';

  @override
  String get itReplacesThe => 'يستبدل الملفات الشخصية والقنوات والإعدادات هنا.';

  @override
  String get restoreThisBackup => 'هل تريد استعادة هذه النسخة الاحتياطية؟';

  @override
  String get restoring => 'جارٍ الاستعادة…';

  @override
  String get restoreFromAFile => 'الاستعادة من ملف…';

  @override
  String get downloadABackup => 'تنزيل نسخة احتياطية الآن';

  @override
  String get aBackupHoldsThe =>
      'تضم النسخة الاحتياطية الملفات الشخصية والقنوات والفترات والشعارات وإعدادات التصدير وحسابات المستخدمين (لا تتضمن أبدًا كلمات المرور أو رموز تسجيل الدخول).';

  @override
  String get restoredTheBackup2 => 'تمت استعادة النسخة الاحتياطية.';

  @override
  String fromItReplaces(Object whenValue, Object device, Object profiles) {
    return 'من ⁨$whenValue⁩ (⁨$device⁩): ⁨$profiles⁩. يستبدل الملفات الشخصية والقنوات والإعدادات هنا.';
  }

  @override
  String nextAiring2(Object start, Object end) {
    return 'العرض التالي: ⁨$start⁩ ⁨$end⁩';
  }

  @override
  String programsInIts(Object total) {
    return '⁨$total⁩ برنامج في قائمة تشغيلها.';
  }

  @override
  String get workingOutWhat => 'جارٍ تحديد ما تعرضه…';

  @override
  String get later => 'لاحقًا';

  @override
  String get earlier => 'سابقًا';

  @override
  String get eachAiringPlays =>
      'يعرض كل عرض الحلقات التالية لكل موضع بالترتيب، ثم يبدأ من جديد إن تبقّى وقت.';

  @override
  String get aLineupOf => 'قائمة برامج';

  @override
  String get whatItPlays2 => 'ما تعرضه';

  @override
  String get onlyPartOf => 'جزء من العام فقط';

  @override
  String get runsPastMidnight => 'تمتد بعد منتصف الليل إلى اليوم التالي.';

  @override
  String get whenLabel => 'الموعد';

  @override
  String get aNewChannelFor => 'قناة جديدة لهذه الفترة';

  @override
  String get channel3 => 'القناة';

  @override
  String get blocks => 'الفترات';

  @override
  String get newBlock => 'فترة جديدة';

  @override
  String get programmingBlock => 'فترة برامجية';

  @override
  String get aBlockTakes =>
      'تتولى الفترة قناة في أوقات محددة: \"رسوم صباح السبت المتحركة\"، أيام السبت من 7 صباحًا حتى الظهر.';

  @override
  String get overlayTheme2 => 'سمة العناصر المعروضة';

  @override
  String get crtEffect2 => 'تأثير CRT';

  @override
  String get chooseSurroundImage => 'اختر صورة الإطار…';

  @override
  String get surround2 => 'الإطار';

  @override
  String get pictureShape2 => 'شكل الصورة';

  @override
  String get chooseOfflineImage => 'اختر صورة عدم الاتصال…';

  @override
  String get fillerPool2 => 'مجموعة التعبئة';

  @override
  String minutes(Object inMinutes) {
    return '⁨$inMinutes⁩ دقيقة';
  }

  @override
  String get slotLength2 => 'طول الفترة';

  @override
  String get everyProgramStarts =>
      'يبدأ كل برنامج في موعده. وتملأ التعبئة باقي كل فترة.';

  @override
  String get itLeavesThe => 'تُزال من قائمة القنوات.';

  @override
  String get itsProgrammingBlocks => 'وتُزال فتراتها البرامجية أيضًا.';

  @override
  String get removeThisChannel => 'إزالة هذه القناة';

  @override
  String get channelLogo2 => 'شعار القناة';

  @override
  String get editCustomBreaks => 'تعديل الفواصل المخصصة…';

  @override
  String get musicChannelsOnlyShuffle =>
      'قنوات الموسيقى تُخلط فقط، ولا يتكرر الفنان نفسه مرتين متتاليتين أبدًا.';

  @override
  String get playOrder2 => 'ترتيب التشغيل';

  @override
  String get saveWhatIt => 'حفظ ما تعرضه';

  @override
  String get canBeA => 'يمكن أن تكون القناة الأساسية لبرنامج لعرض أحدث حلقاته.';

  @override
  String get hiddenFromThe => 'مخفية من الدليل';

  @override
  String get chooseIcon => 'اختر أيقونة…';

  @override
  String get icon => 'الأيقونة';

  @override
  String get saveNameAnd => 'حفظ الاسم والرقم';

  @override
  String get aChannelAlready =>
      'القناة التي تحمل ذلك الرقم بالفعل تأخذ مكان هذه القناة.';

  @override
  String get number3 => 'الرقم';

  @override
  String get nameAndNumber => 'الاسم والرقم';

  @override
  String get decadesNoneAny => 'العقود (بلا تحديد: أي عقد)';

  @override
  String get genresNoneAny => 'الأنواع (بلا تحديد: أي نوع)';

  @override
  String musicVideos(Object musicVideos) {
    return 'مقاطع الفيديو الموسيقية (⁨$musicVideos⁩)';
  }

  @override
  String songs(Object songs) {
    return 'الأغاني (⁨$songs⁩)';
  }

  @override
  String get newMusicChannel => 'قناة موسيقى جديدة';

  @override
  String get aNightlySlot =>
      'فترة ليلية لأحدث حلقات البرامج، على القناة الأساسية لكل برنامج.';

  @override
  String get mainSettings => 'الإعدادات الرئيسية';

  @override
  String get glow2 => 'التوهج';

  @override
  String get curvature2 => 'الانحناء';

  @override
  String get vignette2 => 'تعتيم الأطراف';

  @override
  String get mask2 => 'القناع';

  @override
  String get lines2 => 'الخطوط';

  @override
  String get scanlines2 => 'خطوط المسح';

  @override
  String get customCrtStyle2 => 'نمط CRT مخصص';

  @override
  String accent2(Object label) {
    return 'لون التمييز (⁨$label⁩)';
  }

  @override
  String get hidden => 'مخفية';

  @override
  String get blockChannel2 => 'قناة الفترة';

  @override
  String live3(Object source) {
    return 'مباشر · ⁨$source⁩';
  }

  @override
  String ofChannels2(Object shownCount, Object channelsCount) {
    return '⁨$shownCount⁩ من ⁨$channelsCount⁩ قناة';
  }

  @override
  String get searchChannels => 'البحث في القنوات';

  @override
  String get resetLineup => 'إعادة ضبط قائمة القنوات';

  @override
  String get everyChannelEdit =>
      'يُتجاهل كل تعديل على القنوات وتُنشأ القائمة الافتراضية من جديد. تُحفظ القنوات التي أضفتها. تُحفظ نسخة احتياطية أولًا.';

  @override
  String get musicChannel => 'قناة موسيقى';

  @override
  String get newBlockChannel => 'قناة فترة جديدة';

  @override
  String get channelsOwnPlans => 'خطط القنوات الخاصة';

  @override
  String get setTypeBumpers => 'ضبط النوع: الفواصل التعريفية';

  @override
  String get setTypeCommercials => 'ضبط النوع: الإعلانات';

  @override
  String get chooseFolders2 => 'اختر المجلدات…';

  @override
  String get plansThatDrew =>
      'الخطط التي كانت تأخذ منها تستخدم كل المجموعات بدلًا من ذلك، وتعود مقاطعها إلى القنوات.';

  @override
  String get renamePool => 'إعادة تسمية المجموعة';

  @override
  String get poolActions => 'إجراءات المجموعة';

  @override
  String get aPoolIs =>
      'المجموعة هي مجموعة من مجلدات المكتبة تملأ مقاطعها الفواصل بدلًا من عرضها. ويحدد نوع المجموعة ما إذا كانت مقاطعها تُعرض كإعلانات أو كفواصل تعريفية تفتتح الفواصل وتختمها.';

  @override
  String get pools2 => 'المجموعات';

  @override
  String get breaks => 'الفواصل';

  @override
  String clipsInAll(Object clips) {
    return '⁨$clips⁩ مقطع في كل مجموعات الإعلانات.';
  }

  @override
  String get tunerAddress => 'عنوان الموالف';

  @override
  String get changePort => 'تغيير المنفذ';

  @override
  String get exportThisProfile => 'تصدير هذا الملف الشخصي';

  @override
  String get letsPlexAnd =>
      'يتيح لـPlex وغيره العثور على الموالفات على الشبكة.';

  @override
  String get discovery2 => 'الاكتشاف';

  @override
  String get encoder2 => 'المُرمِّز';

  @override
  String automaticOnThis(Object streamLimitInUse) {
    return 'تلقائي: ⁨$streamLimitInUse⁩ على هذا الجهاز.';
  }

  @override
  String get streamsAtOnce2 => 'عدد البث في آن واحد';

  @override
  String get quality2 => 'الجودة';

  @override
  String get settings => 'الإعدادات';

  @override
  String get eachExportedProfile =>
      'كل ملف شخصي مُصدَّر هو موالف لـPlex أو Jellyfin أو Emby. أضفه في إعدادات DVR فيها بعنوانه.';

  @override
  String get channelsInThis => 'القنوات في هذه المجموعة';

  @override
  String get chooseChannels3 => 'اختر القنوات…';

  @override
  String channels7(Object channelIds) {
    return '⁨$channelIds⁩ قناة';
  }

  @override
  String get itsChannelsStay => 'تبقى قنواتها في قائمة القنوات.';

  @override
  String get renameGroup => 'إعادة تسمية المجموعة';

  @override
  String get groupActions => 'إجراءات المجموعة';

  @override
  String get yourGroup => 'مجموعتك';

  @override
  String get theOrderOf => 'ترتيب علامات التبويب في الدليل، وأيها يظهر.';

  @override
  String get guideTabs => 'علامات تبويب الدليل';

  @override
  String get make => 'إنشاء';

  @override
  String get breaksBetweenPrograms => 'فواصل بين البرامج';

  @override
  String breaksInside2(int mids) {
    String _temp0 = intl.Intl.pluralLogic(
      mids,
      locale: localeName,
      other: '$mids فاصل داخلي',
      many: '$mids فاصلًا داخليًا',
      few: '$mids فواصل داخلية',
      two: 'فاصلان داخليان',
      one: 'فاصل داخلي واحد',
      zero: 'بلا فواصل داخلية',
    );
    return '$_temp0';
  }

  @override
  String songs2(Object songs) {
    return '⁨$songs⁩ أغنية';
  }

  @override
  String get newEpisode => 'حلقة جديدة';

  @override
  String get noChannelsYet2 => 'لا توجد قنوات بعد.';

  @override
  String get noGuide => 'بلا دليل';

  @override
  String get noneShown => 'لا شيء ظاهر';

  @override
  String get allShown => 'الكل ظاهر';

  @override
  String channels8(Object name) {
    return '⁨$name⁩: القنوات';
  }

  @override
  String get orChooseA => 'أو اختر ملف دليل…';

  @override
  String get emptyThePlaylists =>
      'فارغ: دليل قائمة التشغيل نفسها، إن كانت تحدد دليلًا.';

  @override
  String get guideAddressXmltv => 'عنوان الدليل (XMLTV، اختياري)';

  @override
  String get orChooseAPlaylist => 'أو اختر ملف قائمة تشغيل…';

  @override
  String get leaveEmptyToKeep => 'اتركه فارغًا للإبقاء على ملف قائمة التشغيل.';

  @override
  String get httpPlaylistM3u => 'http://…/playlist.m3u';

  @override
  String get files => 'الملفات';

  @override
  String get itsChannelsJoin =>
      'تنضم قنواته ما دام هذا الملف الشخصي مسجّل الدخول إلى ذلك الخادم.';

  @override
  String guide3(Object guideFile) {
    return 'الدليل: ⁨$guideFile⁩';
  }

  @override
  String playlistFile2(Object playlistFile) {
    return 'ملف قائمة التشغيل: ⁨$playlistFile⁩';
  }

  @override
  String refreshed2(Object last, Object context) {
    return 'حُدِّث ⁨$last⁩ ⁨$context⁩';
  }

  @override
  String get itsChannelsLeaveThe =>
      'تُزال قنواته من قائمة القنوات والمجموعات والمفضلة.';

  @override
  String read(Object fetched, Object context) {
    return 'قُرئ ⁨$fetched⁩ ⁨$context⁩.';
  }

  @override
  String showsEpisodesMovies(
    Object series,
    Object episodes,
    Object movies,
    Object songs,
    Object musicVideos,
    Object commercials,
  ) {
    return '⁨$series⁩ برنامج · ⁨$episodes⁩ حلقة · ⁨$movies⁩ فيلم · ⁨$songs⁩ أغنية · ⁨$musicVideos⁩ فيديو موسيقي · ⁨$commercials⁩ فيديو إعلاني';
  }

  @override
  String fromAs(Object server, Object user) {
    return 'من ⁨$server⁩ باسم ⁨$user⁩.';
  }

  @override
  String libraryLabel3(Object name) {
    return '⁨$name⁩: المكتبة';
  }

  @override
  String get removeThePin => 'إزالة رمز PIN';

  @override
  String get pinOptional => 'رمز PIN (اختياري)';

  @override
  String get newPinLeave => 'رمز PIN جديد (اتركه فارغًا للإبقاء عليه)';

  @override
  String colour(Object i) {
    return 'اللون ⁨$i⁩';
  }

  @override
  String get colour2 => 'اللون';

  @override
  String get itsChannelsBlocks =>
      'تُحذف قنواته وفتراته وإعداداته. تُحفظ نسخة احتياطية أولًا.';

  @override
  String get exported => 'مُصدَّر';

  @override
  String kid3(Object label) {
    return 'طفل · ⁨$label⁩';
  }

  @override
  String get noProfilesAre => 'لا توجد ملفات شخصية مخصصة لك بعد. اسأل المسؤول.';

  @override
  String signIn2(Object name) {
    return 'تسجيل دخول ⁨$name⁩';
  }

  @override
  String get theLibraryIs =>
      'تُقرأ المكتبة مرة أخرى؛ تنضم برامج الخادم إلى القنوات عند الانتهاء.';

  @override
  String get itsLibraryIs =>
      'تُقرأ مكتبته وتُنشأ قنواته. يستغرق هذا دقيقة أو دقيقتين.';

  @override
  String isSignedIn(Object name) {
    return '⁨$name⁩ مسجّل الدخول.';
  }

  @override
  String get couldntDoThat => 'تعذّر ذلك. حاول مرة أخرى.';

  @override
  String get itsChannelsStayIt =>
      'تبقى قنواته؛ ويحتاج إلى تسجيل الدخول للتشغيل.';

  @override
  String signOut4(Object name) {
    return 'هل تريد تسجيل خروج ⁨$name⁩؟';
  }

  @override
  String get signingIn => 'جارٍ تسجيل الدخول…';

  @override
  String wasSignedIn(Object server, Object user) {
    return 'كان مسجّل الدخول إلى ⁨$server⁩ باسم ⁨$user⁩. سجّل الدخول مرة أخرى.';
  }

  @override
  String signedInTo(Object server, Object user) {
    return 'مسجّل الدخول إلى ⁨$server⁩ باسم ⁨$user⁩.';
  }

  @override
  String get profileName => 'اسم الملف الشخصي';

  @override
  String get nameAProfile =>
      'سمِّ ملفًا شخصيًا، وسجّل دخوله إلى خادم الوسائط لديك، فتُنشأ قنواته وتُصدَّر.';

  @override
  String get chooseABackup => 'اختر ملف نسخة احتياطية…';

  @override
  String get moveAHousehold =>
      'انقل منزلًا إلى هنا من تلفزيون أو خادم آخر: ملفاته الشخصية وقنواته وفتراته وشعاراته وإعدادات التصدير.';

  @override
  String get restoreABackup => 'استعادة نسخة احتياطية';

  @override
  String get theServerIs => 'جارٍ تشغيل الخادم…';

  @override
  String get itsProgramsLeaveThe =>
      'تُزال برامجه من القنوات، التي تحتفظ بأرقامها. تظهر المصادر ومجلدات الإعلانات الموجودة عليه كغير موجودة حتى تغيّرها.';

  @override
  String addAServerTo(Object name) {
    return 'إضافة خادم إلى ⁨$name⁩';
  }

  @override
  String servers2(Object name) {
    return '⁨$name⁩: الخوادم';
  }

  @override
  String get makeAccountAnd => 'إنشاء حساب وتسجيل الدخول';

  @override
  String get setPasswordAnd => 'تعيين كلمة المرور وتسجيل الدخول';

  @override
  String get passwordAgain => 'كلمة المرور مرة أخرى';

  @override
  String get atLeast8 => '8 أحرف على الأقل.';

  @override
  String get userName => 'اسم المستخدم';

  @override
  String get adminAccount => 'حساب المسؤول';

  @override
  String get makeTheFirst => 'أنشئ أول حساب مسؤول.';

  @override
  String get setANew => 'عيّن كلمة مرور جديدة لحساب مسؤول.';

  @override
  String get thisSetupLink =>
      'رابط الإعداد هذا مستخدم من قبل، أو أنه من تشغيل سابق. افتح أحدث رابط من سجل الخادم، أو سجّل الدخول.';

  @override
  String get thePasswordsDont => 'كلمتا المرور غير متطابقتين.';

  @override
  String get newPasswordAgain => 'كلمة المرور الجديدة مرة أخرى';

  @override
  String get newPassword => 'كلمة المرور الجديدة';

  @override
  String get currentPassword => 'كلمة المرور الحالية';

  @override
  String get passwordChangedYour =>
      'تم تغيير كلمة المرور. سُجِّل خروجك من المتصفحات الأخرى.';

  @override
  String get theNewPasswords => 'كلمتا المرور الجديدتان غير متطابقتين.';

  @override
  String get theyAreSigned => 'يُسجَّل خروجه ولا يستطيع تسجيل الدخول مرة أخرى.';

  @override
  String get cantSignIn => 'لا يستطيع تسجيل الدخول؛ سُجِّل خروجه من كل مكان.';

  @override
  String get usersReachOnly =>
      'لا يصل المستخدمون إلا إلى الملفات الشخصية أدناه.';

  @override
  String get adminsCanDo =>
      'يستطيع المسؤولون فعل كل شيء، في كل الملفات الشخصية.';

  @override
  String get admin => 'مسؤول';

  @override
  String get user => 'مستخدم';

  @override
  String get leaveEmptyToKeepIt =>
      'اتركه فارغًا للإبقاء عليه. تعيين كلمة مرور يسجّل خروجه من الأماكن الأخرى.';

  @override
  String get needsAPassword =>
      'يحتاج إلى كلمة مرور قبل أن يستطيع تسجيل الدخول.';

  @override
  String get addUser => 'إضافة مستخدم';

  @override
  String get needsAPassword2 => 'يحتاج إلى كلمة مرور';

  @override
  String get noProfiles => 'لا ملفات شخصية';

  @override
  String get pad => 'حشو';

  @override
  String clips4(Object name, Object clips) {
    return '⁨$name⁩  ·  ⁨$clips⁩ مقطع';
  }

  @override
  String get clipsFrom2 => 'المقاطع من';

  @override
  String get channelsUsingItGo =>
      'تعود القنوات التي تستخدمها إلى أيقونة مدمجة.';

  @override
  String get uploading => 'جارٍ الرفع…';

  @override
  String get noneOfYourShows => 'لا يوجد لأي من برامجك صورة شعار على خادمك.';

  @override
  String get chooseAnIcon => 'اختر أيقونة';

  @override
  String get couldntCopySelect => 'تعذّر النسخ. حدّد النص وانسخه.';

  @override
  String copy(Object label) {
    return 'نسخ ⁨$label⁩';
  }

  @override
  String get home => 'الرئيسية';

  @override
  String get thereIsNoPage => 'لا توجد صفحة هنا.';

  @override
  String get enterPin => 'أدخل رمز PIN';

  @override
  String get thisIsA =>
      'هذا ملف شخصي لطفل. يتطلب تغيير إعداداته رمز PIN لبالغ.';

  @override
  String hasAPin(Object name) {
    return 'لـ⁨$name⁩ رمز PIN.';
  }

  @override
  String get profile => 'الملف الشخصي';

  @override
  String get changingAKid =>
      'يتطلب تغيير إعدادات ملف شخصي لطفل رمز PIN لملف شخصي لبالغ.';

  @override
  String get aGrownUps => 'رمز PIN لبالغ';

  @override
  String get thisProfile => 'هذا الملف الشخصي';

  @override
  String movies3(Object movies) {
    return 'الأفلام (⁨$movies⁩)';
  }

  @override
  String get shows3 => 'البرامج';

  @override
  String remove4(Object label) {
    return 'إزالة ⁨$label⁩';
  }

  @override
  String notFoundOnThe(Object label) {
    return '⁨$label⁩ · غير موجود على الخادم';
  }

  @override
  String get dragACollection =>
      'اسحب مجموعة أو مجلدًا أو فيلمًا إلى هنا، أو استخدم زر الإضافة الخاص به.';

  @override
  String get collectionsAndFolders => 'المجموعات والمجلدات';

  @override
  String add3(Object name) {
    return 'إضافة ⁨$name⁩';
  }

  @override
  String added2(Object name) {
    return 'تمت إضافة ⁨$name⁩';
  }

  @override
  String get dragToAdd => 'اسحب للإضافة';

  @override
  String get languageAutomatic => 'تلقائي';

  @override
  String dateAtTime(String date, String time) {
    return '⁨$date⁩، ⁨$time⁩';
  }

  @override
  String connectingTo(Object server) {
    return 'جارٍ الاتصال بـ⁨$server⁩…';
  }

  @override
  String get yourServerLower => 'خادمك';

  @override
  String noServerFoundAt(Object address) {
    return 'لم يُعثر على خادم Jellyfin أو Emby أو Plex في ⁨$address⁩.';
  }

  @override
  String captionsValue(Object name) {
    return 'الترجمة: ⁨$name⁩';
  }

  @override
  String channelOverrides(int count) {
    return '$count قناة لها إعدادها الخاص (تعديل القنوات).';
  }

  @override
  String noShowLogosOn(Object kind) {
    return 'لا يوجد لأي من برامجك صورة شعار على خادم ⁨$kind⁩ لديك.';
  }

  @override
  String fileChosen(Object name) {
    return 'الملف: ⁨$name⁩';
  }

  @override
  String get theOneChosenBefore => 'المختار سابقًا';

  @override
  String streamingChannels(
    int count,
    Object channels,
    Object viewers,
    Object running,
    Object limit,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'بث القنوات ⁨$channels⁩ · المشاهدون: ⁨$viewers⁩. ⁨$running⁩ من ⁨$limit⁩ بث قيد الاستخدام.',
      many:
          'بث القنوات ⁨$channels⁩ · المشاهدون: ⁨$viewers⁩. ⁨$running⁩ من ⁨$limit⁩ بث قيد الاستخدام.',
      few:
          'بث القنوات ⁨$channels⁩ · المشاهدون: ⁨$viewers⁩. ⁨$running⁩ من ⁨$limit⁩ بث قيد الاستخدام.',
      two:
          'بث القناتين ⁨$channels⁩ · المشاهدون: ⁨$viewers⁩. ⁨$running⁩ من ⁨$limit⁩ بث قيد الاستخدام.',
      one:
          'بث القناة ⁨$channels⁩ · المشاهدون: ⁨$viewers⁩. ⁨$running⁩ من ⁨$limit⁩ بث قيد الاستخدام.',
      zero:
          'بث القنوات ⁨$channels⁩ · المشاهدون: ⁨$viewers⁩. ⁨$running⁩ من ⁨$limit⁩ بث قيد الاستخدام.',
    );
    return '$_temp0';
  }

  @override
  String exportThisLineup(Object name) {
    return '⁨$name⁩: تصدير قائمة القنوات هذه';
  }

  @override
  String exportThisLineupKid(Object name) {
    return '⁨$name⁩ (طفل): تصدير قائمة القنوات هذه';
  }

  @override
  String encoderInUse(Object encoder) {
    return 'المُرمِّز المستخدم: ⁨$encoder⁩';
  }

  @override
  String get checking => 'جارٍ التحقق…';

  @override
  String countShows(int count) {
    return '$count برنامج';
  }

  @override
  String countEpisodes(int count) {
    return '$count حلقة';
  }

  @override
  String countMovies(int count) {
    return '$count فيلم';
  }

  @override
  String countSongs(int count) {
    return '$count أغنية';
  }

  @override
  String countMusicVideos(int count) {
    return '$count فيديو موسيقي';
  }

  @override
  String countHidden(int count) {
    return '$count مخفية';
  }

  @override
  String countOnTheAir(int count) {
    return '$count على الهواء';
  }

  @override
  String countProgrammingBlocks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count فترة برامجية',
      many: '$count فترة برامجية',
      few: '$count فترات برامجية',
      two: 'فترتان برامجيتان',
      one: 'فترة برامجية واحدة',
      zero: 'لا فترات برامجية',
    );
    return '$_temp0';
  }

  @override
  String perServerStats(Object name, Object stats) {
    return '⁨$name⁩: ⁨$stats⁩';
  }

  @override
  String get yourServerHasNothingNew =>
      'لا جديد على خادمك منذ آخر تحديث. تظهر الملفات الجديدة هنا بعد أن يفحصها الخادم: إن أضفت بعضها للتو، فافحص المكتبة على الخادم أولًا، ثم حدّث مرة أخرى.';

  @override
  String serverHasNothingNew(Object server) {
    return 'لا جديد على ⁨$server⁩ منذ آخر تحديث. تظهر الملفات الجديدة هنا بعد أن يفحصها الخادم: إن أضفت بعضها للتو، فافحص المكتبة على الخادم أولًا، ثم حدّث مرة أخرى.';
  }

  @override
  String get updateWatchStatusOnYourServer => 'تحديث حالة المشاهدة على خادمك';

  @override
  String get updateWatchStatusOnYourServers => 'تحديث حالة المشاهدة على خوادمك';

  @override
  String updateWatchStatusOn(Object name) {
    return 'تحديث حالة المشاهدة على ⁨$name⁩';
  }

  @override
  String get poolFoldersBumpers =>
      'كل مقطع فيديو في هذه المجلدات (والمجلدات الموجودة داخلها) يفتتح الفواصل ويختمها، ولا يُعرض أبدًا كبرنامج.';

  @override
  String get poolFoldersCommercials =>
      'كل مقطع فيديو في هذه المجلدات (والمجلدات الموجودة داخلها) يملأ الفواصل، ولا يُعرض أبدًا كبرنامج.';

  @override
  String get newPin => 'رمز PIN جديد';

  @override
  String namedPin(Object name) {
    return 'رمز PIN لـ⁨$name⁩';
  }

  @override
  String get qualitySameAsProfile => 'الجودة: مثل الملف الشخصي';

  @override
  String qualityValue(Object limit) {
    return 'الجودة: ⁨$limit⁩';
  }

  @override
  String onChannel(Object channel) {
    return 'على ⁨$channel⁩';
  }

  @override
  String get aChannelThatIsGone => 'قناة لم تعد موجودة';

  @override
  String liveFrom(Object source) {
    return 'بث مباشر من ⁨$source⁩';
  }

  @override
  String logoAndPremieres(Object mode, Object premieres) {
    return 'الشعار ⁨$mode⁩ · العروض الأولى ⁨$premieres⁩';
  }

  @override
  String get offLower => 'متوقف';

  @override
  String streamingNow(Object count) {
    return '⁨$count⁩ قيد البث الآن.';
  }

  @override
  String streamingNowEncoding(Object count, Object encoder) {
    return '⁨$count⁩ قيد البث الآن · الترميز باستخدام ⁨$encoder⁩.';
  }

  @override
  String kindChosenChannels(Object kind, Object chosen, Object channels) {
    return '⁨$kind⁩ · ⁨$chosen⁩ من ⁨$channels⁩ قناة';
  }

  @override
  String backupSummary(
    Object when,
    Object device,
    Object profiles,
    Object channels,
    Object blocks,
    Object logos,
  ) {
    return 'من ⁨$when⁩ (⁨$device⁩): ⁨$profiles⁩. ⁨$channels⁩ قناة، ⁨$blocks⁩ فترة برامجية، ⁨$logos⁩ شعار.';
  }

  @override
  String get backupSavedFirst =>
      'تُحفظ أولًا نسخة احتياطية مما هو موجود هنا الآن.';

  @override
  String newShows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count برنامج جديد',
      many: '$count برنامجًا جديدًا',
      few: '$count برامج جديدة',
      two: 'برنامجان جديدان',
      one: 'برنامج جديد واحد',
      zero: 'لا برامج جديدة',
    );
    return '$_temp0';
  }

  @override
  String newEpisodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count حلقة جديدة',
      many: '$count حلقة جديدة',
      few: '$count حلقات جديدة',
      two: 'حلقتان جديدتان',
      one: 'حلقة جديدة واحدة',
      zero: 'لا حلقات جديدة',
    );
    return '$_temp0';
  }

  @override
  String newMovies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count فيلم جديد',
      many: '$count فيلمًا جديدًا',
      few: '$count أفلام جديدة',
      two: 'فيلمان جديدان',
      one: 'فيلم جديد واحد',
      zero: 'لا أفلام جديدة',
    );
    return '$_temp0';
  }

  @override
  String newSongs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count أغنية جديدة',
      many: '$count أغنية جديدة',
      few: '$count أغانٍ جديدة',
      two: 'أغنيتان جديدتان',
      one: 'أغنية جديدة واحدة',
      zero: 'لا أغانٍ جديدة',
    );
    return '$_temp0';
  }

  @override
  String playsList(Object list) {
    return 'تعرض ⁨$list⁩.';
  }

  @override
  String newChannels(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة جديدة',
      many: '$count قناة جديدة',
      few: '$count قنوات جديدة',
      two: 'قناتان جديدتان',
      one: 'قناة جديدة واحدة',
      zero: 'لا قنوات جديدة',
    );
    return '$_temp0';
  }

  @override
  String get kidRatingYoung => 'الأطفال الصغار';

  @override
  String get kidRatingYoungDescription => 'TV-Y وTV-Y7';

  @override
  String get kidRatingKids => 'الأطفال';

  @override
  String get kidRatingKidsDescription => 'حتى TV-G وG';

  @override
  String get kidRatingOlder => 'الأطفال الأكبر سنًا';

  @override
  String get kidRatingOlderDescription => 'حتى TV-PG وPG';

  @override
  String countProfilesWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ملف شخصي',
      many: '$count ملفًا شخصيًا',
      few: '$count ملفات شخصية',
      two: 'ملفان شخصيان',
      one: 'ملف شخصي واحد',
      zero: 'لا ملفات شخصية',
    );
    return '$_temp0';
  }

  @override
  String countChannelsWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة',
      many: '$count قناة',
      few: '$count قنوات',
      two: 'قناتان',
      one: 'قناة واحدة',
      zero: 'لا قنوات',
    );
    return '$_temp0';
  }

  @override
  String countBlocksWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count فترة',
      many: '$count فترة',
      few: '$count فترات',
      two: 'فترتان',
      one: 'فترة واحدة',
      zero: 'لا فترات',
    );
    return '$_temp0';
  }

  @override
  String countSlots(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count فترة',
      many: '$count فترة',
      few: '$count فترات',
      two: 'فترتان',
      one: 'فترة واحدة',
      zero: 'لا فترات',
    );
    return '$_temp0';
  }

  @override
  String videosInFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مقطع فيديو في مجلداتها',
      many: '$count مقطع فيديو في مجلداتها',
      few: '$count مقاطع فيديو في مجلداتها',
      two: 'مقطعا فيديو في مجلداتها',
      one: 'مقطع فيديو واحد في مجلداتها',
      zero: 'لا مقاطع فيديو في مجلداتها',
    );
    return '$_temp0';
  }

  @override
  String backupProfilesChannelsBlocks(
    Object profiles,
    Object channels,
    Object blocks,
  ) {
    return '⁨$profiles⁩ · ⁨$channels⁩ · ⁨$blocks⁩.';
  }

  @override
  String get liveLabel => 'مباشر';

  @override
  String get aMidRollOpens =>
      'يُفتتح الفاصل أثناء العرض ويُختم بفاصل تعريفي، ويُفتتح الفاصل بعد العرض بواحد، ويُختم الفاصل قبل العرض بواحد. وتملأ الإعلانات الباقي.';

  @override
  String get programsPlayBack => 'تُعرض البرامج متتالية، بلا فواصل.';

  @override
  String get everyShowFills =>
      'يملأ كل برنامج فترة نصف ساعة (ساعة أو أكثر للطويلة)، فيبقى الدليل على مواعيده.';

  @override
  String get chooseHowLong =>
      'اختر مدة كل فاصل، وكم مرة تتوقف البرامج للفواصل، ومن أي مجموعة يأخذ كل فاصل.';

  @override
  String get copyAction => 'نسخ';

  @override
  String get channelKidsZone => 'عالم الأطفال';

  @override
  String get channelToonTv => 'كرتون';

  @override
  String get channelLaughTrack => 'ضحكات';

  @override
  String get channelFamilyRoom => 'بيت العائلة';

  @override
  String get channelAdventureTv => 'مغامرات';

  @override
  String get channelSciFiFantasy => 'خيال علمي وفانتازيا';

  @override
  String get channelMysteryTv => 'غموض';

  @override
  String get channelDramaCentral => 'دراما';

  @override
  String get channelCrimeJustice => 'جريمة وعدالة';

  @override
  String get channelThrillTv => 'إثارة';

  @override
  String get channelFrightNight => 'ليلة الرعب';

  @override
  String get channelRomanceTv => 'رومانسية';

  @override
  String get channelDiscoveryZone => 'عالم الاكتشاف';

  @override
  String get channelMusicTv => 'موسيقى';

  @override
  String get channelRealityTv => 'تلفزيون الواقع';

  @override
  String get channelGameShowTv => 'مسابقات';

  @override
  String get channelFrontierTv => 'الغرب الأمريكي';

  @override
  String get channelHistoryTv => 'تاريخ';

  @override
  String get channelSportsTv => 'رياضة';

  @override
  String get channelNewsTv => 'أخبار';

  @override
  String get channelAllShows => 'كل البرامج';

  @override
  String get channelMovieChannel => 'قناة الأفلام';

  @override
  String get channelMusicVideos => 'فيديو كليب';

  @override
  String get channelMusicRadio => 'إذاعة الموسيقى';

  @override
  String get genreActionAdventure => 'أكشن ومغامرة';

  @override
  String get genreSciFiFantasy => 'خيال علمي وفانتازيا';

  @override
  String get genreKids => 'أطفال';

  @override
  String get genreAnimation => 'رسوم متحركة';

  @override
  String get genreComedy => 'كوميديا';

  @override
  String get genreFamily => 'عائلي';

  @override
  String get genreDrama => 'دراما';

  @override
  String get genreCrime => 'جريمة';

  @override
  String get genreMystery => 'غموض';

  @override
  String get genreThriller => 'إثارة';

  @override
  String get genreHorror => 'رعب';

  @override
  String get genreRomance => 'رومانسية';

  @override
  String get genreDocumentary => 'وثائقي';

  @override
  String get genreMusic => 'موسيقى';

  @override
  String get genreReality => 'واقع';

  @override
  String get genreGameShows => 'مسابقات';

  @override
  String get genreWestern => 'ويسترن';

  @override
  String get genreWar => 'حرب';

  @override
  String get genreHistory => 'تاريخ';

  @override
  String get genreNews => 'أخبار';

  @override
  String get genreTalk => 'حوارية';

  @override
  String get genreSoap => 'مسلسلات طويلة';

  @override
  String get genreSports => 'رياضة';

  @override
  String get genreClassical => 'كلاسيكية';

  @override
  String get genreElectronic => 'إلكترونية';

  @override
  String get genreCountry => 'كانتري';

  @override
  String get genreLatin => 'لاتينية';

  @override
  String get genreSoundtrack => 'موسيقى تصويرية';

  @override
  String get genreOldies => 'أغانٍ قديمة';

  @override
  String get genreDance => 'موسيقى راقصة';

  @override
  String get genreFolk => 'فولك';

  @override
  String get genreAlternative => 'بديلة';

  @override
  String get blockDaytime => 'برامج النهار';

  @override
  String get blockMovieNight => 'ليلة الأفلام';

  @override
  String get blockNewEpisodes => 'حلقات جديدة';

  @override
  String get kindShow => 'برنامج';

  @override
  String get kindShows => 'برامج';

  @override
  String get kindMovies => 'أفلام';

  @override
  String get kindMusicVideos => 'فيديو كليب';

  @override
  String get kindRadio => 'راديو';

  @override
  String genreMovies(Object genre) {
    return 'أفلام ⁨$genre⁩';
  }

  @override
  String genreMusicVideos(Object genre) {
    return 'فيديو كليب ⁨$genre⁩';
  }

  @override
  String genreRadio(Object genre) {
    return 'راديو ⁨$genre⁩';
  }

  @override
  String kindSuffix(Object name, Object kind) {
    return '⁨$name⁩ (⁨$kind⁩)';
  }

  @override
  String kindSuffixNumbered(Object name, Object kind, Object number) {
    return '⁨$name⁩ (⁨$kind⁩ ⁨$number⁩)';
  }

  @override
  String get lateNightTitle => 'السهرة';

  @override
  String get languageTitle => 'اللغة';

  @override
  String get stillWatchingOff => 'إيقاف';

  @override
  String afterHours(int hours) {
    return 'بعد $hours ساعات';
  }

  @override
  String get bitrateOriginal => 'الأصلي (بلا حد)';

  @override
  String get bitrate40 => '40 ميغابت/ث · 4K';

  @override
  String get bitrate20 => '20 ميغابت/ث · 1080p عالية';

  @override
  String get bitrate12 => '12 ميغابت/ث · 1080p';

  @override
  String get bitrate8 => '8 ميغابت/ث · 1080p';

  @override
  String get bitrate4 => '4 ميغابت/ث · 720p';

  @override
  String get noSuchLanguage => 'لا توجد لغة بهذا الاسم.';

  @override
  String get languageField => 'اللغة';

  @override
  String get remotePageTitle => 'جهاز تحكم Nightingale TV';

  @override
  String get remotePairTitle => 'الإقران بالتلفزيون';

  @override
  String get remotePairHelp =>
      'امسح الرمز على التلفزيون (القائمة › أجهزة أخرى › جهاز التحكم بالهاتف)، أو أدخل الرمز المكوّن من 6 أرقام الظاهر هناك.';

  @override
  String get remotePairingCode => 'رمز الإقران';

  @override
  String get remotePair => 'إقران';

  @override
  String get remoteConnecting => 'جارٍ الاتصال…';

  @override
  String get remoteTabRemote => 'جهاز التحكم';

  @override
  String get remoteUp => 'أعلى';

  @override
  String get remoteLeft => 'يسار';

  @override
  String get remoteRight => 'يمين';

  @override
  String get remoteDown => 'أسفل';

  @override
  String get remoteInfo => 'معلومات';

  @override
  String get remoteLastCh => 'القناة السابقة';

  @override
  String get remoteCc => 'الترجمة';

  @override
  String get remoteChUp => 'القناة +';

  @override
  String get remoteChDown => 'القناة −';

  @override
  String get remoteEnter => 'إدخال';

  @override
  String get remoteRemovedFromTv =>
      'أُزيل هذا الهاتف من التلفزيون. امسح الرمز للإقران مرة أخرى.';

  @override
  String get remoteCouldntPair => 'تعذّر الإقران. حاول مرة أخرى.';

  @override
  String get remoteCantReachWifi =>
      'تعذّر الوصول إلى التلفزيون. هل هذا الهاتف على شبكة Wi-Fi نفسها؟';

  @override
  String get remoteEnterDigits => 'أدخل الأرقام الستة الظاهرة على التلفزيون.';

  @override
  String get remoteCantReachTv => 'تعذّر الوصول إلى التلفزيون';

  @override
  String get remotePickProfile => 'اختر ملفًا شخصيًا بالأسهم وOK.';

  @override
  String remoteWatching(Object name) {
    return 'يشاهد: ⁨$name⁩';
  }

  @override
  String remoteKidName(Object name) {
    return '⁨$name⁩ (طفل)';
  }

  @override
  String get transferPageTitle => 'النسخ الاحتياطي في Nightingale TV';

  @override
  String get transferIntro =>
      'انقل نسخة احتياطية بين هذا التلفزيون وهذا الجهاز. أبقِ النافذة على التلفزيون مفتوحة أثناء ذلك.';

  @override
  String get transferDownload => 'تنزيل النسخة الاحتياطية';

  @override
  String get transferDownloadHelp =>
      'نسخة احتياطية من إعداد التلفزيون كما هو الآن: الملفات الشخصية والقنوات والفترات والإعدادات.';

  @override
  String get transferRestoreTitle => 'الاستعادة من ملف';

  @override
  String transferRestoreHelp(Object file) {
    return 'أرسل ملف ⁨$file⁩ إلى التلفزيون. لا يتغير شيء حتى تؤكد ذلك على التلفزيون.';
  }

  @override
  String get transferChoose => 'اختر ملف نسخة احتياطية…';

  @override
  String get transferFoot =>
      'لا يستطيع فتح هذه الصفحة إلا الأجهزة على شبكتك المنزلية.';

  @override
  String transferSending(Object name) {
    return 'جارٍ إرسال ⁨$name⁩…';
  }

  @override
  String get transferCheckTv => 'تحقق من التلفزيون للإنهاء.';

  @override
  String get transferClosed =>
      'أغلق التلفزيون هذه الصفحة. افتحها مرة أخرى من النسخ الاحتياطي والاستعادة.';

  @override
  String get transferCouldntTake => 'لم يستطع التلفزيون استلام ذلك الملف.';

  @override
  String get transferCouldntReach =>
      'تعذّر الوصول إلى التلفزيون. هل ما زال يعرض الرمز؟';

  @override
  String get includeShows => 'تضمين البرامج';

  @override
  String get everyShow2 => 'كل البرامج';

  @override
  String get decades => 'العقود';

  @override
  String get decadesHeading => 'العقود';

  @override
  String decadeYears(Object decade) {
    return 'سنوات الـ⁨$decade⁩';
  }

  @override
  String get channelActionTv => 'أكشن';

  @override
  String get channelSciFiTv => 'خيال علمي';

  @override
  String get channelFantasyTv => 'فانتازيا';

  @override
  String get channelMysteryThrills => 'غموض وإثارة';

  @override
  String get genreAction => 'أكشن';

  @override
  String get genreAdventure => 'مغامرة';

  @override
  String get genreSciFi => 'خيال علمي';

  @override
  String get genreFantasy => 'فانتازيا';

  @override
  String get genreThrillerMystery => 'إثارة وغموض';

  @override
  String decadeTv(Object decade) {
    return 'تلفزيون ⁨$decade⁩';
  }

  @override
  String decadeGenreTv(Object decade, Object genre) {
    return '⁨$genre⁩ ⁨$decade⁩';
  }

  @override
  String decadeGenreMovies(Object decade, Object genre) {
    return 'أفلام ⁨$genre⁩ ⁨$decade⁩';
  }

  @override
  String get errorReports => 'تقارير الأخطاء';

  @override
  String get sendErrorReportsFrom => 'إرسال تقارير الأخطاء من هذا الجهاز';

  @override
  String get errorReportsExplain =>
      'حين يحدث خطأ، يرسل Nightingale TV إلى مطوّره تقريرًا قصيرًا: الخطأ، وإصدار التطبيق، ونوع الجهاز، وآخر بضع شاشات وأرقام قنوات. تُحذف عناوين الخوادم وكلمات المرور والمفاتيح والأسماء ومسارات الملفات قبل الإرسال. ولا تُرسل أبدًا العناوين ولا ما تشاهده.';

  @override
  String get errorReportsOff =>
      'أوقف هذا فلن يُرسل شيء من هذا الجهاز؛ وتُحذف التقارير التي تنتظر الإرسال.';

  @override
  String get recentReports => 'التقارير الأخيرة';

  @override
  String get reportKindTest => 'اختبار';

  @override
  String get reportKindVideo => 'تقرير فيديو';

  @override
  String get reportKindError => 'خطأ';

  @override
  String get reportKindExit => 'خروج غير متوقع';

  @override
  String get reportKindSlowStart => 'بدء بطيء';

  @override
  String get errorReportsAutomatic =>
      'يُرسل تقرير أيضًا من تلقاء نفسه بعد إغلاق التطبيق بشكل غير متوقع أو بدئه ببطء، مع الشاشات والقنوات وخطوات البدء وأرقام الذاكرة من اللحظات السابقة.';

  @override
  String get sendATestReport => 'إرسال تقرير اختبار';

  @override
  String lastReportId(String id) {
    return 'معرّف آخر تقرير: ⁨$id⁩';
  }

  @override
  String get noReportSentYet => 'لم يُرسل أي تقرير من هذا الجهاز بعد.';

  @override
  String get quoteReportId => 'اذكر هذا المعرّف حين تخبر المطوّر بمشكلة.';

  @override
  String testReportSent(String id) {
    return 'أُرسل تقرير الاختبار: ⁨$id⁩';
  }

  @override
  String get testReportNotSent =>
      'تعذّر إرسال تقرير الاختبار. حاول مرة أخرى بعد قليل.';

  @override
  String get reportsNotInBuild =>
      'الإبلاغ عن الأخطاء ليس جزءًا من هذا الإصدار من Nightingale TV، لذا لا يُرسل شيء أبدًا.';

  @override
  String get sendAVideoReport => 'إرسال تقرير فيديو';

  @override
  String get videoReportHelp =>
      'إن بدت الصورة غير صحيحة، اضغط هذا، ثم عُد إلى قناة. بعد 10 ثوانٍ من الصورة، يُرسل التقرير ويظهر معرّفه على شاشة التلفزيون.';

  @override
  String get videoReportArmed =>
      'عُد إلى قناة الآن. يُرسل تقرير الفيديو بعد 10 ثوانٍ من صورتها.';

  @override
  String get videoReportTooSoon =>
      'أُرسل تقرير فيديو قبل أقل من دقيقة. حاول مرة أخرى بعد قليل.';

  @override
  String videoReportSent(String id) {
    return 'أُرسل تقرير الفيديو: ⁨$id⁩';
  }

  @override
  String get videoReportsExplain =>
      'يرسل تقرير الفيديو معلومات عن الجهاز والفيديو ومفكك ترميزه، وشبكات ألوان تقريبية للصورة وأحدث أسطر سجل التطبيق؛ ولا يرسل أبدًا صورة لما تشاهده. يُرسل تقرير واحد مرة بعد كل تحديث للتطبيق، حين تُعرض قناة لمدة 10 ثوانٍ.';

  @override
  String get unlockNightingaleTv => 'فتح Nightingale TV';

  @override
  String trialDaysLeftMenu(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تبقّى $count يوم في فترتك التجريبية المجانية',
      many: 'تبقّى $count يومًا في فترتك التجريبية المجانية',
      few: 'تبقّت $count أيام في فترتك التجريبية المجانية',
      two: 'تبقّى يومان في فترتك التجريبية المجانية',
      one: 'تبقّى يوم واحد في فترتك التجريبية المجانية',
      zero: 'لم يتبقَّ أي يوم في فترتك التجريبية المجانية',
    );
    return '$_temp0';
  }

  @override
  String get purchasePending => 'الشراء قيد الانتظار';

  @override
  String get freeForDaysTitle => 'مجاني لمدة 14 يومًا';

  @override
  String welcomeTrialPrice(String price) {
    return 'Nightingale TV مجاني لمدة 14 يومًا. بعد ذلك، يفتحه شراء لمرة واحدة بسعر ⁨$price⁩ إلى الأبد ويدعم المشروع.';
  }

  @override
  String get welcomeTrial =>
      'Nightingale TV مجاني لمدة 14 يومًا. بعد ذلك، يفتحه شراء لمرة واحدة إلى الأبد ويدعم المشروع.';

  @override
  String get unlockNow => 'افتح الآن';

  @override
  String get startMyFreeTrial => 'ابدأ فترتي التجريبية المجانية';

  @override
  String get lastDayOfTrial => 'آخر يوم في فترتك التجريبية المجانية';

  @override
  String reminderPrice(String price) {
    return 'حين تنتهي فترتك التجريبية المجانية، يفتح شراء لمرة واحدة بسعر ⁨$price⁩ Nightingale TV إلى الأبد ويدعم المشروع.';
  }

  @override
  String get reminder =>
      'حين تنتهي فترتك التجريبية المجانية، يفتح شراء لمرة واحدة Nightingale TV إلى الأبد ويدعم المشروع.';

  @override
  String get freeTrialEnded => 'انتهت فترتك التجريبية المجانية';

  @override
  String get unlockScreenText =>
      'يفتح شراء لمرة واحدة Nightingale TV إلى الأبد ويدعم المشروع. ملفاتك الشخصية وقنواتك وإعداداتك كلها ما زالت هنا.';

  @override
  String unlockForPrice(String price) {
    return 'افتح مقابل ⁨$price⁩';
  }

  @override
  String get unlock => 'فتح';

  @override
  String get checkMyPurchaseAgain => 'تحقق من شرائي مرة أخرى';

  @override
  String get redeemPlayCode => 'استرداد رمز Play';

  @override
  String get redeemCodeTitle => 'استرداد رمز';

  @override
  String get redeemCodeText =>
      'استرد رمزك على play.google.com/redeem من هاتف أو حاسوب، مسجّلًا الدخول بحساب Google الذي يستخدمه هذا الجهاز. ثم اختر تحقق من شرائي مرة أخرى.';

  @override
  String get noPurchaseFound => 'لم يُعثر على عملية شراء';

  @override
  String get noPurchaseFoundText =>
      'لم يُعثر على عملية شراء لـNightingale TV لحساب Google على هذا الجهاز. إن اشتريته للتو، فحاول مرة أخرى بعد قليل.';

  @override
  String get purchaseNotCompleted => 'لم تكتمل عملية الشراء';

  @override
  String get purchaseNotCompletedText =>
      'تعذّر إكمال عملية الشراء. لم يتغير شيء؛ حاول مرة أخرى بعد قليل.';

  @override
  String get purchasePendingText =>
      'عملية الشراء في انتظار الاكتمال. يعمل Nightingale TV في هذه الأثناء ويُفتح من تلقاء نفسه بعد اكتمالها.';

  @override
  String get unlockedThankYou => 'تم الفتح. شكرًا لدعمك Nightingale TV.';

  @override
  String freeTrialDaysLeftAbout(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'الفترة التجريبية المجانية: $count يوم متبقٍ',
      many: 'الفترة التجريبية المجانية: $count يومًا متبقيًا',
      few: 'الفترة التجريبية المجانية: $count أيام متبقية',
      two: 'الفترة التجريبية المجانية: يومان متبقيان',
      one: 'الفترة التجريبية المجانية: يوم واحد متبقٍ',
      zero: 'الفترة التجريبية المجانية: لم يتبقَّ أي يوم',
    );
    return '$_temp0';
  }

  @override
  String couldntReadChannels(Object name) {
    return 'تعذّرت قراءة قائمة قنوات ⁨$name⁩';
  }

  @override
  String channelNoLongerOn(Object server) {
    return 'لم تعد هذه القناة على ⁨$server⁩';
  }

  @override
  String channelsNoLongerOnServer(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة لم تعد على الخادم',
      many: '$count قناة لم تعد على الخادم',
      few: '$count قنوات لم تعد على الخادم',
      two: 'قناتان لم تعودا على الخادم',
      one: 'قناة واحدة لم تعد على الخادم',
      zero: 'لا قنوات غائبة عن الخادم',
    );
    return '$_temp0';
  }

  @override
  String get sharing => 'المشاركة';

  @override
  String get sharingIntroTitle => 'أضف أصدقاء يستخدمون Nightingale TV';

  @override
  String get sharingIntroWhat =>
      'تتيح لك المشاركة إضافة أصدقاء يستخدمون Nightingale TV أيضًا. لكل ملف شخصي في Nightingale حساب مشاركة خاص به.';

  @override
  String get sharingIntroStored =>
      'ما يُخزَّن: بريدك الإلكتروني، وملف المشاركة الخاص بك، وأصدقاؤك، ولاحقًا ما تشاركه وتشاهده.';

  @override
  String get sharingIntroNoVideo => 'لا يُرسل أي فيديو أبدًا بين المستخدمين.';

  @override
  String get sharingSetUp => 'إعداد';

  @override
  String get sharingEmailPrompt =>
      'أدخل بريدك الإلكتروني. سنرسل إليك رمزًا مكوّنًا من 6 أرقام لتسجيل الدخول.';

  @override
  String get sharingEmailLabel => 'البريد الإلكتروني';

  @override
  String get sharingSendCode => 'إرسال الرمز';

  @override
  String get sharingNotAnEmail =>
      'أدخل عنوان بريد إلكتروني، مثل name@example.com.';

  @override
  String sharingCodeSent(Object email) {
    return 'أرسلنا رمزًا مكوّنًا من 6 أرقام إلى ⁨$email⁩. أدخله هنا.';
  }

  @override
  String get sharingCodeLabel => 'الرمز المكوّن من 6 أرقام';

  @override
  String get sharingWrongCode => 'هذا الرمز غير صحيح';

  @override
  String get sharingTooManyWrong => 'رموز خاطئة كثيرة. أرسل رمزًا جديدًا.';

  @override
  String get sharingSendNewCode => 'إرسال رمز جديد';

  @override
  String sharingSendNewCodeIn(Object seconds) {
    return 'إرسال رمز جديد (⁨$seconds⁩ ث)';
  }

  @override
  String get sharingOtherEmail => 'استخدام بريد إلكتروني آخر';

  @override
  String get sharingUnavailable =>
      'المشاركة غير متاحة الآن. حاول مرة أخرى لاحقًا.';

  @override
  String get sharingProfileTitle => 'ملف المشاركة الخاص بك';

  @override
  String get sharingProfileIntro =>
      'يراه أصدقاؤك. لا يظهر بريدك الإلكتروني أبدًا.';

  @override
  String get sharingNameLabel => 'الاسم المعروض';

  @override
  String get sharingHandleLabel => 'المعرّف';

  @override
  String get sharingHandleRules => 'استخدم من 3 إلى 20 حرفًا أو رقمًا أو _.';

  @override
  String get sharingHandleTaken => 'هذا المعرّف مستخدم.';

  @override
  String get sharingNameRequired => 'أدخل اسمًا معروضًا.';

  @override
  String get sharingAvatar => 'الصورة الرمزية';

  @override
  String get sharingStationLabel => 'اسم المحطة (اختياري)';

  @override
  String get sharingAddFriend => 'إضافة صديق';

  @override
  String get sharingCodeHelp =>
      'يُدخل صديقك هذا الرمز في Nightingale TV ضمن المشاركة › إضافة صديق، أو يفتح الرابط. يعمل مرة واحدة وتنتهي صلاحيته بعد 7 أيام.';

  @override
  String get sharingNewCode => 'رمز جديد';

  @override
  String get sharingSendInvite => 'إرسال دعوة';

  @override
  String get sharingEnterCode => 'إدخال رمز';

  @override
  String sharingInviteText(Object link) {
    return 'أضفني صديقًا على Nightingale TV: ⁨$link⁩';
  }

  @override
  String get sharingFriends => 'الأصدقاء';

  @override
  String get sharingNoFriends => 'لا أصدقاء بعد. شارك رمزك لإضافة صديق.';

  @override
  String get sharingBlocked => 'المحظورون';

  @override
  String get sharingRemoveFriend => 'إزالة الصديق';

  @override
  String sharingRemoveFriendConfirm(Object name) {
    return 'هل تريد إزالة ⁨$name⁩ من أصدقائك؟ ستتوقفان كلاكما عن أن تكونا صديقين.';
  }

  @override
  String get sharingBlock => 'حظر';

  @override
  String sharingBlockConfirm(Object name) {
    return 'هل تريد حظر ⁨$name⁩؟ يُزال من أصدقائك، ولا يستطيع استخدام رموزك.';
  }

  @override
  String get sharingUnblock => 'إلغاء الحظر';

  @override
  String sharingUnblockConfirm(Object name) {
    return 'هل تريد إلغاء حظر ⁨$name⁩؟ يستطيع إضافتك مرة أخرى برمز جديد.';
  }

  @override
  String get sharingSignOutConfirm =>
      'هل تريد تسجيل الخروج من المشاركة في هذا الملف الشخصي؟ يبقى حساب المشاركة والأصدقاء. سجّل الدخول مرة أخرى ببريدك الإلكتروني.';

  @override
  String get sharingDeleteAccount => 'حذف حساب المشاركة';

  @override
  String sharingDeleteConfirm(Object handle) {
    return 'يحذف هذا حساب المشاركة، وملف المشاركة الخاص بك (@⁨$handle⁩)، وأصدقاءك، ودعواتك، وكل ما خُزِّن له، ويسجّل خروجه من كل الأجهزة. لا يمكن التراجع عن ذلك.';
  }

  @override
  String get sharingDeleted => 'حُذف حساب المشاركة الخاص بك.';

  @override
  String get sharingCodeFieldLabel => 'رمز الصديق';

  @override
  String get sharingNotACode => 'يتكوّن الرمز من 6 أحرف وأرقام، مثل AB3K·9Q.';

  @override
  String sharingAddFriendQuestion(Object name, Object handle) {
    return 'هل تريد إضافة ⁨$name⁩ (@⁨$handle⁩) صديقًا؟';
  }

  @override
  String get sharingOwnCode => 'هذا رمزك أنت';

  @override
  String get sharingInviteGone => 'انتهت صلاحية هذه الدعوة أو استُخدمت من قبل';

  @override
  String get sharingTooManyTries => 'محاولات كثيرة. حاول مرة أخرى لاحقًا';

  @override
  String sharingNowFriends(Object name) {
    return 'أصبحت أنت و⁨$name⁩ صديقين الآن.';
  }

  @override
  String get sharingSwitchToAdult => 'بدّل إلى ملف شخصي لبالغ لإضافة أصدقاء.';

  @override
  String get sharingEditProfile => 'تعديل';

  @override
  String sharingStation(Object station) {
    return 'المحطة: ⁨$station⁩';
  }

  @override
  String get sharingLiveCantShare =>
      'تُعرض قنوات البث المباشر من موالفك ولا يمكن مشاركتها';

  @override
  String get sharingMusicCantShare => 'لا يمكن مشاركة قنوات الموسيقى';

  @override
  String get sharingCopyCantShare =>
      'لا يمكن إعادة مشاركة القنوات التي شوركت معك';

  @override
  String get sharingTooBig =>
      'لا يمكن مشاركة القنوات التي تضم أكثر من 20,000 برنامج';

  @override
  String get sharingNoneMatch => 'لا يوجد أي من هذه البرامج على خوادمك';

  @override
  String get sharingUpdateApp => 'حدّث Nightingale TV لإضافة هذه القناة.';

  @override
  String sharingStopsFollowing(Object name) {
    return 'لن تتابع هذه القناة تغييرات ⁨$name⁩ بعد الآن.';
  }

  @override
  String sharingNewShares(Object name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة',
      many: '$count قناة',
      few: '$count قنوات',
      two: 'قناتين',
      one: 'قناة واحدة',
      zero: 'لا قنوات',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تلك القنوات',
      many: 'تلك القنوات',
      few: 'تلك القنوات',
      two: 'هاتين القناتين',
      one: 'تلك القناة',
      zero: 'أي قناة',
    );
    return 'شارك ⁨$name⁩ معك $_temp0. افتح القائمة › الملفات الشخصية والحساب › المشاركة لإضافة $_temp1.';
  }

  @override
  String sharingNewSharesMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'شُوركت معك $count قناة',
      many: 'شُوركت معك $count قناة',
      few: 'شُوركت معك $count قنوات',
      two: 'شُوركت معك قناتان',
      one: 'شُوركت معك قناة واحدة',
      zero: 'لم تُشارَك معك أي قناة',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تلك القنوات',
      many: 'تلك القنوات',
      few: 'تلك القنوات',
      two: 'هاتين القناتين',
      one: 'تلك القناة',
      zero: 'أي قناة',
    );
    return '$_temp0. افتح القائمة › الملفات الشخصية والحساب › المشاركة لإضافة $_temp1.';
  }

  @override
  String get sharingSharedWithYou => 'شوركت معك';

  @override
  String get sharingNothingShared =>
      'لا شيء في الانتظار. تظهر هنا القنوات التي يشاركها أصدقاؤك معك.';

  @override
  String sharingMatched(Object matched, Object total) {
    return 'طوبق ⁨$matched⁩ من ⁨$total⁩ برنامج';
  }

  @override
  String sharingAddedAs(Object number) {
    return 'أُضيفت كالقناة ⁨$number⁩';
  }

  @override
  String get sharingDecline => 'رفض';

  @override
  String get sharingShareChannels => 'مشاركة القنوات';

  @override
  String get sharingShareChannelsHelp =>
      'يحصل أصدقاؤك على وصف لكل قناة، يعيد تطبيقهم إنشاءها من خوادمهم. لا يُرسل أي فيديو.';

  @override
  String get sharingChannelsYouShare => 'القنوات التي تشاركها';

  @override
  String get sharingNoChannelsShared => 'لا تشارك أي قنوات.';

  @override
  String get sharingStopSharing => 'إيقاف المشاركة';

  @override
  String sharingStopSharingConfirm(Object name) {
    return 'هل تريد إيقاف مشاركة ⁨$name⁩؟ يحتفظ أصدقاؤك بنسخهم، لكنهم لن يحصلوا على تغييراتك.';
  }

  @override
  String sharingWith(Object names) {
    return 'مع ⁨$names⁩';
  }

  @override
  String get sharingShareWith => 'مشاركة مع';

  @override
  String get sharingShare => 'مشاركة';

  @override
  String get sharingGetLink => 'الحصول على رابط';

  @override
  String sharingSharedWith(Object names) {
    return 'مشتركة مع ⁨$names⁩';
  }

  @override
  String get sharingLinkHelp =>
      'من يستخدم هذا الرمز خلال 7 أيام يصبح صديقك ويحصل على هذه القنوات. يعمل مرة واحدة.';

  @override
  String sharingChannelsInviteText(Object link) {
    return 'إليك بعض القنوات من Nightingale TV الخاص بي: ⁨$link⁩';
  }

  @override
  String get sharingPickChannel => 'اختر قناة واحدة على الأقل.';

  @override
  String get sharingPickFriend =>
      'اختر صديقًا واحدًا على الأقل، أو استخدم الحصول على رابط.';

  @override
  String get sharingNoFriendsToShare =>
      'لا أصدقاء بعد. احصل على رابط للمشاركة مع شخص جديد.';

  @override
  String get sharingShareEllipsis => 'مشاركة…';

  @override
  String sharingSharedBy(Object name, Object handle) {
    return 'بمشاركة ⁨$name⁩ (@⁨$handle⁩)';
  }

  @override
  String get sharingKeepUpdated => 'إبقاؤها محدّثة';

  @override
  String sharingKeepUpdatedHelp(Object name) {
    return 'متابعة تغييرات ⁨$name⁩ على هذه القناة';
  }

  @override
  String get sharingNoLongerUpdated => 'لم تعد تُحدَّث';

  @override
  String sharingChannelsOffer(Object name, Object handle, Object names) {
    return 'شارك ⁨$name⁩ (@⁨$handle⁩) هذه القنوات معك: ⁨$names⁩. هل تريد إضافة ⁨$name⁩ صديقًا والحصول عليها؟';
  }

  @override
  String sharingNowFriendsChannels(Object name) {
    return 'أصبحت أنت و⁨$name⁩ صديقين الآن. قنواته في انتظارك ضمن شوركت معك.';
  }

  @override
  String get sharedTab => 'المشتركة';

  @override
  String get sharedTabRule => 'القنوات التي أضفتها من مشاركات أصدقائك';

  @override
  String get presenceSetting => 'إظهار ما أشاهده';

  @override
  String presenceSettingValue(Object value) {
    return 'إظهار ما أشاهده: ⁨$value⁩';
  }

  @override
  String get presenceQuestion => 'هل تريد أن يرى أصدقاؤك ما تشاهده؟';

  @override
  String get presenceExplain =>
      'أثناء المشاهدة، يرى أصدقاؤك البرنامج أو الفيلم والقناة. ولا شيء غير ذلك، ولا شيء بعد أن تتوقف. تخفي المشاهدة الخاصة، في أزرار المشغّل، ذلك حتى تغلق التطبيق. يمكنك تغيير هذا من المشاركة في أي وقت.';

  @override
  String presenceWatchingOn(Object title, Object channel) {
    return 'يشاهد ⁨$title⁩ على ⁨$channel⁩';
  }

  @override
  String presenceWatchingChannel(Object channel) {
    return 'يشاهد ⁨$channel⁩';
  }

  @override
  String presenceIsWatching(Object name) {
    return '⁨$name⁩ يشاهد';
  }

  @override
  String presenceAndOthersWatching(Object name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صديق',
      many: '$count صديقًا',
      few: '$count أصدقاء',
      two: 'صديقان',
      one: 'صديق واحد',
      zero: 'لا أصدقاء',
    );
    return '⁨$name⁩ و$_temp0 يشاهدون';
  }

  @override
  String presenceWatchingToo(Object name) {
    return '⁨$name⁩ يشاهد أيضًا';
  }

  @override
  String presenceAndOthersWatchingToo(Object name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صديق',
      many: '$count صديقًا',
      few: '$count أصدقاء',
      two: 'صديقان',
      one: 'صديق واحد',
      zero: 'لا أصدقاء',
    );
    return '⁨$name⁩ و$_temp0 يشاهدون أيضًا';
  }

  @override
  String presenceNoticeOne(Object name) {
    return '⁨$name⁩ يشاهد الآن';
  }

  @override
  String presenceNoticeMany(Object names) {
    return '⁨$names⁩ يشاهدون الآن';
  }

  @override
  String get watchPrivately => 'مشاهدة خاصة';

  @override
  String get watchingPrivately => 'مشاهدة خاصة';

  @override
  String get watchTogether => 'المشاهدة معًا';

  @override
  String partyStartTitle(Object title) {
    return 'شاهد ⁨$title⁩ معًا';
  }

  @override
  String get partyStartHelp =>
      'يشغّله الجميع من خوادمهم، بشكل متزامن. اختر حتى 7 أصدقاء، أو احصل على رابط.';

  @override
  String get partyNoFriends => 'لا أصدقاء بعد: احصل على رابط لدعوة شخص ما.';

  @override
  String get partyGetLink => 'الحصول على رابط';

  @override
  String get partyStart => 'بدء';

  @override
  String get partyLinkHelp =>
      'كل من يفتح هذا الرابط يصبح صديقك ويستطيع الانضمام.';

  @override
  String partyInviteBanner(Object name, Object title) {
    return 'دعاك ⁨$name⁩ إلى مشاهدة ⁨$title⁩ معًا';
  }

  @override
  String partyInviteBannerNoTitle(Object name) {
    return 'دعاك ⁨$name⁩ إلى المشاهدة معًا';
  }

  @override
  String get partyJoin => 'انضمام';

  @override
  String get partyNotNow => 'ليس الآن';

  @override
  String partyJoinQuestion(Object name) {
    return 'هل تريد الانضمام إلى جلسة مشاهدة ⁨$name⁩؟';
  }

  @override
  String partyOn(Object title, Object channel) {
    return '⁨$title⁩ على ⁨$channel⁩';
  }

  @override
  String get partyInSync => 'متزامن';

  @override
  String get partyCatchingUp => 'جارٍ اللحاق';

  @override
  String get partyNotOnServers => 'غير موجود على خوادمك';

  @override
  String partyMissingTitle(Object title) {
    return 'غير موجود على خوادمك: ⁨$title⁩';
  }

  @override
  String get partyMissingRejoin => 'ستعود إلى الجلسة مع البرنامج التالي.';

  @override
  String get partyInvite => 'دعوة';

  @override
  String get partyLeave => 'مغادرة';

  @override
  String get partyStay => 'البقاء';

  @override
  String get partyLeaveQuestion => 'هل تريد مغادرة جلسة المشاهدة؟';

  @override
  String get partyLeaveHostDetail => 'أنت المضيف، لذا تنتهي الجلسة للجميع.';

  @override
  String get partyLeaveGuestDetail => 'ستعود إلى قنواتك.';

  @override
  String get partyHost => 'المضيف';

  @override
  String partyJoined(Object name) {
    return 'انضم ⁨$name⁩';
  }

  @override
  String partyLeft(Object name) {
    return 'غادر ⁨$name⁩';
  }

  @override
  String partyPaused(Object name) {
    return 'أوقف ⁨$name⁩ التشغيل مؤقتًا';
  }

  @override
  String partyResumed(Object name) {
    return 'استأنف ⁨$name⁩ التشغيل';
  }

  @override
  String partySkipped(Object name) {
    return 'تخطّى ⁨$name⁩';
  }

  @override
  String partyRestarted(Object name) {
    return 'أعاد ⁨$name⁩ تشغيل البرنامج من البداية';
  }

  @override
  String partyWentLive(Object name) {
    return 'عاد ⁨$name⁩ إلى البث المباشر';
  }

  @override
  String partyEnded(Object name) {
    return 'أنهى ⁨$name⁩ جلسة المشاهدة';
  }

  @override
  String get partyLost => 'انقطع الاتصال بجلسة المشاهدة';

  @override
  String get partyFull => 'جلسة المشاهدة هذه ممتلئة';

  @override
  String get partyOver => 'انتهت جلسة المشاهدة هذه';

  @override
  String get partyWatchParties => 'جلسات المشاهدة';

  @override
  String get partyNoInvites => 'لا توجد دعوات لجلسات مشاهدة الآن.';

  @override
  String partyChannelName(Object channel) {
    return 'جلسة مشاهدة · ⁨$channel⁩';
  }

  @override
  String get partyReactions => 'التفاعلات';

  @override
  String partyInvited(Object names) {
    return 'تمت دعوة ⁨$names⁩';
  }

  @override
  String get smbGuestsRefused =>
      'لا يسمح هذا الحاسوب بدخول الضيوف. أدخل اسم مستخدم وكلمة مرور.';

  @override
  String get smbNoAccess => 'لا يوجد إذن بالوصول';

  @override
  String smbShareGone(String name) {
    return '⁨$name⁩ لم يعد موجودًا.';
  }

  @override
  String smbReadingFiles(String name) {
    return 'جارٍ قراءة الملفات على ⁨$name⁩…';
  }

  @override
  String smbScanningFolders(String name, int count) {
    return 'جارٍ فحص ⁨$name⁩: $count مجلد…';
  }

  @override
  String smbShareOnHost(String share, String host) {
    return '⁨$share⁩ على ⁨$host⁩';
  }

  @override
  String get smbNotAnAddress =>
      'هذا ليس عنوان مجلد مشترك. اكتبه بصيغة smb://computer/share أو \\\\computer\\share.';

  @override
  String smbCantReach(String host) {
    return 'تعذّر الوصول إلى ⁨$host⁩.';
  }

  @override
  String smbAnotherShare(String name) {
    return 'هذا مجلد مشترك غير ⁨$name⁩.';
  }

  @override
  String get smbMapOne => 'اختر محتوى مجلد واحد على الأقل.';

  @override
  String get smbShareButton => 'مجلد SMB مشترك';

  @override
  String get smbFindTitle => 'إضافة مجلد مشترك';

  @override
  String get smbFindHelp =>
      'اختر حاسوبًا أو جهاز NAS، أو اكتب عنوان مجلده المشترك.';

  @override
  String get smbAddress => 'عنوان المجلد المشترك';

  @override
  String get smbSearching => 'جارٍ البحث عن حواسيب…';

  @override
  String get smbSearchAgain => 'البحث مرة أخرى';

  @override
  String get smbNoneFound => 'لم يُعثر على حواسيب. اكتب عنوان المجلد المشترك.';

  @override
  String smbSharesOn(String host) {
    return 'المجلدات المشتركة على ⁨$host⁩';
  }

  @override
  String smbNoShares(String host) {
    return 'لا توجد على ⁨$host⁩ مجلدات مشتركة يمكنك فتحها.';
  }

  @override
  String get smbOld => 'SMB1: قديم وغير مشفّر';

  @override
  String smbSignInTo(String host) {
    return 'تسجيل الدخول إلى ⁨$host⁩';
  }

  @override
  String get smbDomain => 'النطاق (اختياري)';

  @override
  String get smbAsGuest => 'الاتصال كضيف';

  @override
  String smbWhatsIn(String share) {
    return 'ما محتوى ⁨$share⁩؟';
  }

  @override
  String get smbMapHelp =>
      'اختر محتوى كل مجلد. تُتجاهل المجلدات المضبوطة على لا شيء؛ ويمكن أن يكون للمجلد داخل مجلد مختار اختياره الخاص. يفتح OK على اسم المجلد ذلك المجلد.';

  @override
  String get smbTypeNone => 'لا شيء';

  @override
  String get smbTypeTv => 'برامج تلفزيونية';

  @override
  String get smbTypeMovies => 'أفلام';

  @override
  String get smbTypeMusic => 'موسيقى';

  @override
  String get smbTypeMusicVideos => 'مقاطع فيديو موسيقية';

  @override
  String get smbTypeHome => 'فيديوهات منزلية';

  @override
  String get smbTypeCommercials => 'إعلانات';

  @override
  String get smbTypeBumpers => 'فواصل تعريفية';

  @override
  String smbAsAbove(String type) {
    return '⁨$type⁩ (كما في الأعلى)';
  }

  @override
  String get smbUp => 'مجلد للأعلى';

  @override
  String get smbHistoryName => 'اسم السجل';

  @override
  String get smbHistoryHelp =>
      'تتشارك أجهزة التلفزيون التي تستخدم اسم السجل نفسه عدد مرات التشغيل ونقاط الاستئناف. وتُحفظ في مجلد .nightingale مخفي على المجلد المشترك؛ ولا يتغير أي شيء آخر عليه.';

  @override
  String get smbKeepLocal => 'حفظ السجل على هذا الجهاز';

  @override
  String get smbReadOnly =>
      'هذا المجلد المشترك للقراءة فقط: يُحفظ السجل على هذا الجهاز.';

  @override
  String get smbFoldersDone => 'تم';

  @override
  String smbFilesLeft(int count) {
    return 'جارٍ قراءة $count ملف';
  }

  @override
  String smbHistoryOnShare(String name) {
    return 'السجل: على المجلد المشترك، باسم \"⁨$name⁩\"';
  }

  @override
  String get smbHistoryOnDevice => 'السجل: على هذا الجهاز';

  @override
  String get smbHistoryReadOnly =>
      'السجل: على هذا الجهاز (المجلد المشترك للقراءة فقط)';

  @override
  String get smbFolders => 'المجلدات';

  @override
  String smbCantPlay(int count) {
    return 'يتعذّر تشغيلها ($count)';
  }

  @override
  String smbCantPlayTitle(String name) {
    return 'يتعذّر تشغيلها · ⁨$name⁩';
  }

  @override
  String get smbCantPlayHelp =>
      'هذه الملفات غير مُجدولة. تحقق مرة أخرى بعد إصلاح ملف، أو بعد إقران Nightingale TV يقوم بالتحويل.';

  @override
  String get smbCheckAgain => 'تحقق مرة أخرى';

  @override
  String get smbCantPlayNone => 'يمكن تشغيل كل الملفات.';

  @override
  String get smbReasonDamaged => 'تالف';

  @override
  String get smbReasonNoVideo => 'لا فيديو فيه';

  @override
  String get smbReasonTooMuch =>
      'أثقل من قدرة هذا الجهاز، ولا يوجد Nightingale TV آخر لتحويله';

  @override
  String smbRenameTitle(String name) {
    return 'إعادة تسمية ⁨$name⁩';
  }

  @override
  String smbFoldersTitle(String name) {
    return 'المجلدات · ⁨$name⁩';
  }

  @override
  String get smbSave => 'حفظ';

  @override
  String get smbQualityNote =>
      'يحوّل Nightingale TV آخر ملفات المجلد المشترك لتناسب الحد حين يكون مقترنًا؛ وإن لم يوجد، تُعرض كما هي، لأن التحويل على هذا الجهاز لن يقلل استخدام الشبكة.';

  @override
  String get smbHomeCantShare => 'لا يمكن مشاركة الفيديوهات المنزلية';

  @override
  String get smbHomeVideo => 'فيديو منزلي';

  @override
  String get licencesTitle => 'التراخيص';

  @override
  String get licencesHelp =>
      'Nightingale TV برنامج حر بموجب ترخيص GNU GPL 3. وهو مبني بهذه البرامج، لكل منها ترخيصه.';

  @override
  String get colorPurple => 'أرجواني';

  @override
  String get colorGreen => 'أخضر';

  @override
  String get colorAmber => 'بني عنبري';

  @override
  String get colorTeal => 'أزرق مخضر';

  @override
  String get colorMagenta => 'أرجواني فاتح';

  @override
  String get colorOlive => 'زيتوني';

  @override
  String get colorSlate => 'رمادي أردوازي';

  @override
  String get colorCocoa => 'كاكاو';

  @override
  String get colorWine => 'نبيذي';

  @override
  String get guideColor => 'لون الدليل';

  @override
  String guideColorTitle(String name) {
    return 'لون الدليل · ⁨$name⁩';
  }

  @override
  String get guideColorHelp => 'تظهر برامج هذا الخادم بهذا اللون في الدليل.';

  @override
  String guideColorUsedBy(String color, String name) {
    return '⁨$color⁩ · ⁨$name⁩';
  }

  @override
  String get serverColorsSetting => 'ألوان الخوادم في الدليل';

  @override
  String get serverColorsHelp =>
      'يظهر كل برنامج بلون الخادم الذي يُعرض منه، مع مفتاح أسفل الدليل.';

  @override
  String playsFrom(String name) {
    return 'من ⁨$name⁩';
  }

  @override
  String get convertForOthers => 'التحويل لأجهزة التلفزيون الأخرى';

  @override
  String get convertForOthersHelp =>
      'تطلب أجهزة التلفزيون التي لا تستطيع تشغيل ملف من مجلد مشترك من هذا الحاسوب تحويله. يحتاج إلى المجلد المشترك نفسه في أحد ملفاته الشخصية، ولا يحوّل إلا الملفات الموجودة في المجلدات المحددة لذلك المجلد المشترك.';

  @override
  String convertCode(String code) {
    return 'رمز الإقران: ⁨$code⁩';
  }

  @override
  String get convertPairedTvs => 'أجهزة التلفزيون المقترنة';

  @override
  String get convertNoTvs => 'لا يوجد تلفزيون مقترن بعد.';

  @override
  String get convertHelpers => 'التحويل على أجهزة Nightingale TV أخرى';

  @override
  String get convertHelpersHelp =>
      'يستطيع Nightingale TV على حاسوب أو خادم Docker تحويل ملفات المجلدات المشتركة التي لا يستطيع هذا الجهاز تشغيلها، أو لا يشغّلها بسرعة كافية. فعّل التحويل لأجهزة التلفزيون الأخرى هناك، ثم اقترن بالرمز الذي يعرضه.';

  @override
  String get convertFind => 'البحث على الشبكة';

  @override
  String get convertTypeAddress => 'اكتب عنوانه';

  @override
  String get convertAddress => 'عنوان Nightingale TV';

  @override
  String convertEnterCode(String name) {
    return 'الرمز الظاهر على ⁨$name⁩';
  }

  @override
  String convertWrongCode(String name) {
    return 'هذا الرمز غير صحيح، أو لم يستجب ⁨$name⁩.';
  }

  @override
  String get convertNoneFound =>
      'لم يُعثر على Nightingale TV يقوم بالتحويل. تحقق من تفعيل التحويل لأجهزة التلفزيون الأخرى هناك، أو اكتب عنوانه.';

  @override
  String convertAddShareOn(String share, String name) {
    return 'أضف ⁨$share⁩ على ⁨$name⁩';
  }

  @override
  String convertNotAnswering(String name) {
    return '⁨$name⁩ لا يستجيب';
  }

  @override
  String get convertPair => 'إقران';

  @override
  String get serverKindsHelp =>
      'يمكنك إضافة Jellyfin وEmby وPlex وYouTube ومجلدات SMB المشتركة (جهاز NAS، أو مجلد مشترك على حاسوب).';

  @override
  String get youTube => 'YouTube';

  @override
  String get youTubeTerms =>
      'بتسجيل الدخول، أنت توافق على بنود خدمة YouTube وبنود خدمة Nightingale TV وسياسة خصوصية Nightingale TV.';

  @override
  String get youTubeTermsOfService => 'بنود خدمة YouTube';

  @override
  String get privacyPolicy => 'سياسة الخصوصية';

  @override
  String get termsOfService => 'بنود الخدمة';

  @override
  String youTubeEnterCode(String address) {
    return 'على هاتفك أو حاسوبك، انتقل إلى ⁨$address⁩ وأدخل هذا الرمز.';
  }

  @override
  String get openGoogleDevice => 'افتح google.com/device';

  @override
  String get signInWasCancelled => 'أُلغي تسجيل الدخول';

  @override
  String get youTubeChannelsTitle => 'قنوات YouTube';

  @override
  String youTubePickedOf(int count, int limit) {
    return '$count من $limit';
  }

  @override
  String get notSubscribed => 'غير مشترك';

  @override
  String get searchSubscriptions => 'البحث في اشتراكاتك';

  @override
  String get noSubscriptions => 'لا توجد اشتراكات في هذا الحساب';

  @override
  String get noSubscriptionsMatch => 'لا يطابق أي اشتراك';

  @override
  String removeYouTubeChannels(String names) {
    return 'هل تريد إزالة ⁨$names⁩ من الدليل؟';
  }

  @override
  String youTubeChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة',
      many: '$count قناة',
      few: '$count قنوات',
      two: 'قناتان',
      one: 'قناة واحدة',
      zero: 'لا قنوات',
    );
    return '$_temp0';
  }

  @override
  String get googleClient => 'عميل Google';

  @override
  String get googleClientShared => 'عميل Nightingale TV';

  @override
  String get googleClientOwn => 'عميلك الخاص';

  @override
  String youTubeDailyLimit(String time) {
    return 'تم بلوغ الحد اليومي في YouTube. تأتي مقاطع الفيديو الجديدة بعد ⁨$time⁩.';
  }

  @override
  String get useMyOwnClient => 'استخدام عميلي الخاص';

  @override
  String get youTubeOwnClientHint =>
      'لا يمكنك تسجيل الدخول بعميل Nightingale TV؟ استخدم عميل Google الخاص بك.';

  @override
  String get useMyOwnGoogleClient => 'استخدام عميل Google الخاص بي';

  @override
  String get signInToYouTubeAgain => 'تسجيل الدخول إلى YouTube مرة أخرى';

  @override
  String get ownClientTitle => 'عميل Google الخاص بك';

  @override
  String get clientId => 'معرّف العميل';

  @override
  String get clientSecret => 'سر العميل';

  @override
  String get openClientFile => 'فتح ملف';

  @override
  String get clientFileNotRead => 'هذا الملف ليس ملف عميل Google';

  @override
  String get useThisClient => 'استخدام هذا العميل';

  @override
  String get useSharedClient => 'استخدام عميل Nightingale TV';

  @override
  String get ownClientStep1 => 'افتح console.cloud.google.com وأنشئ مشروعًا.';

  @override
  String get ownClientStep2 => 'فعّل YouTube Data API v3.';

  @override
  String get ownClientStep3 => 'أعدّ شاشة موافقة OAuth بنطاق youtube.readonly.';

  @override
  String get ownClientStep4 => 'اضبط حالة النشر على In production.';

  @override
  String get ownClientStep5 =>
      'أنشئ عميل OAuth من نوع TVs and Limited Input devices.';

  @override
  String get ownClientStep6 =>
      'أدخل معرّف العميل وسر العميل هنا، أو افتح ملفه الذي نزّلته.';

  @override
  String ownClientGuide(String address) {
    return 'الدليل الكامل: ⁨$address⁩';
  }

  @override
  String get clientRefused =>
      'لم تقبل Google هذا العميل. يجب أن يكون من نوع TVs and Limited Input devices.';

  @override
  String get noVideosYet => 'لا توجد مقاطع فيديو بعد';

  @override
  String get youTubeRefusedPlayer => 'لم يقبل YouTube هذا المشغّل';

  @override
  String get youTubeNeedsWebView => 'يحتاج YouTube إلى Android System WebView';

  @override
  String getItFromPlayStore(String address) {
    return 'احصل عليه من Play Store: ⁨$address⁩';
  }

  @override
  String youTubeChannelSource(String title) {
    return 'قناة YouTube: ⁨$title⁩';
  }

  @override
  String publishedOn(String date) {
    return 'نُشر ⁨$date⁩';
  }

  @override
  String get youTubeCantBeShared => 'لا يمكن مشاركة قنوات YouTube';

  @override
  String get youTubeAlreadyRemovedQuota =>
      'حاول مرة أخرى بعد إعادة ضبط الحد اليومي في YouTube.';

  @override
  String get youTubeAccount => 'حساب YouTube';

  @override
  String get couldNotReachGoogle => 'تعذّر الوصول إلى Google. حاول مرة أخرى.';

  @override
  String get youTubeDailyLimitShort => 'تم بلوغ الحد اليومي في YouTube.';

  @override
  String get youTubeNoBreaks => 'قنوات YouTube بلا فواصل.';

  @override
  String get youTubeNoBlocks => 'لا يمكن أن تكون لقنوات YouTube فترات برامجية.';

  @override
  String get youTubeAccessNeeded =>
      'يحتاج Nightingale TV إلى رؤية اشتراكاتك في YouTube. أدخل الرمز الجديد واسمح بذلك.';

  @override
  String get youTubeRemoveBody =>
      'تُزال قنواته من قائمة القنوات، وينتهي وصول Nightingale TV إلى حسابك على YouTube.';

  @override
  String get playerQuality => 'الجودة';

  @override
  String playerQualityValue(String value) {
    return 'الجودة: ⁨$value⁩';
  }

  @override
  String get playerQualityAuto => 'تلقائية';

  @override
  String get playerQualityOriginal => 'الأصلية';

  @override
  String playerQualityMbps(int mbps) {
    return '$mbps ميغابت/ث';
  }

  @override
  String get youTubeNoClient =>
      'لا يحتوي هذا الإصدار على عميل YouTube. يشرح ملف README الخاص به كيفية إضافة واحد.';

  @override
  String youTubeSharedLimit(int limit) {
    return 'يسمح عميل Nightingale TV بـ$limit قناة YouTube. للمزيد، استخدم عميل Google الخاص بك من إدارة الخوادم › YouTube › عميل Google.';
  }

  @override
  String youTubeSharedTooMany(int limit) {
    return 'يسمح عميل Nightingale TV بـ$limit قناة YouTube. أزل بعضها من القنوات أولًا.';
  }

  @override
  String lastBackedUp(Object when) {
    return 'آخر نسخ احتياطي: ⁨$when⁩';
  }

  @override
  String get notBackedUpYet => 'لم يُنسخ احتياطيًا بعد.';

  @override
  String get undoRestore => 'التراجع عن الاستعادة';

  @override
  String get undoLineupReset => 'التراجع عن إعادة ضبط قائمة القنوات';

  @override
  String undoDeleting(Object name) {
    return 'التراجع عن حذف ⁨$name⁩';
  }

  @override
  String get undoDeletingAProfile => 'التراجع عن حذف ملف شخصي';

  @override
  String get undoUpdate => 'التراجع عن التحديث';

  @override
  String get undoLineupCleanup => 'التراجع عن تنظيف قائمة القنوات';

  @override
  String get undoLineupRebuild => 'التراجع عن إعادة بناء قائمة القنوات';

  @override
  String get lineupRebuiltTitle => 'تمت إعادة بناء قنواتك';

  @override
  String lineupRebuiltMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة',
      many: '$count قناة',
      few: '$count قنوات',
      two: 'قناتين',
      one: 'قناة واحدة',
      zero: 'لا قنوات',
    );
    return 'يُعرض الآن كل مسلسل وفيلم وأغنية على قناة واحدة، فلا تكرر قنواتك بعضها بعضًا. تكوّن مكتبتك الآن $_temp0. للعودة إلى قائمة القنوات القديمة، استعد نقطة التراجع في النسخ الاحتياطية.';
  }

  @override
  String channelsSetting(String value) {
    return 'القنوات: ⁨$value⁩';
  }

  @override
  String channelsAutomaticUpTo(int capacity) {
    return 'تلقائي (حتى $capacity)';
  }

  @override
  String channelsFillUpTo(int capacity) {
    String _temp0 = intl.Intl.pluralLogic(
      capacity,
      locale: localeName,
      other: 'تملأ مكتبتك حتى $capacity قناة دون تكرار.',
      many: 'تملأ مكتبتك حتى $capacity قناة دون تكرار.',
      few: 'تملأ مكتبتك حتى $capacity قنوات دون تكرار.',
      two: 'تملأ مكتبتك حتى قناتين دون تكرار.',
      one: 'تملأ مكتبتك قناة واحدة دون تكرار.',
      zero: 'لا تملأ مكتبتك أي قناة دون تكرار.',
    );
    return '$_temp0';
  }

  @override
  String get channelsAutomaticHelp =>
      'الوضع التلقائي ينشئ كل قناة تملؤها مكتبتك، حتى 60.';

  @override
  String get howManyChannels => 'كم عدد القنوات؟';

  @override
  String get musicChannels => 'قنوات الموسيقى';

  @override
  String musicChannelsValue(String value) {
    return 'قنوات الموسيقى: ⁨$value⁩';
  }

  @override
  String get musicChannelsHelp =>
      'قنوات الراديو والفيديوهات الموسيقية المنشأة من موسيقاك. تبقى القنوات التي أنشأتها بنفسك.';

  @override
  String get lineupSettings => 'قائمة القنوات';

  @override
  String get clearWatchHistory => 'مسح سجل المشاهدة';

  @override
  String get clearWatchHistoryQuestion => 'هل تريد مسح سجل المشاهدة؟';

  @override
  String clearWatchHistoryMessage(String name) {
    return 'يُحذف ما يتذكره هذا التطبيق مما شاهده ⁨$name⁩ على كل أجهزة المنزل، فلا تنتظر البرامج التي شوهدت مؤخرًا في آخر القنوات. يبقى ما تتذكره خوادمك ومجلداتك المشتركة.';
  }

  @override
  String get watchHistoryCleared => 'تم مسح سجل المشاهدة';

  @override
  String undoTitle(Object action, Object time) {
    return '⁨$action⁩ · ⁨$time⁩';
  }

  @override
  String undoPointSaved(Object when, Object profiles) {
    return 'حُفظ ⁨$when⁩: ⁨$profiles⁩';
  }

  @override
  String get pickThePlaylistFileAgain => 'اختر ملف قائمة التشغيل مرة أخرى';

  @override
  String get pickTheGuideFileAgain => 'اختر ملف الدليل مرة أخرى';

  @override
  String get playlistFileNotOnDevice => 'ملف قائمة التشغيل ليس على هذا الجهاز';

  @override
  String get guideFileNotOnDevice => 'ملف الدليل ليس على هذا الجهاز';

  @override
  String get youTubeServerOwnClient =>
      'يستخدم وضع الخادم عميل Google الخاص بك.';

  @override
  String get uploadJsonFile => 'رفع ملف JSON';

  @override
  String get continueStep => 'متابعة';

  @override
  String get allStreamsInUse => 'كل قنوات البث قيد الاستخدام';

  @override
  String get allStreamsWatchingLive =>
      'كل قنوات البث قيد الاستخدام. المشاهدة مباشرة.';

  @override
  String get channelIsntPlaying => 'لا تُعرض هذه القناة الآن';

  @override
  String get notAvailableInBrowser => 'غير متاح في المتصفح';

  @override
  String get mute => 'كتم الصوت';

  @override
  String get unmute => 'إلغاء كتم الصوت';

  @override
  String get volume => 'مستوى الصوت';

  @override
  String get channelUp => 'القناة التالية';

  @override
  String get channelDown => 'القناة السابقة';

  @override
  String get onDemand => 'حسب الطلب';

  @override
  String get onDemandTitle => 'حسب الطلب';

  @override
  String get moreOfThisShow => 'المزيد من هذا البرنامج';

  @override
  String moreOfShow(String show) {
    return 'المزيد من ⁨$show⁩';
  }

  @override
  String get watchOnDemand => 'مشاهدة حسب الطلب';

  @override
  String get nextEpisode => 'الحلقة التالية';

  @override
  String get watchChannel => 'مشاهدة القناة';

  @override
  String get playThisEpisode => 'تشغيل هذه الحلقة';

  @override
  String get playMovie => 'تشغيل الفيلم';

  @override
  String playNextCode(String code) {
    return 'تشغيل التالي ⁨$code⁩';
  }

  @override
  String resumeCode(String code) {
    return 'استئناف ⁨$code⁩';
  }

  @override
  String get resume => 'استئناف';

  @override
  String get playFromTheStart => 'التشغيل من البداية';

  @override
  String get continueWatching => 'متابعة المشاهدة';

  @override
  String get anyGenre => 'أي نوع';

  @override
  String get anyDecade => 'أي عقد';

  @override
  String seasonNumber(int number) {
    return 'الموسم $number';
  }

  @override
  String get specials => 'حلقات خاصة';

  @override
  String nextUpOnDemand(String episode) {
    return 'التالي: ⁨$episode⁩';
  }

  @override
  String get nothingOnDemand => 'لا يوجد ما يُشاهَد حسب الطلب بعد.';

  @override
  String get nothingMatches => 'لا شيء مطابق.';

  @override
  String get watched => 'تمت المشاهدة';

  @override
  String get allWatched => 'تمت مشاهدة الكل';

  @override
  String get searchTitles => 'البحث في البرامج والأفلام';

  @override
  String get playOnLiveTv => 'التشغيل على البث المباشر';

  @override
  String get onDemandSameQueue =>
      'يرى كل من يشاهد قناة حسب الطلب لهذا الملف الشخصي قائمة الانتظار نفسها.';

  @override
  String queuedOnDemandChannel(int number) {
    return 'أُضيف إلى قائمة انتظار قناة حسب الطلب، $number.';
  }

  @override
  String get pickSomethingOnDemand => 'اختر شيئًا من حسب الطلب';

  @override
  String get onDemandChannelName => 'حسب الطلب';

  @override
  String minutesLeft(int minutes) {
    return 'متبقٍ $minutes د';
  }

  @override
  String onDemandChannelLine(int number) {
    return 'قناة حسب الطلب: $number';
  }

  @override
  String get undoJoiningTheHousehold => 'التراجع عن الانضمام إلى المنزل';

  @override
  String undoChangesFrom(Object device) {
    return 'التراجع عن تغييرات ⁨$device⁩';
  }

  @override
  String get accountIntroNever =>
      'لا يُحفظ أي فيديو أو كلمة مرور أو تسجيل دخول إلى خادم أبدًا. يسجّل كل جهاز الدخول إلى خوادمك بنفسه.';

  @override
  String get accountOptOut =>
      'عدم تسجيل الدخول يُبقي كل شيء على هذا الجهاز كما هو الآن.';

  @override
  String get accountOfficialBackend => 'الخادم الخلفي لـ Nightingale TV';

  @override
  String get accountSignInTitle => 'تسجيل الدخول إلى Nightingale TV';

  @override
  String get accountFeatureEverywhere =>
      'ملفات منزلك الشخصية وقنواته وإعداداته على كل تلفزيون وهاتف وحاسوب مسجّل الدخول.';

  @override
  String get accountFeatureContinue =>
      'يستأنف «متابعة المشاهدة» على أيٍّ منها.';

  @override
  String get accountFeatureNewTv =>
      'يُعدّ التلفزيون الجديد نفسه عند تسجيل الدخول.';

  @override
  String get accountFeatureLive =>
      'تظهر التغييرات على الأجهزة الأخرى خلال ثوانٍ.';

  @override
  String get accountStoredOfficial =>
      'يُخزَّن على الخادم الخلفي لـ Nightingale TV: بريدك الإلكتروني، وإعداد هذا المنزل وحالة المشاهدة فيه.';

  @override
  String get accountStoredOwn =>
      'يُخزَّن في مشروع Supabase الخاص بك: بريدك الإلكتروني، وإعداد هذا المنزل وحالة المشاهدة فيه.';

  @override
  String get accountUseOfficial =>
      'تسجيل الدخول إلى الخادم الخلفي لـ Nightingale TV';

  @override
  String get accountOffline =>
      'تعذّر الوصول إلى الخادم الخلفي. تحقّق من الاتصال بالإنترنت وحاول مرة أخرى.';

  @override
  String get accountPasswordIntro =>
      'سجّل الدخول إلى مشروع Supabase الخاص بك ببريد إلكتروني وكلمة مرور. لا يُرسَل أي بريد إلكتروني.';

  @override
  String get accountPassword => 'كلمة المرور';

  @override
  String get accountPasswordAgain => 'أعد كتابة كلمة المرور';

  @override
  String get accountCreate => 'إنشاء حساب';

  @override
  String get accountHaveAccount => 'لدي حساب بالفعل';

  @override
  String get accountForgot => 'نسيت كلمة المرور؟';

  @override
  String get accountForgotBody =>
      'أعد تعيينها من لوحة تحكم Supabase، ضمن Authentication ثم Users.';

  @override
  String get accountWrongPassword =>
      'البريد الإلكتروني وكلمة المرور غير متطابقين.';

  @override
  String get accountEmailTaken =>
      'لهذا البريد الإلكتروني حساب بالفعل. سجّل الدخول بدلًا من ذلك.';

  @override
  String get accountWeakPassword => 'استخدم 8 أحرف على الأقل.';

  @override
  String get accountPasswordsDiffer => 'كلمتا المرور غير متطابقتين.';

  @override
  String get accountConfirmEmail =>
      'أكّد الحساب من بريدك الإلكتروني، ثم سجّل الدخول.';

  @override
  String get onboardingContinue => 'متابعة';

  @override
  String get onboardingSkip => 'تخطٍّ';

  @override
  String get onboardingTryAgain => 'إعادة المحاولة';

  @override
  String get sharingDeleteKeepsAccount =>
      'يبقى حسابك، ويستمر كل جهاز في مزامنة إعداده.';

  @override
  String get accountBackend => 'الخادم الخلفي';

  @override
  String accountBackendIs(Object name) {
    return 'الخادم الخلفي: ⁨$name⁩';
  }

  @override
  String get accountUseOwnBackend => 'استخدام Supabase الخاص بك';

  @override
  String accountUseBuild(Object name) {
    return 'استخدام ⁨$name⁩';
  }

  @override
  String get accountNoBackend =>
      'استخدم مشروع Supabase الخاص بك: يشرح SELF_HOSTING.md كيفية إعداده.';

  @override
  String get accountOwnBackendIntro =>
      'أدخل عنوان مشروع Supabase الخاص بك ومفتاحه العام (publishable key).';

  @override
  String get accountBackendTitle => 'Supabase الخاص بك';

  @override
  String get accountBackendPageIntro =>
      'الصق عنوان مشروع Supabase ومفتاحه العام. يتحقق التلفزيون منهما قبل حفظهما.';

  @override
  String get accountBackendAddress => 'عنوان المشروع';

  @override
  String get accountBackendKey => 'المفتاح العام (publishable key)';

  @override
  String get accountBackendSend => 'إرسال إلى التلفزيون';

  @override
  String get accountBackendMissing => 'املأ العنوان والمفتاح كليهما.';

  @override
  String get accountCheckTv => 'أكمل من التلفزيون';

  @override
  String get accountCheckBackend => 'التحقق والاستخدام';

  @override
  String get accountChecking => 'جارٍ التحقق…';

  @override
  String get accountSecretKey =>
      'استخدم المفتاح العام (publishable key)، وليس المفتاح السري (secret key) أبدًا.';

  @override
  String get accountNotSetUp =>
      'مشروع Supabase هذا غير مُعدّ لـ Nightingale TV. يشرح SELF_HOSTING.md كيفية ذلك.';

  @override
  String get accountUnreachable =>
      'تعذّر الوصول إلى مشروع Supabase على هذا العنوان.';

  @override
  String get accountNeedsUpdate => 'يحتاج هذا الخادم الخلفي إلى تحديث.';

  @override
  String get accountNeedsUpdateOwn => 'شغّل supabase/deploy.sh migrations.';

  @override
  String get accountChangeBackendTitle => 'تغيير الخادم الخلفي؟';

  @override
  String get accountChangeBackendBody =>
      'يتوقف هذا الجهاز عن المزامنة مع الخادم الخلفي الحالي ويحتفظ بإعداده. لا يُحذف شيء هناك.';

  @override
  String get accountJoinTitle => 'لهذا التلفزيون إعداده الخاص';

  @override
  String get accountJoinBody =>
      'يحتوي حسابك على منزل بالفعل. اختر أيهما يحتفظ به هذا التلفزيون. في الحالتين يمكن التراجع عنه من النسخ الاحتياطي والاستعادة.';

  @override
  String get accountJoinAccount => 'استخدام المنزل الموجود في حسابك';

  @override
  String get accountJoinReplace => 'استبداله بإعداد هذا التلفزيون';

  @override
  String accountSide(Object profiles, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '⁨$profiles⁩ · $count قناة',
      many: '⁨$profiles⁩ · $count قناة',
      few: '⁨$profiles⁩ · $count قنوات',
      two: '⁨$profiles⁩ · قناتان',
      one: '⁨$profiles⁩ · قناة واحدة',
      zero: '⁨$profiles⁩ · لا قنوات',
    );
    return '$_temp0';
  }

  @override
  String get accountJoinUndoNote =>
      'يعيد التراجع إعداد هذا التلفزيون ويسجّل خروجه من حسابك. ثم يسجّل كل ملف شخصي الدخول إلى خوادمه من جديد.';

  @override
  String accountSignedInAs(Object email) {
    return 'تم تسجيل الدخول باسم ⁨$email⁩';
  }

  @override
  String accountSynced(Object when) {
    return 'تمت المزامنة ⁨$when⁩';
  }

  @override
  String get accountNotYet => 'لم تتم المزامنة بعد';

  @override
  String accountSending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'جارٍ إرسال $count تغيير…',
      many: 'جارٍ إرسال $count تغييرًا…',
      few: 'جارٍ إرسال $count تغييرات…',
      two: 'جارٍ إرسال تغييرين…',
      one: 'جارٍ إرسال تغيير واحد…',
      zero: 'لا تغييرات للإرسال',
    );
    return '$_temp0';
  }

  @override
  String accountCantReach(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'سيُرسل $count تغيير عند عودته.',
      many: 'سيُرسل $count تغييرًا عند عودته.',
      few: 'ستُرسل $count تغييرات عند عودته.',
      two: 'سيُرسل تغييران عند عودته.',
      one: 'سيُرسل تغيير واحد عند عودته.',
      zero: 'لا شيء بانتظار الإرسال.',
    );
    return 'تعذّر الوصول إلى الخادم الخلفي. $_temp0';
  }

  @override
  String get accountFullFiles => 'حسابك ممتلئ: الشعارات والملفات.';

  @override
  String get accountFullRecords => 'حسابك ممتلئ: القنوات والإعدادات.';

  @override
  String get accountFullDevices =>
      'لدى هذا الحساب 10 أجهزة. أزل جهازًا من «الأجهزة» أولًا.';

  @override
  String get accountWaitingUndo =>
      'توجد تغييرات من جهاز آخر بانتظار التطبيق: تعذّر حفظ نقطة تراجع أولًا.';

  @override
  String get accountSignedOutRefused =>
      'تم تسجيل الخروج. سجّل الدخول مجددًا لمتابعة المزامنة.';

  @override
  String get accountRemoved => 'أُزيل هذا الجهاز من حسابك. يُحتفظ بإعداده.';

  @override
  String get accountSyncNow => 'المزامنة الآن';

  @override
  String get accountDevices => 'الأجهزة';

  @override
  String get accountThisDevice => 'هذا الجهاز';

  @override
  String accountLastSynced(Object when) {
    return 'آخر مزامنة ⁨$when⁩';
  }

  @override
  String get accountKindTv => 'Android TV';

  @override
  String get accountKindPhone => 'هاتف';

  @override
  String get accountKindLinux => 'Linux';

  @override
  String get accountKindServer => 'خادم Docker';

  @override
  String accountRemoveTitle(Object name) {
    return 'إزالة ⁨$name⁩؟';
  }

  @override
  String get accountRemoveBody =>
      'يتوقف عن المزامنة في المرة القادمة التي يتصل فيها، ويحتفظ بإعداده.';

  @override
  String get accountSignOutTitle => 'تسجيل الخروج من حسابك؟';

  @override
  String get accountSignOutBody =>
      'يتوقف هذا الجهاز عن المزامنة ويحتفظ بإعداده. تستمر أجهزة المنزل الأخرى في المزامنة.';

  @override
  String accountSignOutWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'لم يُرسل $count تغيير أُجري هنا وستُفقد.',
      many: 'لم يُرسل $count تغييرًا أُجري هنا وستُفقد.',
      few: 'لم تُرسل $count تغييرات أُجريت هنا وستُفقد.',
      two: 'لم يُرسل تغييران أُجريا هنا وسيُفقدان.',
      one: 'لم يُرسل تغيير واحد أُجري هنا وسيُفقد.',
      zero: 'لا تغييرات بانتظار الإرسال.',
    );
    return '$_temp0';
  }

  @override
  String get accountDelete => 'حذف بيانات الحساب';

  @override
  String get accountDeleteTitle => 'حذف بيانات الحساب؟';

  @override
  String get accountDeleteBody =>
      'يحذف هذا من الخادم الخلفي ملفات المنزل الشخصية وقنواته وإعداداته وحالة المشاهدة والشعارات والأجهزة. يسجّل كل جهاز خروجه من حسابك ويحتفظ بإعداده الخاص.';

  @override
  String get accountDeleted =>
      'حُذفت بيانات الحساب. يحتفظ كل جهاز بإعداده الخاص.';

  @override
  String get accountJustNow => 'الآن';

  @override
  String accountMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'قبل $count دقيقة',
      many: 'قبل $count دقيقة',
      few: 'قبل $count دقائق',
      two: 'قبل دقيقتين',
      one: 'قبل دقيقة',
      zero: 'الآن',
    );
    return '$_temp0';
  }

  @override
  String accountHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'قبل $count ساعة',
      many: 'قبل $count ساعة',
      few: 'قبل $count ساعات',
      two: 'قبل ساعتين',
      one: 'قبل ساعة',
      zero: 'الآن',
    );
    return '$_temp0';
  }

  @override
  String get accountJoinReplaceServer => 'استبداله بإعداد هذا الخادم';

  @override
  String get accountServerIntro =>
      'اجعل الملفات الشخصية والقنوات والإعدادات على هذا الخادم متطابقة مع أجهزة تلفزيون المنزل. تبقى حسابات الخادم وملفاتها الشخصية على الخادم.';

  @override
  String get audioMono => 'أحادي';

  @override
  String get audioStereo => 'ستيريو';

  @override
  String get audioCommentary => 'تعليق';

  @override
  String get audioDescriptionTrack => 'وصف صوتي';

  @override
  String get audioButton => 'الصوت';

  @override
  String audioValue(Object name) {
    return 'الصوت: ⁨$name⁩';
  }

  @override
  String get audioOnlyOne => 'مسار صوتي واحد فقط';

  @override
  String get captionStyleRow => 'النمط';

  @override
  String get captionStyleTitle => 'نمط الترجمة';

  @override
  String get captionUseSystemStyle => 'استخدام نمط النظام';

  @override
  String get captionPresetDefault => 'افتراضي';

  @override
  String get captionWhiteOnBlack => 'أبيض على أسود';

  @override
  String get captionBlackOnWhite => 'أسود على أبيض';

  @override
  String get captionYellowOnBlack => 'أصفر على أسود';

  @override
  String get captionYellowOnBlue => 'أصفر على أزرق';

  @override
  String get captionCustom => 'مخصص';

  @override
  String get captionCustomize => 'تخصيص';

  @override
  String get captionStyleFixed =>
      'تحتفظ هذه الترجمة بمظهرها الخاص، لذا لا يمكن تغيير نمطها هنا.';

  @override
  String get captionTextColor => 'لون النص';

  @override
  String get captionTextOpacity => 'عتامة النص';

  @override
  String get captionBackgroundColor => 'لون الخلفية';

  @override
  String get captionBackgroundOpacity => 'عتامة الخلفية';

  @override
  String get captionEdge => 'الحافة';

  @override
  String get captionFont => 'الخط';

  @override
  String get captionColorWhite => 'أبيض';

  @override
  String get captionColorYellow => 'أصفر';

  @override
  String get captionColorGreen => 'أخضر';

  @override
  String get captionColorCyan => 'سماوي';

  @override
  String get captionColorBlue => 'أزرق';

  @override
  String get captionColorMagenta => 'أرجواني';

  @override
  String get captionColorRed => 'أحمر';

  @override
  String get captionColorBlack => 'أسود';

  @override
  String get captionEdgeNone => 'بلا';

  @override
  String get captionEdgeOutline => 'إطار';

  @override
  String get captionEdgeDropShadow => 'ظل';

  @override
  String get captionEdgeRaised => 'بارز';

  @override
  String get captionEdgeDepressed => 'غائر';

  @override
  String get captionFontDefault => 'افتراضي';

  @override
  String get captionFontSans => 'بلا تذييل';

  @override
  String get captionFontSerif => 'بتذييل';

  @override
  String get captionFontMono => 'ثابت العرض';

  @override
  String captionPercent(int percent) {
    return '$percent%';
  }

  @override
  String get captionSizeSmall => 'صغير';

  @override
  String get captionSizeMedium => 'متوسط';

  @override
  String get captionSizeLarge => 'كبير';

  @override
  String get captionSizeExtraLarge => 'كبير جدًا';

  @override
  String get seeAll => 'عرض الكل';

  @override
  String onDemandRowHeading(Object row, int count) {
    return '⁨$row⁩ · $count';
  }

  @override
  String get scrollBack => 'التمرير للخلف';

  @override
  String get scrollForward => 'التمرير للأمام';

  @override
  String get menuPictureSound => 'الصورة والصوت';

  @override
  String get menuProfilesAccount => 'الملفات الشخصية والحساب';

  @override
  String get menuOtherDevices => 'أجهزة أخرى';

  @override
  String get menuSystem => 'النظام';

  @override
  String get menuOnAir => 'على الهواء';

  @override
  String get menuWhatPlays => 'ما يُعرض';

  @override
  String get menuOnScreen => 'على الشاشة';

  @override
  String get menuEditChannels => 'تعديل القنوات';

  @override
  String get menuNumberOfChannels => 'عدد القنوات';

  @override
  String get menuGuideRange => 'مدى الدليل';

  @override
  String get menuOrder => 'الترتيب';

  @override
  String get menuUseDefaultCard => 'استخدام البطاقة الافتراضية';

  @override
  String get menuYourImage => 'صورتك';

  @override
  String get menuReshuffleNow => 'إعادة الخلط الآن';

  @override
  String get menuContent => 'المحتوى';

  @override
  String get menuMainSettingOnly => 'الإعداد الرئيسي';

  @override
  String get menuSetForChannel => 'مضبوط لهذه القناة';

  @override
  String menuChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة',
      many: '$count قناة',
      few: '$count قنوات',
      two: 'قناتان',
      one: 'قناة واحدة',
      zero: 'لا قنوات',
    );
    return '$_temp0';
  }

  @override
  String menuSleepLeft(Object minutes) {
    return 'متبقٍ ⁨$minutes⁩ د';
  }

  @override
  String get menuNumberTitle => 'رقم القناة';

  @override
  String get menuNumberSwap =>
      'إذا كان لقناة أخرى هذا الرقم، تتبادل القناتان رقميهما.';

  @override
  String get menuNumberTooLow => 'يجب أن يكون الرقم 1 أو أكثر.';

  @override
  String menuVersion(Object version) {
    return 'الإصدار ⁨$version⁩';
  }

  @override
  String get menuAboutChannels =>
      'قائمة قنواتك ودليل البرامج وما يُعرض على قنواتك.';

  @override
  String get menuAboutPictureSound =>
      'طريقة تشغيل البرامج ومظهرها: الجودة والترجمة والصوت والمظهر القديم.';

  @override
  String get menuAboutServers =>
      'مصدر البرامج: خوادم الوسائط لديك ومصادر البث المباشر والمكتبة.';

  @override
  String get menuAboutProfilesAccount =>
      'من يشاهد، وحساب المنزل، والمشاركة، وسجل المشاهدة.';

  @override
  String get menuAboutOtherDevices =>
      'استخدم هاتفك كجهاز تحكم، وأرسل قنواتك إلى أجهزة تلفزيون أخرى.';

  @override
  String get menuAboutSystem =>
      'اللغة والنسخ الاحتياطية وتقارير الأخطاء والتراخيص.';

  @override
  String get menuAddYouTube => 'إضافة YouTube';

  @override
  String get colorDefault => 'افتراضي';
}
