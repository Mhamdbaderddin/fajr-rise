/// All text in the app, English first and Arabic second.
class Strings {
  const Strings(this.language);
  final String language;
  bool get isArabic => language == 'ar';

  String t(String key) {
    final pair = _all[key];
    assert(pair != null, 'Missing text: $key');
    return pair == null ? key : pair[isArabic ? 1 : 0];
  }

  /// Text with one value filled in.
  String f(String key, Object value) => t(key).replaceAll('{}', '$value');

  String minutes(int n) => f('nMinutes', n);

  String duration(Duration d) {
    final h = d.inHours, m = d.inMinutes % 60;
    if (h == 0) return minutes(m);
    return m == 0 ? f('nHours', h) : '${f('nHours', h)} ${minutes(m)}';
  }

  /// Text for the native alarm screen, which works without Flutter.
  Map<String, String> get alarmLabels => {
    for (final e in _alarm.entries) e.key: t(e.value),
  };

  static Iterable<String> get keys => _all.keys;
  static List<String> pair(String key) => _all[key]!;

  static const _alarm = {
    'title': 'alarmTitle',
    'subtitle': 'alarmSubtitle',
    'channel': 'alarmChannel',
    'tapToOpen': 'tapToOpen',
    'scan': 'scan',
    'camera': 'openCamera',
    'awake': 'iAmAwake',
    'stop': 'stop',
    'snooze': 'snooze',
    'snoozeFailed': 'snoozeFailed',
    'emergency': 'emergency',
    'emergencyAsk': 'emergencyAsk',
    'emergencyConfirm': 'emergencyConfirm',
    'yes': 'yes',
    'no': 'no',
    'scanHint': 'scanHint',
    'noCamera': 'noCamera',
    'wrongCode': 'wrongCode',
  };

  static const _all = <String, List<String>>{
    'appName': ['FajrRise', 'فجر'],
    'nMinutes': ['{} min', '{} د'],
    'nHours': ['{} h', '{} س'],
    'yes': ['Yes', 'نعم'],
    'no': ['No', 'لا'],
    'ok': ['OK', 'حسنًا'],
    'cancel': ['Cancel', 'إلغاء'],
    'next': ['Continue', 'متابعة'],
    'back': ['Back', 'رجوع'],
    'off': ['Off', 'متوقف'],
    'notNow': ['Not now', 'ليس الآن'],
    'error': ['Something went wrong: {}', 'حدث خطأ: {}'],
    // Ringing screen
    'alarmTitle': ['Time to wake up for Fajr', 'حان وقت الاستيقاظ لصلاة الفجر'],
    'alarmSubtitle': [
      'Get up, finish your challenge and start your day with prayer.',
      'انهض وأكمل التحدي، وابدأ يومك بالصلاة.',
    ],
    'alarmChannel': ['Fajr alarm', 'منبه الفجر'],
    'tapToOpen': ['Tap to open the alarm', 'اضغط لفتح المنبه'],
    'scan': ['Scan QR', 'امسح الرمز'],
    'openCamera': ['Open camera', 'افتح الكاميرا'],
    'iAmAwake': ["I'm awake", 'أنا مستيقظ'],
    'stop': ['Stop', 'إيقاف'],
    'snooze': ['Emergency snooze', 'غفوة طارئة'],
    'snoozeFailed': [
      'The snooze could not be set, so the alarm keeps ringing.',
      'تعذر ضبط الغفوة، لذلك يستمر المنبه.',
    ],
    'snoozed': [
      'Snoozed. The alarm will ring again.',
      'تم التأجيل، وسيرن المنبه مجددًا.',
    ],
    'emergency': ['Emergency option', 'خيار الطوارئ'],
    'emergencyAsk': [
      'Use this only if you are ill, or cannot reach or scan your code. Continue?',
      'استخدم هذا فقط إذا كنت مريضًا أو لا تستطيع الوصول إلى رمزك أو مسحه. هل تريد المتابعة؟',
    ],
    'emergencyConfirm': [
      'All alarms for this morning will stop. Are you sure you are awake?',
      'ستتوقف جميع منبهات هذا الصباح. هل أنت متأكد أنك مستيقظ؟',
    ],
    'scanHint': [
      'Point the camera at your FajrRise code',
      'وجّه الكاميرا نحو رمز فجر الخاص بك',
    ],
    'noCamera': [
      'The camera is not available. Allow it in Settings, or use the emergency option.',
      'الكاميرا غير متاحة. اسمح بها من الإعدادات أو استخدم خيار الطوارئ.',
    ],
    'wrongCode': [
      'That is not your code. Try again.',
      'هذا ليس رمزك. حاول مجددًا.',
    ],
    'oldCode': [
      'This is an old FajrRise code. Use the newest one.',
      'هذا رمز فجر قديم. استخدم الرمز الأحدث.',
    ],
    // Home
    'greetNight': ['Peace be upon you', 'السلام عليكم'],
    'greetMorning': ['Good morning', 'صباح الخير'],
    'greetEvening': ['Good evening', 'مساء الخير'],
    'untilFajr': ['until Fajr', 'حتى الفجر'],
    'nextFajr': ['Next Fajr', 'الفجر القادم'],
    'todayFajr': ['Today', 'اليوم'],
    'noTimes': ['No prayer times yet', 'لا توجد مواقيت بعد'],
    'noTimesHint': [
      'Choose your place or set a time',
      'اختر مكانك أو اضبط الوقت يدويًا',
    ],
    'alarmSet': ['Alarm is set', 'المنبه مضبوط'],
    'alarmSetAt': ['Confirmed by your phone for {}', 'أكّده هاتفك عند {}'],
    'alarmLimited': [
      'Reminder set, limited reliability',
      'تذكير مضبوط بموثوقية محدودة',
    ],
    'alarmLimitedHint': [
      'This iOS version only allows notifications, which silent mode can mute.',
      'إصدار iOS هذا يسمح بالإشعارات فقط، وقد يكتمها الوضع الصامت.',
    ],
    'alarmNotSet': ['Alarm is NOT set', 'المنبه غير مضبوط'],
    'alarmOff': ['Alarm is switched off', 'المنبه متوقف'],
    'alarmNoPermission': [
      'Alarm permission is missing',
      'إذن المنبه غير ممنوح',
    ],
    'alarmExpires': [
      'The app expires before this alarm. Renew it first.',
      'تنتهي صلاحية التطبيق قبل هذا المنبه. جدّده أولًا.',
    ],
    'alarmCheck': ['Open diagnostics to see why', 'افتح الفحص لمعرفة السبب'],
    'checking': ['Checking…', 'جارٍ التحقق…'],
    'coveredUntil': ['Alarms set until {}', 'المنبهات مضبوطة حتى {}'],
    'offlineWarning': [
      'Prayer times are running out. Connect to the internet to renew them.',
      'أوشكت المواقيت المحفوظة على الانتهاء. اتصل بالإنترنت لتحديثها.',
    ],
    'challengeWaiting': [
      'Your wake-up challenge is waiting',
      'تحدي الاستيقاظ بانتظارك',
    ],
    'bedtime': ['Bedtime', 'وقت النوم'],
    'streak': ['Streak', 'أيام متتالية'],
    'nDays': ['{} days', '{} يوم'],
    'qrChallenge': ['Wake-up challenge', 'تحدي الاستيقاظ'],
    'qrReady': ['Ready: {}', 'جاهز: {}'],
    'qrMissing': ['Not set up', 'غير مُعدّ'],
    'home': ['Home', 'الرئيسية'],
    'sleep': ['Sleep', 'النوم'],
    'stats': ['Progress', 'التقدم'],
    'settings': ['Settings', 'الإعدادات'],
    // Alarm settings
    'alarm': ['Alarm', 'المنبه'],
    'alarmEnabled': ['Fajr alarm', 'منبه الفجر'],
    'beforeFajr': ['Wake me before Fajr', 'أيقظني قبل الفجر'],
    'backup': ['Backup alarm', 'منبه احتياطي'],
    'backupHint': [
      'Rings again after the first alarm',
      'يرن مجددًا بعد المنبه الأول',
    ],
    'rescue': ['Rescue alarm', 'منبه الإنقاذ'],
    'rescueHint': [
      'Rings if the challenge is still not done',
      'يرن إذا لم يكتمل التحدي بعد',
    ],
    'snoozeLength': ['Emergency snooze', 'مدة الغفوة الطارئة'],
    'days': ['Days', 'الأيام'],
    'day1': ['Mon', 'الاثنين'],
    'day2': ['Tue', 'الثلاثاء'],
    'day3': ['Wed', 'الأربعاء'],
    'day4': ['Thu', 'الخميس'],
    'day5': ['Fri', 'الجمعة'],
    'day6': ['Sat', 'السبت'],
    'day7': ['Sun', 'الأحد'],
    'sound': ['Sound', 'الصوت'],
    'sound_dawn': ['Dawn bells', 'أجراس الفجر'],
    'sound_rise': ['Rising chimes', 'نغمات متصاعدة'],
    'sound_strong': ['Strong beeps', 'صفير قوي'],
    'intensity': ['Intensity', 'الشدة'],
    'gentle': ['Gentle', 'لطيف'],
    'progressive': ['Progressive', 'متدرج'],
    'strong': ['Strong', 'قوي'],
    'intensityHint': [
      'Android raises the volume after 30 and 60 seconds. On iPhone, iOS controls the volume, so the sound itself grows louder. Backup and rescue alarms are always strong.',
      'يرفع أندرويد الصوت بعد 30 و60 ثانية. أما في آيفون فالنظام يتحكم بمستوى الصوت، لذلك يتصاعد الصوت نفسه. المنبه الاحتياطي ومنبه الإنقاذ قويان دائمًا.',
    ],
    'vibration': ['Vibration (Android)', 'الاهتزاز (أندرويد)'],
    // Prayer times
    'prayerTimes': ['Prayer times', 'مواقيت الصلاة'],
    'place': ['Place', 'المكان'],
    'noPlace': ['Not chosen', 'لم يُختر'],
    'useLocation': ['Use my approximate location', 'استخدم موقعي التقريبي'],
    'locationNote': [
      'Your position is rounded to about 1 km and sent to AlAdhan, a free prayer-time service, only to look up times. It is saved only on this phone. You can choose a city instead.',
      'يُقرّب موقعك إلى نحو 1 كم ويُرسل إلى خدمة AlAdhan المجانية لمعرفة المواقيت فقط، ويُحفظ على هذا الهاتف وحده. يمكنك اختيار مدينة بدلًا من ذلك.',
    ],
    'agree': ['Agree and continue', 'أوافق وأتابع'],
    'myLocation': ['My location', 'موقعي'],
    'locationFailed': [
      'Your location could not be read. Choose a city instead.',
      'تعذرت قراءة موقعك. اختر مدينة بدلًا من ذلك.',
    ],
    'fajr': ['Fajr', 'الفجر'],
    'sunrise': ['sunrise', 'الشروق'],
    'chooseCity': ['Choose a city', 'اختر مدينة'],
    'city': ['City (in English)', 'المدينة (بالإنجليزية)'],
    'country': ['Country (in English)', 'الدولة (بالإنجليزية)'],
    'search': ['Search', 'بحث'],
    'isThisRight': ['Is this the right place?', 'هل هذا هو المكان الصحيح؟'],
    'cityFailed': [
      'The city could not be found right now. Check the spelling and your connection.',
      'تعذر العثور على المدينة الآن. تحقق من الكتابة والاتصال.',
    ],
    'manualTime': ['Set Fajr time by hand', 'ضبط وقت الفجر يدويًا'],
    'manualHint': [
      'This time stays the same every day. Fajr moves, so check it often.',
      'يبقى هذا الوقت ثابتًا كل يوم، بينما يتغير وقت الفجر، فراجعه باستمرار.',
    ],
    'method': ['Calculation method', 'طريقة الحساب'],
    'method0': ['Shia Ithna-Ashari (Jafari)', 'الشيعة الإثنا عشرية (جعفري)'],
    'method7': ['Tehran Institute of Geophysics', 'معهد الجيوفيزياء، طهران'],
    'offset': ['Adjust Fajr', 'تعديل وقت الفجر'],
    'offsetHint': [
      'Match your mosque or a trusted timetable such as Al-Maaref.',
      'طابقه مع مسجدك أو مع جدول تثق به مثل شبكة المعارف.',
    ],
    // Object
    'methodQr': ['QR code', 'رمز'],
    'methodObject': ['Photo of an object', 'صورة شيء'],
    'backupQr': ['Backup: your QR code', 'البديل: رمزك'],
    'objectIntro': [
      'Choose something fixed that makes you get up, such as the bathroom sink. Do not use something you can carry to bed. Take the photos with the light on, as it will be at Fajr.',
      'اختر شيئًا ثابتًا يجعلك تنهض، مثل مغسلة الحمّام، لا شيئًا يمكنك حمله إلى السرير. التقط الصور والضوء مضاء كما سيكون وقت الفجر.',
    ],
    'objectName': ['What is it?', 'ما هو؟'],
    'objectDefault': ['Bathroom sink', 'مغسلة الحمّام'],
    'takePhotos': ['Take the photos', 'التقط الصور'],
    'retakePhotos': ['Take new photos', 'التقط صورًا جديدة'],
    'takePhoto': ['Take photo', 'التقط صورة'],
    'cameraLight': ['Light', 'الضوء'],
    'testObject': ['Test it now', 'اختبره الآن'],
    'objectTested': [
      'Tested. Your alarm uses this.',
      'تم الاختبار، وسيستخدمه منبهك.',
    ],
    'objectUntested': [
      'Not tested yet. Until the test works, your alarm uses your QR code. Without a QR code there is no challenge.',
      'لم يُختبر بعد. إلى أن ينجح الاختبار سيستخدم منبهك الرمز. ومن دون رمز لن يكون هناك تحدٍّ.',
    ],
    'objectWorks': ['It recognised your object', 'تعرّف على الشيء الذي اخترته'],
    'objectNoBackup': [
      'Create a QR code as a backup, in case the camera does not recognise your object.',
      'أنشئ رمزًا احتياطيًا في حال لم تتعرف الكاميرا على الشيء الذي اخترته.',
    ],
    'deleteObject': ['Delete the photos', 'احذف الصور'],
    'deleteObjectAsk': [
      'The photos will be deleted from this phone and cannot be recovered. Delete them?',
      'ستُحذف الصور من هذا الهاتف ولا يمكن استعادتها. هل تريد حذفها؟',
    ],
    'objectStep': [
      'Photo {} of your object. Fill the square and change the angle a little each time.',
      'الصورة {} للشيء. املأ المربع وغيّر الزاوية قليلًا كل مرة.',
    ],
    'bedStep': [
      'Photo {} from your bed. Show what is around it, so the app knows what is NOT your object.',
      'الصورة {} من سريرك. صوّر ما حوله ليعرف التطبيق ما ليس هو الشيء المطلوب.',
    ],
    'objectTooSimilar': [
      'These photos look too much alike. Choose another object or take them more carefully.',
      'هذه الصور متشابهة جدًا. اختر شيئًا آخر أو التقطها بعناية أكبر.',
    ],
    'objectSaveFailed': [
      'The photos could not be saved. Try again.',
      'تعذر حفظ الصور. حاول مجددًا.',
    ],
    'objectHint': [
      'Fill the square with: {}. Hold still.',
      'املأ المربع بـ: {}. ثبّت الهاتف.',
    ],
    'objectMissing': [
      'The photos are missing. Use your QR code or the emergency option.',
      'الصور غير موجودة. استخدم رمزك أو خيار الطوارئ.',
    ],
    'useQr': ['Use my QR code', 'استخدم رمزي'],
    'objectTitle': ['Get up and find it', 'انهض وابحث عنه'],
    // QR
    'createQr': ['Create my code', 'إنشاء رمزي'],
    'qrIntro': [
      'Print this code or show it on another device, and place it away from your bed, near the bathroom or prayer area.',
      'اطبع هذا الرمز أو اعرضه على جهاز آخر، وضعه بعيدًا عن سريرك، قرب الحمّام أو مكان الصلاة.',
    ],
    'qrPlace': ['Where is it?', 'أين وضعته؟'],
    'qrPlaceDefault': ['Bathroom', 'الحمّام'],
    'share': ['Save, print or share', 'حفظ أو طباعة أو مشاركة'],
    'tryScan': ['Test my code', 'اختبر رمزي'],
    'scanWorks': ['Your code works', 'رمزك يعمل'],
    'newCode': ['Create a new code', 'إنشاء رمز جديد'],
    'newCodeAsk': [
      'Your printed code will stop working. Create a new one?',
      'سيتوقف رمزك المطبوع عن العمل. هل تريد إنشاء رمز جديد؟',
    ],
    // Challenge
    'challengeTitle': ['Get up and scan your code', 'انهض وامسح رمزك'],
    'challengeAt': ['It is at: {}', 'مكانه: {}'],
    'success': ['You are awake!', 'لقد استيقظت!'],
    'testDone': ['The alarm test worked', 'نجح اختبار المنبه'],
    // Routine
    'routine1': ['You are awake!', 'لقد استيقظت!'],
    'routine2': ['Perform wudu', 'توضّأ'],
    'routine3': ['Pray Fajr', 'صلِّ الفجر'],
    'routine4': [
      'Tasbih of Lady Fatima al-Zahra (optional)',
      'تسبيح السيدة الزهراء (ع) (اختياري)',
    ],
    'confirmPrayer': ['I have prayed Fajr', 'صلّيت الفجر'],
    'prayerSaved': ['May Allah accept your prayer', 'تقبّل الله صلاتك'],
    'fajrEndsIn': ['Time left for Fajr: {}', 'الوقت المتبقي لصلاة الفجر: {}'],
    // Sleep
    'sleepTarget': ['Sleep I want', 'مدة النوم المطلوبة'],
    'goToBedAt': ['Go to bed at', 'اخلد إلى النوم عند'],
    'goalIs': [
      'Your goal is {}. Move towards it in small steps.',
      'هدفك {}. اقترب منه بخطوات صغيرة.',
    ],
    'usualBedtime': ['My usual bedtime', 'وقت نومي المعتاد'],
    'step': ['Change per night', 'التغيير كل ليلة'],
    'reminders': ['Bedtime reminders', 'تذكيرات النوم'],
    'windDown': ['Wind down before bed', 'الاستعداد قبل النوم'],
    'goingToBed': ["I'm going to bed", 'سأنام الآن'],
    'goodNight': ['Good night. Sleep well.', 'تصبح على خير، نومًا هنيئًا.'],
    'lastSleep': ['Last recorded sleep: {}', 'آخر نوم مسجل: {}'],
    'sleepNote': [
      'An alarm cannot replace enough sleep.',
      'لا يُغني المنبه عن النوم الكافي.',
    ],
    'checklist': ['Before you sleep', 'قبل أن تنام'],
    'check1': ['Prepare prayer clothes', 'جهّز ملابس الصلاة'],
    'check2': [
      'Prepare the prayer mat and turbah',
      'جهّز سجادة الصلاة والتربة',
    ],
    'check3': ['Intend to wake up for Fajr', 'اعقد النية على الاستيقاظ للفجر'],
    'check4': ['Put the phone away from the bed', 'ضع الهاتف بعيدًا عن السرير'],
    'check5': [
      'Check your QR code or object',
      'تأكد من رمزك أو الشيء الذي اخترته',
    ],
    'check6': ['Go to sleep on time', 'نم في الوقت المحدد'],
    'windDownTitle': ['Time to wind down', 'حان وقت الاستعداد للنوم'],
    'windDownBody': [
      'Prepare for Fajr and put your phone away.',
      'استعدّ للفجر وضع هاتفك جانبًا.',
    ],
    'bedtimeTitle': ['Time to sleep', 'حان وقت النوم'],
    'bedtimeBody': [
      'Sleep now to wake up rested for Fajr.',
      'نم الآن لتستيقظ مرتاحًا لصلاة الفجر.',
    ],
    'openAppTitle': [
      'Open FajrRise to keep your alarms',
      'افتح تطبيق فجر لتستمر منبهاتك',
    ],
    'openAppBody': [
      'Only a few days of alarms are left.',
      'بقيت منبهات لأيام قليلة فقط.',
    ],
    'expiryTitle': [
      'FajrRise expires in 2 days',
      'تنتهي صلاحية فجر خلال يومين',
    ],
    'expiryBody': [
      'Renew the app so that your alarm keeps working.',
      'جدّد التطبيق ليستمر المنبه في العمل.',
    ],
    // Statistics
    'noStats': [
      'Your first morning will appear here.',
      'سيظهر صباحك الأول هنا.',
    ],
    'encourage0': ['Every morning is a new chance.', 'كل صباح فرصة جديدة.'],
    'encourage1': ['A good start. Keep going.', 'بداية طيبة، واصل.'],
    'encourage2': ['Wonderful consistency!', 'مواظبة رائعة!'],
    'currentStreak': ['Current streak', 'التتابع الحالي'],
    'longestStreak': ['Longest streak', 'أطول تتابع'],
    'wakeUps': ['Successful wake-ups', 'مرات الاستيقاظ'],
    'missed': ['Missed', 'فائتة'],
    'qrRate': ['Challenge completed', 'إكمال التحدي'],
    'avgScan': ['Average time to finish', 'متوسط وقت الإكمال'],
    'prayerRate': ['Prayers confirmed', 'الصلوات المؤكدة'],
    'last8weeks': [
      'Wake-ups per week, last 8 weeks',
      'الاستيقاظ أسبوعيًا، آخر 8 أسابيع',
    ],
    'legend': [
      '✓ awake   ● awake and prayed   – missed   ! emergency',
      '✓ استيقاظ   ● استيقاظ وصلاة   – فائت   ! طارئ',
    ],
    'exportStats': ['Share my progress', 'مشاركة تقدمي'],
    // Settings
    'language': ['Language', 'اللغة'],
    'theme': ['Appearance', 'المظهر'],
    'system': ['System', 'النظام'],
    'light': ['Light', 'فاتح'],
    'dark': ['Dark', 'داكن'],
    'diagnostics': ['Alarm check', 'فحص المنبه'],
    'privacy': ['Privacy', 'الخصوصية'],
    'privacyText': [
      'No account, ads or analytics. Settings, statistics, your QR code and your photos stay on this phone. Only your rounded location or city is sent to AlAdhan to look up prayer times.',
      'بلا حساب أو إعلانات أو تتبع. تبقى الإعدادات والإحصاءات ورمزك وصورك على هذا الهاتف. يُرسل موقعك المقرّب أو مدينتك فقط إلى AlAdhan لمعرفة المواقيت.',
    ],
    // Diagnostics
    'd_alarmKit': ['Alarm permission', 'إذن المنبه'],
    'd_exactAlarm': ['Exact alarms', 'المنبهات الدقيقة'],
    'd_notifications': ['Notifications', 'الإشعارات'],
    'd_fullScreen': ['Show over the lock screen', 'العرض فوق شاشة القفل'],
    'd_battery': ['No battery restrictions', 'بلا قيود على البطارية'],
    'd_alarmVolume': ['Alarm volume is on', 'صوت المنبه مفعّل'],
    'd_camera': ['Camera for scanning', 'الكاميرا للمسح'],
    'd_next': ['Next alarm confirmed', 'المنبه القادم مؤكد'],
    'd_qr': ['Wake-up challenge ready', 'تحدي الاستيقاظ جاهز'],
    'd_test': ['Alarm test completed', 'اكتمل اختبار المنبه'],
    'd_expiry': ['App expires on {}', 'تنتهي صلاحية التطبيق في {}'],
    'd_missing': [
      '{} planned alarms are not set',
      'عدد المنبهات غير المضبوطة: {}',
    ],
    'fix': ['Fix', 'إصلاح'],
    'testAlarm': ['Test in 1 minute', 'اختبار بعد دقيقة'],
    'testSet': [
      'Test alarm set. Close the app, lock the phone and wait one minute.',
      'تم ضبط منبه الاختبار. أغلق التطبيق واقفل الهاتف وانتظر دقيقة.',
    ],
    'testFailed': [
      'The test alarm could not be set: {}',
      'تعذر ضبط منبه الاختبار: {}',
    ],
    'limits': ['The alarm cannot ring if', 'لا يمكن للمنبه أن يرن إذا'],
    'limitsText': [
      '• the phone is off or its battery is empty\n• alarm permission is removed\n• Android: you force-stop the app, or the maker\'s battery saver blocks it\n• iPhone: the free app signature has expired (this may also stop alarms already set)\n\nOn iPhone the system alarm can always be stopped. The backup and rescue alarms still ring until you scan.',
      '• كان الهاتف مطفأً أو نفدت بطاريته\n• أُزيل إذن المنبه\n• أندرويد: أوقفت التطبيق إجباريًا أو منعه موفّر البطارية\n• آيفون: انتهت صلاحية التوقيع المجاني (وقد يوقف ذلك المنبهات المضبوطة أيضًا)\n\nيمكن دائمًا إيقاف منبه النظام في آيفون، لكن المنبه الاحتياطي ومنبه الإنقاذ يرنان حتى تمسح الرمز.',
    ],
    // Onboarding
    'welcome': ['Wake up for Fajr, every day', 'استيقظ لصلاة الفجر كل يوم'],
    'welcomeText': [
      'A real alarm, a code that gets you out of bed, and a calm start to your prayer.',
      'منبه حقيقي، ورمز يُخرجك من السرير، وبداية هادئة لصلاتك.',
    ],
    'allowAlarm': ['Allow the alarm', 'السماح بالمنبه'],
    'allowAlarmText': [
      'Your phone will ask whether FajrRise may set alarms. Without this it cannot wake you.',
      'سيسألك هاتفك عن السماح لتطبيق فجر بضبط المنبهات. من دون ذلك لا يمكنه إيقاظك.',
    ],
    'finish': ['Set my alarm', 'اضبط منبهي'],
  };
}
