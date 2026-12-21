import 'app_language.dart';

/// Typed localization strings for English, Amharic (አማርኛ), and Wolaytta
/// (Wolayttattuwa).
class AppStrings {
  const AppStrings._(this.language);

  final AppLanguage language;

  static const AppStrings en = AppStrings._(AppLanguage.en);
  static const AppStrings am = AppStrings._(AppLanguage.am);
  static const AppStrings wal = AppStrings._(AppLanguage.wal);

  static AppStrings of(AppLanguage language) => switch (language) {
    AppLanguage.en => en,
    AppLanguage.am => am,
    AppLanguage.wal => wal,
  };

  String _t(String enText, String amText, String walText) => switch (language) {
    AppLanguage.en => enText,
    AppLanguage.am => amText,
    AppLanguage.wal => walText,
  };

  // --- Common & Navigation ---
  String get loadingApp => _t('Loading UniFix', 'UniFix እየተከፈተ ነው', 'UniFix dooyettiiddi de’ees');
  String get appName => 'UniFix';
  String get appTagline => _t(
    'Campus maintenance, sorted.',
    'የግቢ ጥገና ሥራ በቀላሉ።',
    'Yuuniversitiyaa giigisso oosoy metennan giigees.',
  );
  String get languageSectionTitle => _t('Language', 'ቋንቋ', 'Doonaa');
  String languageOptionA11y(String label) =>
      _t('$label language', '$label ቋንቋ', '$label doonaa');
  String get back => _t('Back', 'ተመለስ', 'Simma');
  String get cancel => _t('Cancel', 'ይቅር', 'Agga');
  String savedDashboard(String date, {required bool refreshing}) => refreshing
      ? _t('Updating · Saved $date', 'እየታደሰ ነው · የተቀመጠው $date', 'Oorattissiiddi de’ees · $date minjjettiis')
      : _t('Offline · Saved $date', 'ከመስመር ውጭ · የተቀመጠው $date', 'Gakkuway baawa · $date minjjettiis');
  String get refresh => _t('Refresh', 'አድስ', 'Oorattissa');
  String get retry => _t('Retry', 'እንደገና ሞክር', 'Zaarettada mala');
  String get tryAgain => _t('Try again', 'እንደገና ሞክር', 'Zaarettada mala');
  String get offlineTitle => _t(
    'You are offline',
    'ከኢንተርኔት ጋር አልተገናኙም',
    'Intterneetey baawa',
  );
  String get somethingWrongTitle =>
      _t('Something went wrong', 'የሆነ ስህተት ተፈጥሯል', 'Issi balay merettiis');
  String get somethingWrongTryAgain => _t(
    'Something went wrong. Please try again.',
    'የሆነ ስህተት ተፈጥሯል። እባክዎ እንደገና ይሞክሩ።',
    'Issi balay merettiis. Hayyanaa zaarettada mala.',
  );
  String get requestTimedOut => _t(
    'UniFix took too long to respond. Please try again.',
    'UniFix ምላሽ ለመስጠት ዘግይቷል። እንደገና ይሞክሩ።',
    'UniFix zaaruwa immanawu gam\'iis. Zaarettada mala.',
  );
  String get noConnectionTryAgain => _t(
    'No connection. Check your internet and try again.',
    'ግንኙነት የለም። ኢንተርኔትዎን ያረጋግጡና እንደገና ይሞክሩ።',
    'Intterneetey baawa. Ne gakkettaa xeellada zaarettada mala.',
  );
  String get requestCancelled =>
      _t('The request was cancelled.', 'ጥያቄው ተሰርዟል።', 'Oychay attiis.');

  // Navigation bar / rail labels
  String get navHome => _t('Home', 'መነሻ', 'Doometta');
  String get navMyReports => _t('My Reports', 'ሪፖርቶቼ', 'Ta erissota');
  String get navScan => _t('Scan', 'ስካን', 'Iskaane');
  String get navScanQrCode =>
      _t('Scan QR code', 'የQR ኮድ ስካን', 'QR koodiya iskaane ootta');
  String get navProfile => _t('Profile', 'መገለጫ', 'Ta naqaashaa');
  String get navMyTasks => _t('My Tasks', 'ተግባሮቼ', 'Ta oosota');
  String get navWorkHistory => _t('Work History', 'የሥራ ታሪክ', 'Ooso taarikiya');

  // Guided tours
  String get replayGuide => _t('Replay app tour', 'የመተግበሪያውን መመሪያ ድገም', 'Appiya ogiya zaaretta');
  String get reportGuide => _t('How to report', 'እንዴት ሪፖርት ማድረግ እንደሚቻል', 'Erissiyo ogiya');
  String get skipGuide => _t('Skip', 'ዝለል', 'Agga');
  String get nextGuide => _t('Next', 'ቀጣይ', 'Kaalla');
  String get finishGuide => _t('Done', 'ጨርስ', 'Wurssa');
  String get scanGuide => _t(
    'Scan the label on the door. Check the room, then start a report with the location filled in.',
    'በበሩ ላይ ያለውን ኮድ ስካን ያድርጉ። ክፍሉን አረጋግጠው አድራሻው የተሞላለትን ሪፖርት ይጀምሩ።',
    'Penggiyaa malaataa iskaane ootta. Kifiiliyaa xeellada bessay kunttettida erissuwa doomma.',
  );
  String get manualGuide => _t(
    'No label? Choose the building and room here. Add a title, category and description. You can attach photos, then check the priority and submit.',
    'ኮድ ከሌለ ሕንፃውንና ክፍሉን እዚህ ይምረጡ። ርዕስ፣ ምድብና መግለጫ ያክሉ። ከፈለጉ ፎቶ ያያይዙ፣ ቅድሚያውን ያረጋግጡና ይላኩ።',
    'Malaatay baawaa? Keettaanne kifiiliyaa doora. Huuphe qofaa, qommuwaanne qonccissuwa gujja. Misileta gujjana danddayaasa. Kaseyetettaa xeellada yedda.',
  );
  String get trackGuide => _t(
    'Open a report to follow repairs. Once it is resolved, let the team know if the fix worked.',
    'ጥገናውን ለመከታተል ሪፖርቱን ይክፈቱ። ሲጠናቀቅ ችግሩ መፈታቱን ለቡድኑ ያሳውቁ።',
    'Giigissuwa kaallanaawu erissuwa dooya. Giigidoogaappe guyyiyan metoy giigidaakko erissa.',
  );
  String get alertsGuide => _t(
    'Check the bell for updates. Tap an alert to open the related report.',
    'ለአዳዲስ መረጃዎች ደወሉን ይመልከቱ። ሪፖርቱን ለመክፈት ማሳወቂያውን ይንኩ።',
    'Ooratta erissuwa hawaan xeella. Erissuwa dooyanaawu bochcha.',
  );
  String get profileGuide => _t(
    'Change the language or appearance here. You can also replay this tour anytime.',
    'ቋንቋና ገጽታን እዚህ ይቀይሩ። ይህን መመሪያ በፈለጉበት ጊዜ መድገም ይችላሉ።',
    'Doonaanne beettiyo hanotaa hawaan laamma. Ha ogiya ay wodenka zaarettada xeellana danddayaasa.',
  );
  String get jobsGuide => _t(
    'Find assigned repairs here, with overdue jobs first. Open a job to check the room, priority and deadline.',
    'የተመደቡልዎትን ጥገናዎች እዚህ ያገኛሉ። ጊዜያቸው ያለፈባቸው ይቀድማሉ። ክፍሉን፣ ቅድሚያውንና የጊዜ ገደቡን ለማየት ሥራውን ይክፈቱ።',
    'Neeyyo imettida oosota hawaan xeella. Wodey aadhdhidaagaa koyro. Kifiiliyaa, kaseyetettaanne wodiya xeellanaawu oosuwa dooya.',
  );
  String get workGuide => _t(
    'Accept the task to start. Log time and notes as you work. Add a photo of the repair and send a summary to the admin for review.',
    'ለመጀመር ተግባሩን ይቀበሉ። ጊዜና ማስታወሻ ይመዝግቡ። የጥገናውን ፎቶ ያክሉና ማጠቃለያውን ለአስተዳዳሪው ይላኩ።',
    'Oosuwa ekkada doomma. Wodiyaanne qofaa xaafa. Giigissuwa misiliyaa gujjada qonccissuwa haariyaawu yedda.',
  );
  String get detailsGuide => _t(
    'Give the issue a short title, choose a category and describe what happened and where.',
    'አጭር ርዕስ ይስጡ፣ ምድብ ይምረጡና ምን እና የት እንደተፈጠረ ይግለጹ።',
    'Qantta huuphe qofaa xaafa. Qommuwa doora. Metoy aybaakko, awaan hanidaakko qonccissa.',
  );
  String get submitGuide => _t(
    'Check the location and details, then submit. Keep the reference number to track the repair in My Reports.',
    'ቦታውንና ዝርዝሩን ያረጋግጡና ይላኩ። በሪፖርቶቼ ውስጥ ጥገናውን ለመከታተል የማጣቀሻ ቁጥሩን ይያዙ።',
    'Sohuwaanne naqaashaa xeellada yedda. Ta erissota giddon giigissuwa kaallanaawu payduwa naaga.',
  );

  // --- Auth & Passwords ---
  String get signInEyebrow =>
      _t('UNIFIX CAMPUS', 'ዩኒፊክስ ግቢ', 'UNIFIX YUUNIVERSITIYA');
  String get signInTitle =>
      _t('Sign in to UniFix', 'ወደ UniFix ይግቡ', 'UniFix giddo gela');
  String get signInSubtitle => _t(
    'Report a campus issue and follow every step until it is fixed.',
    'የግቢ ችግሮችን ሪፖርት ያድርጉና እስኪስተካከል ድረስ እያንዳንዱን እርምጃ ይከታተሉ።',
    'Yuuniversitiyaa metuwaa erissada giigana gakkanaashin kaalla.',
  );
  String get universityEmail =>
      _t('University email', 'የዩኒቨርሲቲ ኢሜይል', 'Yuuniversitiyaa imeeliya');
  String get emailLabel => _t('Email', 'ኢሜይል', 'Imeeliya');
  String get emailHint => 'you@university.edu.et';
  String get enterEmail =>
      _t('Enter your email address.', 'ኢሜይልዎን ያስገቡ።', 'Ne imeeliya xaafa.');
  String get enterValidEmail => _t(
    'Enter a valid email address.',
    'ትክክለኛ የኢሜይል አድራሻ ያስገቡ።',
    'Tumu imeeliya xaafa.',
  );
  String get passwordLabel => _t('Password', 'የይለፍ ቃል', 'Xuura qaalaa');
  String get showPassword =>
      _t('Show password', 'የይለፍ ቃል አሳይ', 'Xuura qaalaa bessa');
  String get hidePassword =>
      _t('Hide password', 'የይለፍ ቃል ደብቅ', 'Xuura qaalaa qotta');
  String get enterPassword =>
      _t('Enter your password.', 'የይለፍ ቃልዎን ያስገቡ።', 'Ne xuura qaalaa xaafa.');
  String get forgotPassword =>
      _t('Forgot password?', 'የይለፍ ቃል ረስተዋል?', 'Xuura qaalaa dogadii?');
  String get signInButton => _t('Sign in', 'ግባ', 'Gela');
  String get createAccount =>
      _t('Create account', 'መለያ ይፍጠሩ', 'Akkawunttiya medhdha');
  String get signInHelpFooter => _t(
    'Sign in with your university ID or email. Contact the maintenance office if you cannot sign in.',
    'በዩኒቨርሲቲ መለያዎ ወይም ኢሜይል ይግቡ። መግባት ካልቻሉ የጥገና ቢሮን ያነጋግሩ።',
    'Ne yuuniversitiyaa ID-yan woy imeeliyan gela. Gelana danddayana xayikko giigisso biiruwa oycha.',
  );
  String get wrongCredentials => _t(
    'University ID, email or password is incorrect.',
    'የዩኒቨርሲቲ መለያ፣ ኢሜይል ወይም የይለፍ ቃል ትክክል አይደለም።',
    'Yuuniversitiyaa ID-y, imeeley woy xuura qaalay bala.',
  );
  String get accountLocked => _t(
    'This account is locked. Contact the maintenance office.',
    'ይህ መለያ ተቆልፏል። የጥገና ቢሮን ያነጋግሩ።',
    'Ha akkawunttey gorddettiis. Giigisso biiruwa oycha.',
  );
  String get tooManyAttemptsWait => _t(
    'Too many attempts. Please wait a few minutes and try again.',
    'ብዙ ተደጋጋሚ ሙከራዎች ተደርገዋል። እባክዎ ጥቂት ደቂቃዎች ጠብቀው እንደገና ይሞክሩ።',
    'Daro toho maaladasa. Guutta daqiiqaata naagada zaarettada mala.',
  );

  // Sign-in by university membership number
  String get universityIdOrEmail => _t(
    'University ID or email',
    'የዩኒቨርሲቲ መለያ ወይም ኢሜይል',
    'Yuuniversitiyaa ID woy imeeliya',
  );
  String get identifierHint =>
      _t(
        'UGR-WSU-0001 or you@university.edu.et',
        'UGR-WSU-0001 ወይም you@university.edu.et',
        'UGR-WSU-0001 woy you@university.edu.et',
      );
  String get enterIdentifier => _t(
    'Enter your university ID or email address.',
    'የዩኒቨርሲቲ መለያዎን ወይም ኢሜይልዎን ያስገቡ።',
    'Ne yuuniversitiyaa ID woy imeeliya xaafa.',
  );
  String get accountPendingApproval => _t(
    'Your request was sent to the maintenance office. You can sign in once it is approved.',
    "ጥያቄዎ ወደ ጥገና ቢሮ ተልኳል። ከተፈቀደ በኋላ መግባት ይችላሉ።",
    'Ne oychay giigisso biiruwa gakkiis. Biiroy ee giidoogaappe guyyiyan gelana danddayaasa.',
  );
  String get accountRejected => _t(
    'This sign-up request was declined. Contact the maintenance office for help.',
    'ይህ የመመዝገቢያ ጥያቄ ተካስቷል። ለአገልግሎት የጥገና ቢሮን ያነጋግሩ。',
    'Ne akkawunttiyaa oychay ekettibeenna. Maaduwa demmanaawu giigisso biiruwa oycha.',
  );

  // Self-service sign-up
  String get signUpTitle => _t(
    'Create your account',
    'መለያዎን ይፍጠሩ',
    'Ne akkawunttiya medhdha',
  );
  String get signUpSubtitle => _t(
    'Students and teachers join with their university ID. Community members use the join code.',
    'ተማሪዎችና መምህራን በዩኒቨርሲቲ መለያቸው ይገባሉ። የማህበረሰብ አባላት በየግባ ኮዱ ይገባሉ።',
    'Tamaaratinne astamaarati ba yuuniversitiyaa ID-yan geliyoosona. Heeraa asay geliya koodiyan gelees.',
  );
  String get signUpRoleLegend => _t('I am a', 'እኔ እየሆኩት', 'Ne giddiyoogaa doora');
  String get roleStudent => _t('Student', 'ተማሪ', 'Tamaariya');
  String get roleTeacher => _t('Teacher', 'መምህር', 'Astamaariya');
  String get roleCommunity => _t(
    'Community member',
    'የማህበረሰብ አባል',
    'Heeraa asaa',
  );
  String get enterFullName => _t(
    'Enter your full name.',
    'ሙሉ ስምዎን ያስገቡ።',
    'Ne kumetta sunttaa xaafa.',
  );
  String get fullNameLabel => _t('Full name', 'ሙሉ ስም', 'Kumetta sunttaa');
  String get studentIdFormat => _t(
    'Students use a university ID that starts with UGR-.',
    'ተማሪዎች በ UGR- የሚጀምሩ ዩኒቨርሲቲ መለያ ይጠቀማሉ።',
    'Tamaariyaa ID-y UGR- giidi doommees.',
  );
  String get teacherIdFormat => _t(
    'Teachers use a university ID that starts with TEA-.',
    'መምህራን በ TEA- የሚጀምሩ ዩኒቨርሲቲ መለያ ይጠቀማሉ።',
    'Astamaariyaa ID-y TEA- giidi doommees.',
  );
  String get universityIdLabel => _t(
    'University ID',
    'የዩኒቨርሲቲ መለያ',
    'Yuuniversitiyaa ID',
  );
  String get universityIdHint => _t(
    'From your student or staff card, for example UGR-WSU-0001.',
    'ከተማሪ ወይም ሠራተኛ ካርድዎ፣ ለምሳሌ UGR-WSU-0001።',
    'Ne tamaariyaa woy oosanchaa kaardiyappe xaafa. Leemisuwawu UGR-WSU-0001.',
  );
  String get enterUniversityId => _t(
    'Enter your university ID.',
    'የዩኒቨርሲቲ መለያዎን ያስገቡ።',
    'Ne yuuniversitiyaa ID xaafa.',
  );
  String get universityCodeLabel => _t(
    'University code',
    'የዩኒቨርሲቲ ኮድ',
    'Yuuniversitiyaa koodiya',
  );
  String get universityCodeHint =>
      _t('For example WSU.', 'ለምሳሌ WSU።', 'Leemisuwawu WSU.');
  String get enterUniversityCode => _t(
    'Enter your university code.',
    'የዩኒቨርሲቲ ኮድዎን ያስገቡ።',
    'Ne yuuniversitiyaa koodiya xaafa.',
  );
  String get joinCodeLabel => _t('Join code', 'የግባ ኮድ', 'Geliya koodiya');
  String get joinCodeHint => _t(
    'Ask the maintenance office for the current code.',
    'የአሁኑን ኮድ ከጥገና ቢሮ ይጠይቁ።',
    'Ha\'i go\'ettiyo koodiya giigisso biiruwa oycha.',
  );
  String get enterJoinCode => _t(
    'Enter the join code.',
    'የግባ ኮዱን ያስገቡ።',
    'Geliya koodiya xaafa.',
  );
  String get signUpButton => _t(
    'Request account',
    'መለያ ይጠይቁ',
    'Akkawunttiya oycha',
  );
  String get signUpPendingTitle => _t(
    'Request sent',
    'ጥያቄ ተልኳል',
    'Oychay yeddettiis',
  );
  String get signUpPendingBody => _t(
    'The maintenance office must approve your request before you can sign in. Check back after a short while.',
    'መግባት ከመቻልዎ በፊት ጥያቄዎ በጥገና ቢሮ መፈቀድ አለበት። ትንሽ ጊዜ ቆይተው ይመልሱ።',
    'Giigisso biiroy ne oychawu ee giidoogaappe guyyiyan gelana danddayaasa. Guutta wodiya naagada zaarettada xeella.',
  );
  String get signUpHelpFooter => _t(
    'Your account stays inactive until an administrator approves it.',
    'መለያዎ እስኪፈቀድ ንቁ አይደለም።',
    'Haariyaagee ee gaana gakkanaashin ne akkawunttiyan gelana danddayakka.',
  );
  String get chooseMemberRole => _t(
    'Choose Student, Teacher or Community member.',
    'ተማሪ፣ መምህር ወይም የማህበረሰብ አባል ይምረጡ።',
    'Tamaariya, astamaariya woy heeraa asaa doora.',
  );
  String get signUpClosed => _t(
    'Community sign-up is not open at this university. Ask the maintenance office for an account.',
    'በዚህ ዩኒቨርሲቲ የማህበረሰብ መመዝገቢያ ክፍት አይደለም። ለመለያ ከጥገና ቢሮ ይጠይቁ።',
    'Ha yuuniversitiyan heeraa asawu mazgabettiyo ogey dooyettibeenna. Giigisso biiruwa akkawunttiya oycha.',
  );
  String get invalidJoinCode => _t(
    'That join code is not correct. Ask the maintenance office for the current code.',
    'የግባ ኮዱ ትክክል አይደለም። የአሁኑን ኮድ ከጥገና ቢሮ ይጠይቁ።',
    'Geliya koodey bala. Ha\'i go\'ettiyo koodiya giigisso biiruwa oycha.',
  );
  String get emailTaken => _t(
    'An account with this email already exists. Sign in instead.',
    'በዚህ ኢሜይል መለያ አስቀድሞ አለ። ይልቁን ይግቡ።',
    'Ha imeeliyan kasetidi medhettida akkawunttey de\'ees. He akkawunttiyan gela.',
  );
  String get universityIdTaken => _t(
    'That university ID already has an account. Sign in instead.',
    'ያን ዩኒቨርሲቲ መለያ አስቀድሞ መለያ አለው። ይልቁን ይግቡ።',
    'Ha yuuniversitiyaa ID-yan kasetidi medhettida akkawunttey de\'ees. He akkawunttiyan gela.',
  );

  // Password validation & reset / change
  String get passwordMinChars => _t(
    'Use at least 9 characters.',
    'ቢያንስ 9 ቁምፊዎችን ይጠቀሙ።',
    'Ubbafe guuxxishin 9 malaatata go\'etta.',
  );
  String get passwordNeedUpper => _t(
    'Add an uppercase letter.',
    'አንድ ትልቅ የእንግሊዝኛ ፊደል ያክሉ።',
    'Issi gita pitaliya gujja.',
  );
  String get passwordNeedLower => _t(
    'Add a lowercase letter.',
    'አንድ ትንሽ የእንግሊዝኛ ፊደል ያክሉ።',
    'Issi guutta pitaliya gujja.',
  );
  String get passwordNeedDigit =>
      _t('Add a digit.', 'አንድ ቁጥር ያክሉ።', 'Issi payduwa gujja.');
  String get resetPasswordTitle =>
      _t('Reset password', 'የይለፍ ቃል ዳግም አስጀምር', 'Xuura qaalaa oorattissa');
  String get forgotPasswordHeading => _t(
    'Forgot your password?',
    'የይለፍ ቃልዎን ረስተዋል?',
    'Ne xuura qaalaa dogadii?',
  );
  String get forgotPasswordSubtitle => _t(
    'Enter your account email and we will send a one-time reset link.',
    'የመለያዎን ኢሜይል ያስገቡና ለአንድ ጊዜ የሚያገለግል የዳግም ማስጀመሪያ ሊንክ እንልክልዎታለን።',
    'Ne akkawunttiyaa imeeliya xaafa. Xuura qaalaa oorattissanaawu issitoo go\'ettiyo gathaa neeyyo yeddana.',
  );
  String get devResetTokenNote => _t(
    'Development mode: no email provider is configured, so the reset token is shown below. It expires in 60 minutes.',
    'የልማት ሁኔታ፡ የኢሜይል አገልግሎት ስላልተዋቀረ የዳግም ማስጀመሪያ ኮዱ ከታች ታይቷል። ከ60 ደቂቃ በኋላ ያበቃል።',
    'Dichaa hanotaa: imeeliya oosanchay baynna gishshawu oorattisso tookiney garssan beettees. 60 daqiiqaappe guyyiyan wuriis.',
  );
  String get continueLabel => _t('Continue', 'ቀጥል', 'Kaallada ba');
  String get universityCodeOptional => _t(
    'University code (optional)',
    'የዩኒቨርሲቲ ኮድ (አማራጭ)',
    'Yuuniversitiyaa koodiya (dooro)',
  );
  String get sendResetLink =>
      _t('Send reset link', 'የዳግም ማስጀመሪያ ሊንክ ላክ', 'Oorattisso gathaa yedda');
  String get backToSignIn =>
      _t('Back to sign in', 'ወደ መግቢያ ተመለስ', 'Geliyaasoo simma');
  String get couldNotSendResetLink => _t(
    'Could not send the reset link. Try again.',
    'የዳግም ማስጀመሪያ ሊንኩን መላክ አልተቻለም። እንደገና ይሞክሩ።',
    'Oorattisso gathaa yeddana danddayibeenna. Zaaretta mala.',
  );
  String get chooseNewPasswordTitle => _t(
    'Choose a new password',
    'አዲስ የይለፍ ቃል ይምረጡ',
    'Ooratta xuura qaalaa doora',
  );
  String get passwordRequirementsHelp => _t(
    'Use at least 9 characters with upper and lower case letters and a digit.',
    'ቢያንስ 9 ቁምፊዎችን ከትልቅና ትንሽ ፊደላት እንዲሁም ከቁጥር ጋር ይጠቀሙ።',
    'Ubbafe guuxxishin 9 malaatata gita pitaliyaa, guutta pitaliyaanne payduwaara go\'etta.',
  );
  String get resetTokenLabel =>
      _t('Reset token', 'የዳግም ማስጀመሪያ ኮድ', 'Oorattisso tookiniya');
  String get enterResetToken => _t(
    'Enter the token from your reset link.',
    'ከዳግም ማስጀመሪያ ሊንክዎ የተሰጠውን ኮድ ያስገቡ።',
    'Ne oorattisso gathaappe ekkido tookiniya xaafa.',
  );
  String get newPasswordLabel =>
      _t('New password', 'አዲስ የይለፍ ቃል', 'Ooratta xuura qaalaa');
  String get confirmPasswordLabel =>
      _t('Confirm password', 'የይለፍ ቃል አረጋግጥ', 'Xuura qaalaa mintta');
  String get passwordsDoNotMatch => _t(
    'The passwords do not match.',
    'የይለፍ ቃሎቹ አይመሳሰሉም።',
    'Xuura qaalati issi mala gidokkona.',
  );
  String get setNewPassword =>
      _t('Set new password', 'አዲስ የይለፍ ቃል አዘጋጅ', 'Ooratta xuura qaalaa wotta');
  String get couldNotResetPassword => _t(
    'Could not reset the password. Try again.',
    'የይለፍ ቃሉን ዳግም ማስጀመር አልተቻለም። እንደገና ይሞክሩ።',
    'Xuura qaalaa oorattissana danddayibeenna. Zaaretta mala.',
  );
  String get changePasswordTitle =>
      _t('Change password', 'የይለፍ ቃል ቀይር', 'Xuura qaalaa laamma');
  String get changePasswordNotice => _t(
    'You will be signed out of every device after the change.',
    'ከቀየሩ በኋላ ከሁሉም መሣሪያዎች ይወጣሉ።',
    'Laammi simmin ubbafaa miishshatuppe kiyana.',
  );
  String get passwordChanged =>
      _t('Password changed.', 'የይለፍ ቃል ተቀይሯል።', 'Xuura qaalay laamettiis.');
  String get currentPasswordLabel =>
      _t('Current password', 'የአሁኑ የይለፍ ቃል', 'Ha\'i de\'iya xuura qaalaa');
  String get enterCurrentPassword => _t(
    'Enter your current password.',
    'የአሁኑን የይለፍ ቃልዎን ያስገቡ።',
    'Ne ha\'i xuura qaalaa xaafa.',
  );
  String get couldNotChangePassword => _t(
    'Could not change the password. Try again.',
    'የይለፍ ቃሉን መቀየር አልተቻለም። እንደገና ይሞክሩ።',
    'Xuura qaalaa laammana danddayibeenna. Zaaretta mala.',
  );

  // --- Home Screen ---
  String homeEyebrow(String universityCode) => universityCode.isEmpty
      ? _t('UNIFIX CAMPUS', 'ዩኒፊክስ ግቢ', 'UNIFIX YUUNIVERSITIYA')
      : 'UNIFIX · $universityCode';

  String greetingForHour(int hour) {
    if (hour < 12) return _t('Good morning', 'እንደምን አደሩ', 'Lo\'o wontto');
    if (hour < 17) return _t('Good afternoon', 'እንደምን ዋሉ', 'Lo\'o gallas');
    return _t('Good evening', 'እንደምን አመሹ', 'Lo\'o qamma');
  }

  String homeGreeting(int hour, String? firstName) {
    final String fallbackName = _t('there', 'ወዳጄ', 'laggiyaaw');
    return '${greetingForHour(hour)}, ${firstName ?? fallbackName}';
  }

  String get homeSubtitle => _t(
    'Report a campus issue or track active repairs.',
    'የግቢ ችግሮችን ሪፖርት ያድርጉ ወይም በሂደት ላይ ያሉ ጥገናዎችን ይከታተሉ።',
    'Yuuniversitiyaa metuwaa erissa woy giigisso oosota kaalla.',
  );
  String get openProfileA11y =>
      _t('Open profile', 'መገለጫ ክፈት', 'Ta naqaashaa dooya');
  String get offlineBannerHome => _t(
    'You are offline. Showing the details saved on this device.',
    'ከኢንተርኔት ጋር አልተገናኙም። በዚህ መሣሪያ ላይ የተቀመጠው መረጃ ታይቷል።',
    'Intterneetey baawa. Ha miishshan minjjido naqaashay beettees.',
  );
  String get homeScanEyebrow =>
      _t('Fastest way to report', 'ፈጣኑ የሪፖርት መንገድ', 'Eesuwan erissiyo ogiya');
  String get homeScanTitle => _t(
    'Scan room QR code',
    'የክፍል QR ኮድ ስካን ያድርጉ',
    'Kifiiliyaa QR koodiya iskaane ootta',
  );
  String get homeScanSubtitle => _t(
    'Point your camera at the door label to auto-fill the room.',
    'ክፍሉን በራስ-ሰር ለመሙላት ካሜራዎን በበሩ ላይ ባለው ምልክት ላይ ያድርጉ።',
    'Kifiiliyaa barkka kunttanawu kaameraa penggiyaa malaataa bolla wotta.',
  );
  String get homeManualTitle => _t(
    'Report without QR code',
    'ያለ QR ኮድ ሪፖርት ያድርጉ',
    'QR koodiya baynnan erissa',
  );
  String get homeManualSubtitle => _t(
    'Select a building and room manually',
    'ሕንፃና ክፍልን በእጅ ይምረጡ',
    'Keettaanne kifiiliyaa kushiyan doora',
  );
  String get homeOverview => _t('Overview', 'አጠቃላይ እይታ', 'Ubba xeellaa');
  String get homeRecentActivity =>
      _t('Recent activity', 'የቅርብ ጊዜ እንቅስቃሴ', 'Mata wode oosota');
  String get viewAll => _t('View all', 'ሁሉንም ይመልከቱ', 'Ubbaa be\'a');
  String get isYourProblemSolved =>
      _t('Is your problem solved?', 'ችግርዎ ተፈትቷል?', 'Ne metoy giigidee?');
  String pendingFeedbackPrompt(int count) => count == 1
      ? _t(
          'One approved fix is waiting for your rating.',
          'የጸደቀ አንድ ጥገና የእርስዎን ደረጃ ይጠብቃል።',
          'Issi tuma giido giigisoy ne qofaa naagees.',
        )
      : _t(
          '$count approved fixes are waiting for your rating.',
          '$count የጸደቁ ጥገናዎች የእርስዎን ደረጃ ይጠብቃሉ።',
          '$count tuma giido giigisoti ne qofaa naagoosona.',
        );
  String get openReportsStat =>
      _t('Open reports', 'ክፍት ሪፖርቶች', 'Dooyettida erissota');
  String get activeWithMaintenance => _t(
    'Active with maintenance',
    'በጥገና ክፍል በሂደት ላይ',
    'Giigisso biiruwan oosuwan de\'iya',
  );
  String get resolvedLabel => _t('Resolved', 'ተፈቷል', 'Giigiis');
  String get totalLabel => _t('Total', 'ጠቅላላ', 'Muleera');
  String get noReportsYetTitle => _t(
    'No reports yet',
    'እስካሁን ሪፖርት የለም',
    'Ha\'i gakkanaashin erissoy baawa',
  );
  String get noReportsYetHomeMsg => _t(
    'Scan the QR code on a room or building label to report your first problem.',
    'የመጀመሪያ ችግርዎን ሪፖርት ለማድረግ በክፍል ወይም በሕንፃ ምልክት ላይ ያለውን QR ኮድ ስካን ያድርጉ።',
    'Ne koyro metuwaa erissanawu kifiiliyaa woy keettaa QR koodiya iskaane ootta.',
  );
  String alertsBellA11y(int unread) => unread > 0
      ? _t(
          'Alerts, $unread unread',
          'ማሳወቂያዎች፣ $unread ያልተነበቡ',
          'Erissuwa, $unread nabbabettibeennaageeta',
        )
      : _t('Alerts', 'ማሳወቂያዎች', 'Erissuwa');

  // --- Profile Screen ---
  String get profileTitle => _t('Profile', 'መገለጫ', 'Ta naqaashaa');
  String get notSignedIn => _t('Not signed in.', 'አልገቡም።', 'Gelibookkita.');
  String get offlineBannerProfile => _t(
    'You are offline. Your saved profile is shown below.',
    'ከኢንተርኔት ጋር አልተገናኙም። የተቀመጠው መገለጫዎ ከታች ታይቷል።',
    'Intterneetey baawa. Minjjido ne naqaashay garssan beettees.',
  );
  String get appearanceTitle => _t('Appearance', 'ገጽታ', 'Beettiyo hanotaa');
  String get themeAuto => _t('Auto', 'ራስ-ሰር', 'Barkka');
  String get themeLight => _t('Light', 'ብሩህ', 'Poo\'o');
  String get themeDark => _t('Dark', 'ጨለማ', 'Xuma');
  String themeOptionA11y(String label) =>
      _t('$label theme', '$label ገጽታ', '$label hanotaa');
  String get universityTitle => _t('University', 'ዩኒቨርሲቲ', 'Yuuniversitiya');
  String get codeLabel => _t('Code', 'ኮድ', 'Koodiya');
  String get roleLabel => _t('Role', 'ሚና', 'Ne giddiyoogaa');
  String get defaultRoleStudent => roleStudent;
  String get securityAccountTitle =>
      _t('Security & account', 'ደህንነት እና መለያ', 'Naaguwaanne akkawunttiya');
  String get signOut => _t('Sign out', 'ውጣ', 'Kiya');
  String get signOutConfirmTitle =>
      _t('Sign out?', 'መውጣት ይፈልጋሉ?', 'Kiyana koyayii?');
  String get signOutConfirmMessage => _t(
    'You will need your email and password to sign in again.',
    'እንደገና ለመግባት ኢሜይልዎ እና የይለፍ ቃልዎ ያስፈልጋል።',
    'Zaarettada gelanawu ne imeeliyanne xuura qaalaa koshshees.',
  );
  String get appVersionFooter => 'UniFix 1.1.0';

  // --- Alerts Screen ---
  String get alertsTitle => _t('Alerts', 'ማሳወቂያዎች', 'Erissuwa');
  String get markAllRead =>
      _t('Mark all read', 'ሁሉንም እንደተነበበ ምልክት አድርግ', 'Ubbaa nabbabettida ga');
  String get noAlertsTitle => _t(
    'No alerts yet',
    'እስካሁን ማሳወቂያ የለም',
    'Ha\'i gakkanaashin erissoy baawa',
  );
  String get noAlertsMessage => _t(
    'Updates about your reports (assignments, resolutions, and reopens) will appear here.',
    'ስለ ሪፖርቶችዎ ወቅታዊ መረጃዎች (ምደባ፣ መፍትሔ እና ዳግም መከፈት) እዚህ ይታያሉ።',
    'Ne erissotu naqaashay (imettiyoogaa, giigiyoogaanne zaaretti dooyettiyoogaa) hawaan beettees.',
  );
  String unreadAlertCount(int unread) => unread == 1
      ? _t(
          '$unread unread alert',
          '$unread ያልተነበበ ማሳወቂያ',
          '$unread nabbabettibeenna erissuwa',
        )
      : _t(
          '$unread unread alerts',
          '$unread ያልተነበቡ ማሳወቂያዎች',
          '$unread nabbabettibeenna erissota',
        );
  String get loadMore => _t('Load more', 'ተጨማሪ ጫን', 'Gujjada eha');
  String notificationA11y(bool unread, String title, String body) => unread
      ? '${_t('Unread.', 'ያልተነበበ።', 'Nabbabettibeenna.')} $title. $body'
      : '$title. $body';
  String timeAgo(DateTime createdAt) {
    final Duration age = DateTime.now().difference(createdAt);
    if (age.inMinutes < 1) return _t('Just now', 'አሁን', 'Ha\'i');
    if (age.inMinutes < 60) {
      return _t(
        '${age.inMinutes}m ago',
        'ከ${age.inMinutes} ደቂቃ በፊት',
        '${age.inMinutes}d kase',
      );
    }
    if (age.inHours < 24) {
      return _t(
        '${age.inHours}h ago',
        'ከ${age.inHours} ሰዓት በፊት',
        '${age.inHours}s kase',
      );
    }
    if (age.inDays < 7) {
      return _t(
        '${age.inDays}d ago',
        'ከ${age.inDays} ቀን በፊት',
        '${age.inDays}g kase',
      );
    }
    return '${createdAt.day}/${createdAt.month}/${createdAt.year}';
  }

  // --- Scan Screen ---
  String get scanTitle =>
      _t('Scan QR code', 'የQR ኮድ ስካን', 'QR koodiya iskaane ootta');
  String get scanCouldNotCheckCode => _t(
    'Could not check the code',
    'ኮዱን ማረጋገጥ አልተቻለም',
    'Koodiya xeellana danddayibeenna',
  );
  String get scanOfflineMsg => _t(
    'Connect to the internet and try again, or enter the code manually.',
    'ከኢንተርኔት ጋር ይገናኙና እንደገና ይሞክሩ፣ ወይም ኮዱን በእጅ ያስገቡ።',
    'Intterneetiyaa gattada zaaretta mala, woy koodiya kushiyan gela.',
  );
  String get tooManyAttemptsTitle =>
      _t('Too many attempts', 'ብዙ ሙከራዎች', 'Daro malati');
  String get scanRateLimitedMsg => _t(
    'Wait a minute before scanning again, or enter the code manually.',
    'እንደገና ስካን ከማድረግዎ በፊት አንድ ደቂቃ ይጠብቁ ወይም ኮዱን በእጅ ያስገቡ።',
    'Zaarettada iskaane oottanaappe kase issi daqiiqaa naaga woy koodiya kushiyan gela.',
  );
  String get codeReplacedTitle =>
      _t('This code has been replaced', 'ይህ ኮድ ተተክቷል', 'Ha koodey laamettiis');
  String get codeReplacedMsg => _t(
    'The label on the door has changed. Scan the new label, or ask the maintenance office for help.',
    'በበሩ ላይ ያለው ምልክት ተቀይሯል። አዲሱን ምልክት ስካን ያድርጉ ወይም የጥገና ቢሮን እርዳታ ይጠይቁ።',
    'Penggiyaa malaatay laamettiis. Ooratta malaataa iskaane ootta woy giigisso biiruwa maaduwa oycha.',
  );
  String get codeNotRecognisedTitle =>
      _t('Code not recognised', 'ኮዱ አልታወቀም', 'Koodey erettibeenna');
  String get scanCodeNotFoundMsg => _t(
    'Check the code printed under the QR and try again.',
    'ከQR ኮዱ ስር የታተመውን ኮድ ያረጋግጡና እንደገና ይሞክሩ።',
    'QR garssan attamettida koodiya xeellada zaaretta mala.',
  );
  String get roomNotAvailableTitle =>
      _t('Room not available', 'ክፍሉ አይገኝም', 'Kifiiley ha\'i baawa');
  String get roomNotAvailableScanMsg => _t(
    'This room is not accepting reports right now. Ask the maintenance office for help.',
    'ይህ ክፍል በአሁኑ ጊዜ ሪፖርቶችን እየተቀበለ አይደለም። የጥገና ቢሮን እርዳታ ይጠይቁ።',
    'Ha kifiiley ha\'i erissota ekkenna. Giigisso biiruwa maaduwa oycha.',
  );
  String get torchUnavailable => _t(
    'The torch is not available on this camera.',
    'በዚህ ካሜራ ላይ ፍላሽ አይሠራም።',
    'Ha kaameraa bolli poo\'oy baawa.',
  );
  String get enterFacilityCodeTitle =>
      _t('Enter facility code', 'የቦታ ኮድ ያስገቡ', 'Sohuwaa koodiya xaafa');
  String get webScanFallbackDesc => _t(
    'Camera scanning is not available in the browser. Type the short code printed under the QR label on the door.',
    'በብራውዘር ውስጥ በካሜራ ስካን ማድረግ አይቻልም። በበሩ ላይ ከQR ምልክቱ ስር የታተመውን አጭር ኮድ ይጻፉ።',
    'Braawzera giddon kaameran iskaane oottanawu danddayettenna. Penggiyaa QR garssan de\'iya qantta koodiya xaafa.',
  );
  String get facilityCodeLabel =>
      _t('Facility code', 'የቦታ ኮድ', 'Sohuwaa koodiya');
  String get facilityCodeHint => _t(
    'For example UF-B204-X7K92',
    'ለምሳሌ UF-B204-X7K92',
    'Leemisuwawu UF-B204-X7K92',
  );
  String get enterCodeFromLabel => _t(
    'Enter the code from the label.',
    'በምልክቱ ላይ ያለውን ኮድ ያስገቡ።',
    'Malaataa bolla de\'iya koodiya xaafa.',
  );
  String get findFacility => _t('Find facility', 'ቦታውን ፈልግ', 'Sohuwaa koya');
  String get cameraUnavailableTitle =>
      _t('Camera unavailable', 'ካሜራ አይገኝም', 'Kaameray baawa');
  String get cameraUnavailableMsg => _t(
    'The camera could not be started on this device. Enter the code manually instead.',
    'በዚህ መሣሪያ ላይ ካሜራውን ማስነሳት አልተቻለም። በምትኩ ኮዱን በእጅ ያስገቡ።',
    'Ha miishshan kaameraa dooyana danddayibeenna. A gishshawu koodiya kushiyan gela.',
  );
  String get alignQrFrame => _t(
    'Align the QR label inside the frame',
    'የQR ምልክቱን በሳጥኑ ውስጥ ያስተካክሉ',
    'QR malaataa saaxiniyaa giddon giigissa',
  );
  String get turnTorchOff => _t('Turn torch off', 'ፍላሽ አጥፋ', 'Poo\'uwa toissa');
  String get turnTorchOn => _t('Turn torch on', 'ፍላሽ አብራ', 'Poo\'uwa oitta');
  String get checkingCode => _t(
    'Checking code...',
    'ኮዱ በመረጋገጥ ላይ...',
    'Koodiya xeelliiddi de\'ees...',
  );
  String get scanManualPrompt => _t(
    'Cannot scan the label? Enter the short code printed under the QR.',
    'ምልክቱን ስካን ማድረግ አልቻሉም? ከQR ስር የታተመውን አጭር ኮድ ያስገቡ።',
    'Malaataa iskaane oottana danddayibeykkii? QR garssan attamettida qantta koodiya gela.',
  );
  String get enterCodeManually =>
      _t('Enter code manually', 'ኮዱን በእጅ ያስገቡ', 'Koodiya kushiyan xaafa');
  String get scanAgain =>
      _t('Scan again', 'እንደገና ስካን አድርግ', 'Zaaretta iskaane ootta');
  String get cameraBlockedTitle => _t(
    'Camera access is blocked',
    'የካሜራ ፈቃድ ተዘግቷል',
    'Kaameraa eeshshay gorddettiis',
  );
  String get cameraBlockedMsg => _t(
    'Allow camera access for UniFix in your phone settings, then try again. You can also enter the code from the label.',
    'በስልክዎ ቅንብር ውስጥ ለUniFix የካሜራ ፈቃድ ይስጡና እንደገና ይሞክሩ። በምልክቱ ላይ ያለውን ኮድ በእጅ ማስገባትም ይችላሉ።',
    'Ne silkkiyaa giigissuwan UniFix-w kaameraa eeshshaa immada zaaretta mala. Malaataa bolla de\'iya koodiyakka gelana danddayaasa.',
  );
  String get enterCodePrintedUnderQr => _t(
    'Enter the code printed under the QR.',
    'ከQR ስር የታተመውን ኮድ ያስገቡ።',
    'QR garssan attamettida koodiya xaafa.',
  );
  String get manualCodeSubtitle => _t(
    'The short code is printed under the QR code on the label.',
    'አጭሩ ኮድ በምልክቱ ላይ ከQR ኮዱ ስር ታትሟል።',
    'Qantta koodey malaataa bolla QR garssan attamettiis.',
  );

  // --- Facility Screen ---
  String get confirmLocationTitle =>
      _t('Confirm location', 'ቦታውን ያረጋግጡ', 'Sohuwaa mintta');
  String get verifiedRoomLabel => _t(
    'Verified room label',
    'የተረጋገጠ የክፍል ምልክት',
    'Tuma giida kifiiliyaa malaata',
  );
  String facilitySubtitleWithFloor(String type, String floor) =>
      _t('$type · Floor $floor', '$type · ፎቅ $floor', '$type · Pooqiya $floor');
  String get buildingLabel => _t('Building', 'ሕንፃ', 'Keettaa');
  String get reportProblemHere => _t(
    'Report a problem here',
    'እዚህ ቦታ ችግር ሪፖርት ያድርጉ',
    'Hawaan metuwaa erissa',
  );
  String get facilityActionHint => _t(
    'Choose a category, describe what is wrong, and attach up to 5 photos.',
    'ምድብ ይምረጡ፣ ችግሩን ይግለጹ እና እስከ 5 ፎቶዎችን ያያይዙ።',
    'Qommuwa doora, metuwaa qonccissa, qassi 5 misileta gakkanaashin gatta.',
  );
  String get commonProblemsHere =>
      _t('Common problems here', 'እዚህ የተለመዱ ችግሮች', 'Hawaan meeze metota');
  String get facilityCodeInvalidMsg => _t(
    'This code is not valid. Scan the QR label on the door again.',
    'ይህ ኮድ ትክክል አይደለም። በበሩ ላይ ያለውን QR ምልክት እንደገና ስካን ያድርጉ።',
    'Ha koodey tumu gidenna. Penggiyaa QR malaataa zaaretta iskaane ootta.',
  );
  String get roomNotAcceptingReportsMsg => _t(
    'This room is not accepting reports right now.',
    'ይህ ክፍል በአሁኑ ጊዜ ሪፖርቶችን እየተቀበለ አይደለም።',
    'Ha kifiiley ha\'i erissota ekkenna.',
  );
  String get facilityRateLimitMsg => _t(
    'Wait a minute before trying this code again.',
    'ይህን ኮድ እንደገና ከመሞከርዎ በፊት አንድ ደቂቃ ይጠብቁ።',
    'Ha koodiya zaaretta malanaappe kase issi daqiiqaa naaga.',
  );
  String get couldNotLoadLocation => _t(
    'Could not load this location',
    'ይህን ቦታ መጫን አልተቻለም',
    'Ha sohuwaa ehaana danddayibeenna',
  );

  // --- Reports List Screen ---
  String get myReportsTitle => _t('My reports', 'ሪፖርቶቼ', 'Ta erissota');
  String get newReportTooltip =>
      _t('New report', 'አዲስ ሪፖርት', 'Ooratta erissuwa');
  String reportCount(int total) => total == 1
      ? _t('$total report', '$total ሪፖርት', '$total erissuwa')
      : _t('$total reports', '$total ሪፖርቶች', '$total erissota');
  String reportFilterLabel(String key) => switch (key) {
    'all' => _t('All', 'ሁሉም', 'Ubbaa'),
    'open' => _t('Open', 'ክፍት', 'Dooyettida'),
    'resolved' => _t('Resolved', 'የተፈቱ', 'Giigida'),
    _ => key,
  };
  String filterA11y(String label) =>
      _t('$label filter', '$label ማጣሪያ', '$label shaakkuwa');
  String get noReportsYetReportsMsg => _t(
    'Scan a QR code on a room or building label to report your first problem.',
    'የመጀመሪያ ችግርዎን ሪፖርት ለማድረግ በክፍል ወይም በሕንፃ ምልክት ላይ ያለውን QR ኮድ ስካን ያድርጉ።',
    'Ne koyro metuwaa erissanawu kifiiliyaa woy keettaa QR koodiya iskaane ootta.',
  );
  String get noOpenReportsTitle =>
      _t('No open reports', 'ክፍት ሪፖርቶች የሉም', 'Dooyettida erissoy baawa');
  String get noOpenReportsMsg => _t(
    'Everything you reported is resolved.',
    'ሪፖርት ያደረጉት ሁሉ ተፈትቷል።',
    'Ne erissido ubbay giigiis.',
  );
  String get nothingResolvedTitle => _t(
    'Nothing resolved yet',
    'እስካሁን የተፈታ የለም',
    'Ha\'i gakkanaashin giigiday baawa',
  );
  String get nothingResolvedMsg => _t(
    'Reports appear here once the maintenance office has fixed and verified them.',
    'የጥገና ቢሮው ችግሮቹን አስተካክሎ ካረጋገጠ በኋላ ሪፖርቶች እዚህ ይታያሉ።',
    'Giigisso biiroy giigissidi tuma giidoogaappe guyyiyan erissoti hawaan beettoosona.',
  );

  // --- Report Form Screen ---
  String get draftRestored => _t(
    'Draft restored. Your photos and details are back.',
    'ረቂቁ ተመልሷል። ፎቶዎችዎ እና ዝርዝሮችዎ ተገኝተዋል።',
    'Qofay simmiis. Ne misiletinne naqaashay de\'ees.',
  );
  String maxPhotosMsg(int max) => _t(
    'You can add up to $max photos.',
    'እስከ $max ፎቶዎችን ማከል ይችላሉ።',
    '$max misileta gakkanaashin gujjana danddayaasa.',
  );
  String get takePhoto => _t('Take a photo', 'ፎቶ አንሳ', 'Misiliyaa kaassa');
  String get chooseFromGallery =>
      _t('Choose from gallery', 'ከጋለሪ ምረጥ', 'Gaaleriyappe doora');
  String get photoTooLarge10Mb => _t(
    'That photo is larger than 10 MB. Choose a smaller one.',
    'ያ ፎቶ ከ10 ሜባ ይበልጣል። ትንሽ የሆነ ይምረጡ።',
    'He misiley 10 MB-ppe aadhees. Guuttaagaa doora.',
  );
  String get couldNotAddPhoto => _t(
    'Could not add that photo. Try another one.',
    'ያንን ፎቶ ማከል አልተቻለም። ሌላ ይሞክሩ።',
    'He misiliyaa gujjana danddayibeenna. Haraa mala.',
  );
  String get reportSubmitFailed => _t(
    'The report could not be submitted. Please try again.',
    'ሪፖርቱን መላክ አልተቻለም። እባክዎ እንደገና ይሞክሩ።',
    'Erissuwa yeddana danddayibeenna. Hayyanaa zaaretta mala.',
  );
  String get reportOfflineKeepDetails => _t(
    'No connection. Your details are still here. Try again when you are back online.',
    'ግንኙነት የለም። ዝርዝሮችዎ እዚሁ አሉ። ከኢንተርኔት ጋር ሲገናኙ እንደገና ይሞክሩ።',
    'Gakkuway baawa. Ne naqaashay hawaan de\'ees. Intterneetiyaa demmiyo wode zaaretta mala.',
  );
  String get locationMismatchMsg => _t(
    'The room on this form has changed. Scan the QR code again and resubmit.',
    'በዚህ ቅጽ ላይ ያለው ክፍል ተቀይሯል። የQR ኮዱን እንደገና ስካን ያድርጉና ይላኩ።',
    'Ha foormiyan de\'iya kifiiley laamettiis. QR koodiya zaaretta iskaane oottada yedda.',
  );
  String get duplicateIdempotencyMsg => _t(
    'This report was already submitted. Check My Reports for it.',
    'ይህ ሪፖርት ቀድሞውኑ ቀርቧል። በሪፖርቶቼ ውስጥ ይመልከቱት።',
    'Ha erissoy kasetidi shiiqiis. Ta erissota giddon xeella.',
  );
  String get rateLimitReportMsg => _t(
    'Too many reports in a short time. Please wait a little and try again.',
    'በአጭር ጊዜ ውስጥ ብዙ ሪፖርቶች ተልከዋል። እባክዎ ትንሽ ጠብቀው እንደገና ይሞክሩ።',
    'Qantta wodiyan daro erissoti shiiqidosona. Hayyanaa guuttaa naagada zaaretta mala.',
  );
  String get reportSubmittedTitle =>
      _t('Report submitted', 'ሪፖርት ተልኳል', 'Erissoy shiiqiis');
  String get reportSubmittedSubtitle => _t(
    'The maintenance office has received your request.',
    'የጥገና ቢሮው ጥያቄዎን ተቀብሏል።',
    'Giigisso biiroy ne oychaa ekkiis.',
  );
  String get referenceNumberLabel =>
      _t('Reference number', 'የማጣቀሻ ቁጥር', 'Maaddiyo payduwa');
  String get partialPhotoUploadWarning => _t(
    'The report was submitted, but some photos could not be uploaded. The office can still see your description.',
    'ሪፖርቱ ተልኳል፣ ነገር ግን አንዳንድ ፎቶዎች አልተጫኑም። ቢሮው መግለጫዎን አሁንም ማየት ይችላል።',
    'Erissoy shiiqiis, shin issi issi misileti gelebeekona. Biiroy ne qonccissuwa be\'ana danddayees.',
  );
  String get trackThisReport =>
      _t('Track this report', 'ይህን ሪፖርት ተከታተል', 'Ha erissuwa kaalla');
  String get backToHome =>
      _t('Back to home', 'ወደ መነሻ ተመለስ', 'Doomettawu simma');
  String get reportProblemTitle =>
      _t('Report a problem', 'ችግር ሪፖርት ያድርጉ', 'Metuwaa erissa');
  String get locationLabel => _t('Location', 'ቦታ', 'Sohuwa');
  String get problemDetailsTitle =>
      _t('Problem details', 'የችግሩ ዝርዝር', 'Metuwaa naqaashaa');
  String get titleFieldLabel => _t('Title', 'ርዕስ', 'Huuphe qofaa');
  String get titleFieldHint => _t(
    'For example: Projector does not turn on',
    'ለምሳሌ፡ ፕሮጀክተሩ አይበራም',
    'Leemisuwawu: Proojektterey po\'enna',
  );
  String get titleMinChars => _t(
    'Enter at least 5 characters.',
    'ቢያንስ 5 ቁምፊዎችን ያስገቡ።',
    'Ubbafe guuxxishin 5 malaatata gela.',
  );
  String get categoryLabel => _t('Category', 'ምድብ', 'Qommuwa');
  String get noCategoriesAvailable => _t(
    'No categories are available for this location yet.',
    'ለዚህ ቦታ እስካሁን ምንም ምድብ አልተዘጋጀም።',
    'Ha sohuwawu ha\'i gakkanaashin qommoy baawa.',
  );
  String get chooseCategory =>
      _t('Choose a category.', 'ምድብ ይምረጡ።', 'Qommuwa doora.');
  String duplicateHintOne(String ref) => _t(
    'You already have an open report for this room and category ($ref). You can still submit a new one.',
    'ለዚህ ክፍል እና ምድብ ቀድሞውኑ ክፍት ሪፖርት አለዎት ($ref)። አሁንም አዲስ መላክ ይችላሉ።',
    'Ha kifiiliyaassinne qommuwawu kasetidi dooyettida erissoy neessi de\'ees ($ref). Ha\'ikka oorattaa yeddana danddayaasa.',
  );
  String get seeMyReportsFallback =>
      _t('see My Reports', 'ሪፖርቶቼን ይመልከቱ', 'Ta erissota xeella');
  String duplicateHintMany(int count) => _t(
    'You already have $count open reports for this room and category. You can still submit a new one.',
    'ለዚህ ክፍል እና ምድብ ቀድሞውኑ $count ክፍት ሪፖርቶች አሉዎት። አሁንም አዲስ መላክ ይችላሉ።',
    'Ha kifiiliyaassinne qommuwawu kasetidi $count dooyettida erissoti neessi de\'oosona. Ha\'ikka oorattaa yeddana danddayaasa.',
  );
  String get descriptionLabel => _t('Description', 'መግለጫ', 'Qonccissuwa');
  String get descriptionHint => _t(
    'What is wrong? Add details that help the technician.',
    'ምን ተፈጠረ? ለባለሙያው የሚረዱ ዝርዝሮችን ያክሉ።',
    'Aybi haniidee? Oosanchawu maaddiya naqaashaa gujja.',
  );
  String get descriptionMinChars => _t(
    'Describe the problem in at least 10 characters.',
    'ችግሩን ቢያንስ በ10 ቁምፊዎች ይግለጹ።',
    'Metuwaa ubbafe guuxxishin 10 malaatatan qonccissa.',
  );
  String get photosLabel => _t('Photos', 'ፎቶዎች', 'Misileta');
  String photosOptionalHelp(int max) => _t(
    'Optional. Add up to $max photos, each under 10 MB.',
    'አማራጭ። እያንዳንዳቸው ከ10 ሜባ በታች የሆኑ እስከ $max ፎቶዎችን ያክሉ።',
    'Dooro. Issi issi misiley 10 MB-ppe garssa gidida $max misileta gujja.',
  );
  String get priorityTitle => _t('Priority', 'ቅድሚያ', 'Kaseyetettaa');
  String priorityDefaultForCategory(String categoryName) => _t(
    'Default for $categoryName. Raise it if the problem is serious.',
    'ለ$categoryName መደበኛ ደረጃ። ችግሩ ከባድ ከሆነ ከፍ ያድርጉት።',
    '$categoryName meeze kaseyetettaa. Metoy wolqqaama gidikko dhoqqu ootta.',
  );
  String get priorityRaiseHint => _t(
    'Raise the priority if the problem is serious or unsafe.',
    'ችግሩ ከባድ ወይም አደገኛ ከሆነ ቅድሚያውን ከፍ ያድርጉ።',
    'Metoy wolqqaama woy yashshiyaagaa gidikko kaseyetettaa dhoqqu ootta.',
  );
  String get submittingReport => _t(
    'Submitting report...',
    'ሪፖርት በመላክ ላይ...',
    'Erissuwa yeddiiddi de\'ees...',
  );
  String uploadingPhotoProgress(int current, int total) => _t(
    'Uploading photo $current of $total...',
    'ፎቶ $current ከ$total በመጫን ላይ...',
    '$total-ppe $current misiliyaa yeddiiddi de\'ees...',
  );
  String get submittingShort =>
      _t('Submitting...', 'በመላክ ላይ...', 'Yeddiiddi de\'ees...');
  String get submitReport => _t('Submit report', 'ሪፖርት ላክ', 'Erissuwa yedda');
  String get scannedLocation =>
      _t('Scanned location', 'ስካን የተደረገ ቦታ', 'Iskaane gidida sohuwa');
  String get lockedFromQrMsg => _t(
    'Locked from QR code so it routes to the exact room.',
    'ወደ ትክክለኛው ክፍል እንዲደርስ ከQR ኮድ ተቆልፏል።',
    'Tumu kifiiliyaa gakkanaadan QR koodiyan gorddettiis.',
  );
  String get chooseProblemLocation => _t(
    'Choose where the problem is.',
    'ችግሩ ያለበትን ቦታ ይምረጡ።',
    'Metoy de\'iyo sohuwaa doora.',
  );
  String get selectBuildingHint =>
      _t('Select a building', 'ሕንፃ ይምረጡ', 'Keettaa doora');
  String get roomLabel => _t('Room', 'ክፍል', 'Kifiiliya');
  String get selectBuildingFirst =>
      _t('Select a building first', 'መጀመሪያ ሕንፃ ይምረጡ', 'Kasetada keettaa doora');
  String get selectRoomHint =>
      _t('Select a room', 'ክፍል ይምረጡ', 'Kifiiliyaa doora');
  String get noRoomsInBuilding => _t(
    'No rooms are listed for this building.',
    'ለዚህ ሕንፃ ምንም ክፍሎች አልተዘረዘሩም።',
    'Ha keettawu kifiileti xaafettibookkona.',
  );
  String get chooseRoom =>
      _t('Choose a room.', 'ክፍል ይምረጡ።', 'Kifiiliyaa doora.');
  String removePhotoA11y(int num) =>
      _t('Remove photo $num', 'ፎቶ $num አስወግድ', 'Misiliyaa $num digga');
  String addPhotoA11y(int count, int max) => _t(
    'Add photo, $count of $max added',
    'ፎቶ አክል፣ $max ውስጥ $count ታክሏል',
    'Misiliyaa gujja, $max-ppe $count gujettiis',
  );
  String countOfMax(int count, int max) =>
      _t('$count of $max', '$count ከ$max', '$max-ppe $count');

  // --- Report Detail Screen ---
  String get reportDetailsTitle =>
      _t('Report details', 'የሪፖርት ዝርዝር', 'Erissuwa naqaashaa');
  String get reportNotFoundTitle =>
      _t('Report not found', 'ሪፖርቱ አልተገኘም', 'Erissoy beettenna');
  String get reportNotFoundMsg => _t(
    'This report may have been removed, or it is not available on your account.',
    'ይህ ሪፖርት ተሰርዞ ሊሆን ይችላል ወይም በመለያዎ ላይ አይገኝም።',
    'Ha erissoy dhayennan aggenna woy ne akkawunttiyan baawa.',
  );
  String submittedAtLabel(String formattedDate) => _t(
    'Submitted $formattedDate',
    'የቀረበው $formattedDate',
    'Shiiqiday $formattedDate',
  );
  String get noDescriptionProvided => _t(
    'No description was provided.',
    'ምንም መግለጫ አልተሰጠም።',
    'Qonccissoy imettibeenna.',
  );
  String openPhotoA11y(int num) =>
      _t('Open photo $num', 'ፎቶ $num ክፈት', 'Misiliyaa $num dooya');
  String get historyTitle => _t('History', 'ታሪክ', 'Taarikiya');
  String get noUpdatesYet => _t(
    'No updates yet.',
    'እስካሁን ምንም ማሻሻያ የለም።',
    'Ha\'i gakkanaashin ooratti baawa.',
  );
  String get closePhotoTooltip =>
      _t('Close photo', 'ፎቶ ዝጋ', 'Misiliyaa gordda');
  String get thankYouFeedback => _t(
    'Thank you for your feedback.',
    'ለአስተያየትዎ እናመሰግናለን።',
    'Ne qofawu galatoos.',
  );
  String get couldNotSubmitFeedback => _t(
    'Could not submit feedback. Try again.',
    'አስተያየቱን መላክ አልተቻለም። እንደገና ይሞክሩ።',
    'Qofaa yeddana danddayibeenna. Zaaretta mala.',
  );
  String get yourFeedbackTitle =>
      _t('Your feedback', 'የእርስዎ አስተያየት', 'Ne qofaa');
  String get isTheProblemSolvedTitle =>
      _t('Is the problem solved?', 'ችግሩ ተፈትቷል?', 'Metoy giigidee?');
  String get feedbackPromptBody => _t(
    'The maintenance office approved this fix. Confirm whether it worked by rating the work and adding an optional comment.',
    'የጥገና ቢሮው ይህን ጥገና አጽድቋል። ደረጃ በመስጠት እና አማራጭ አስተያየት በማከል መስራቱን ያረጋግጡ።',
    'Giigisso biiroy ha giigisuwa tuma giis. Oosuwawu qofaanne dooro qofaa immada oottiyoogaa mintta.',
  );
  String starTooltip(int count) => count == 1
      ? _t('$count star', '$count ኮከብ', '$count xoolinttuwa')
      : _t('$count stars', '$count ኮከቦች', '$count xoolinttota');
  String get commentOptionalLabel =>
      _t('Comment (optional)', 'አስተያየት (አማራጭ)', 'Qofaa (dooro)');
  String get submitFeedback =>
      _t('Submit feedback', 'አስተያየት ላክ', 'Qofaa yedda');
  String get reopenedAfterRating => _t(
    'Reopened after rating',
    'ከደረጃ በኋላ እንደገና ተከፍቷል',
    'Qofaappe guyyiyan zaaretti dooyettiis',
  );
  String get verifiedByStudent =>
      _t('Verified by student', 'በተማሪ ተረጋግጧል', 'Tamaariyan minttettiis');
  String get reopenedByStudent => _t(
    'Reopened by student',
    'በተማሪ እንደገና ተከፍቷል',
    'Tamaariyan zaaretti dooyettiis',
  );
  String get awaitingVerification => _t(
    'Awaiting student verification',
    'የተማሪውን ማረጋገጫ በመጠበቅ ላይ',
    'Tamaariyaa minttetta naagees',
  );
  String get awaitingStudent =>
      _t('Awaiting student', 'ተማሪውን በመጠበቅ ላይ', 'Tamaariyaa naagees');
  String get studentVerificationTitle =>
      _t('Student verification', 'የተማሪ ማረጋገጫ', 'Tamaariyaa minttetta');
  String get noWrittenComment => _t(
    'No written comment was provided.',
    'በጽሑፍ የቀረበ አስተያየት የለም።',
    'Xaafettida qofay imettibeenna.',
  );
  String get studentReopenedDefault => _t(
    'The student reopened this report for review.',
    'ተማሪው ይህን ሪፖርት ለግምገማ እንደገና ከፍቶታል።',
    'Tamaarey ha erissuwa xellanawu zaarettidi dooyiis.',
  );
  String get awaitingStudentMsg => _t(
    'The maintenance office approved this fix. Waiting for the student to confirm whether the issue is solved and rate your work.',
    'የጥገና ቢሮው ይህን ጥገና አጽድቋል። ተማሪው ችግሩ መፈታቱን እንዲያረጋግጥ እና ሥራዎን እንዲገመግም እየተጠበቀ ነው።',
    'Giigisso biiroy ha giigisuwa tuma giis. Tamaarey metoy giigidoogaa minttanaassinne ne oosuwa xellanaashin naagiiddi de\'ees.',
  );
  String get tellUsStillWrong => _t(
    'Tell us what is still wrong.',
    'አሁንም ምን እንዳልተስተካከለ ይንገሩን።',
    'Ha\'ikka aybi giigibeennaakko nuussi yoota.',
  );
  String get reportReopenedSnack => _t(
    'Report reopened for review.',
    'ሪፖርቱ ለግምገማ እንደገና ተከፍቷል።',
    'Erissoy xellanawu zaaretti dooyettiis.',
  );
  String get couldNotReopenReport => _t(
    'Could not reopen the report. Try again.',
    'ሪፖርቱን እንደገና መክፈት አልተቻለም። እንደገና ይሞክሩ።',
    'Erissuwa zaaretta dooyana danddayibeenna. Zaaretta mala.',
  );
  String get stillNotFixedTitle =>
      _t('Still not fixed?', 'አሁንም አልተስተካከለም?', 'Ha\'ikka giigibeennee?');
  String get reopeningNotAvailable => _t(
    'Reopening is not available for this report.',
    'ለዚህ ሪፖርት እንደገና መክፈት አይቻልም።',
    'Ha erissuwa zaaretta dooyanawu danddayettenna.',
  );
  String get reopenWindowPassed => _t(
    'The 14-day window to reopen this report has passed. Contact the maintenance office directly.',
    'ይህን ሪፖርት እንደገና ለመክፈት የተሰጠው የ14 ቀን ጊዜ አልፏል። በቀጥታ የጥገና ቢሮን ያነጋግሩ።',
    'Ha erissuwa zaaretta dooyiyo 14 gallassa wodey aadhiis. Giigisso biiruwa oycha.',
  );
  String reopenWindowDaysLeft(int days) => days == 1
      ? _t(
          'You can reopen this report if the problem returns within $days more day.',
          'ችግሩ ከተመለሰ በ$days ቀን ውስጥ ይህን ሪፖርት እንደገና መክፈት ይችላሉ።',
          'Metoy simmikko $days gallassa giddon ha erissuwa zaaretta dooyana danddayaasa.',
        )
      : _t(
          'You can reopen this report if the problem returns within $days more days.',
          'ችግሩ ከተመለሰ በ$days ቀናት ውስጥ ይህን ሪፖርት እንደገና መክፈት ይችላሉ።',
          'Metoy simmikko $days gallassata giddon ha erissuwa zaaretta dooyana danddayaasa.',
        );
  String daysLeftChip(int days) => days <= 0
      ? _t('Last day', 'የመጨረሻ ቀን', 'Wurssetta gallassa')
      : _t('${days}d left', '$days ቀን ቀረ', '$days g atti');
  String reopenBodyDaysLeft(int days) => days <= 0
      ? _t(
          'If the problem is back, reopen this report and the office will review it again. Today is the last day to do so.',
          'ችግሩ ተመልሶ ከሆነ ይህን ሪፖርት እንደገና ይክፈቱ እና ቢሮው እንደገና ይገመግመዋል። ለማድረግ ዛሬ የመጨረሻ ቀን ነው።',
          'Metoy simmidaba gidikko ha erissuwa zaaretta dooya; biiroyka zaarettidi xellana. Hachi wurssetta gallassa.',
        )
      : days == 1
      ? _t(
          'If the problem is back, reopen this report and the office will review it again. You have $days day left to do so.',
          'ችግሩ ተመልሶ ከሆነ ይህን ሪፖርት እንደገና ይክፈቱ እና ቢሮው እንደገና ይገመግመዋል። $days ቀን ቀርቶዎታል።',
          'Metoy simmidaba gidikko ha erissuwa zaaretta dooya; biiroyka zaarettidi xellana. $days gallassay neessi atti.',
        )
      : _t(
          'If the problem is back, reopen this report and the office will review it again. You have $days days left to do so.',
          'ችግሩ ተመልሶ ከሆነ ይህን ሪፖርት እንደገና ይክፈቱ እና ቢሮው እንደገና ይገመግመዋል። $days ቀናት ቀርተውዎታል።',
          'Metoy simmidaba gidikko ha erissuwa zaaretta dooya; biiroyka zaarettidi xellana. $days gallassati neessi attidosona.',
        );
  String get whatIsStillWrongLabel => _t(
    'What is still wrong? (required)',
    'አሁንም ምንድን ነው ችግሩ? (ግዴታ)',
    'Ha\'ikka aybi giigibeennaa? (koshshees)',
  );
  String get reopenReportButton =>
      _t('Reopen report', 'ሪፖርቱን እንደገና ክፈት', 'Erissuwa zaaretta dooya');

  // --- Technician Tasks & Actions ---
  String technicianTabLabel(String key) => switch (key) {
    'active' => _t('My tasks', 'ተግባሮቼ', 'Ta oosota'),
    'history' => _t('Work history', 'የሥራ ታሪክ', 'Ooso taarikiya'),
    _ => key,
  };
  String get techSortHint => _t(
    'Overdue first, then nearest deadline',
    'ጊዜያቸው ያለፈባቸው መጀመሪያ፣ ቀጥሎ የቀረበ የጊዜ ገደብ',
    'Wodey aadhdhidaagaa koyro, kaallidi matattida wodiya',
  );
  String get noTasksAssignedTitle =>
      _t('No tasks assigned', 'የተመደበ ተግባር የለም', 'Imettida oosoy baawa');
  String get noTasksAssignedMsg => _t(
    'When the maintenance office assigns a job, it will appear here.',
    'የጥገና ቢሮው ሥራ ሲመድብ እዚህ ይታያል።',
    'Giigisso biiroy oosuwa immiyo wode hawaan beettees.',
  );
  String get noCompletedWorkTitle => _t(
    'No completed work yet',
    'እስካሁን የተጠናቀቀ ሥራ የለም',
    'Ha\'i gakkanaashin wurida oosoy baawa',
  );
  String get noCompletedWorkMsg => _t(
    'Verified jobs appear here after the office checks your work.',
    'ቢሮው ሥራዎን ካረጋገጠ በኋላ የተረጋገጡ ሥራዎች እዚህ ይታያሉ።',
    'Biiroy ne oosuwa xeellidi tuma giidoogaappe guyyiyan tuma giida oosoti hawaan beettoosona.',
  );
  String activeJobsCount(int total) => total == 1
      ? _t('$total active job', '$total ንቁ ሥራ', '$total oosuwan de\'iya ooso')
      : _t(
          '$total active jobs',
          '$total ንቁ ሥራዎች',
          '$total oosuwan de\'iya oosota',
        );
  String completedJobsCount(int total) => total == 1
      ? _t('$total completed job', '$total የተጠናቀቀ ሥራ', '$total wurida ooso')
      : _t(
          '$total completed jobs',
          '$total የተጠናቀቁ ሥራዎች',
          '$total wurida oosota',
        );
  String overdueJobsBanner(int overdue) => _t(
    '$overdue overdue. Start with the oldest deadline.',
    '$overdue ጊዜያቸው አልፏል። በጣም ቀደም ካለው የጊዜ ገደብ ይጀምሩ።',
    '$overdue wodey aadhiis. Ubbafe kasetida wodiyappe doomma.',
  );
  String get sortedByOverdueHint => _t(
    'Sorted by overdue first, then nearest deadline.',
    'ጊዜያቸው ያለፈባቸውን በመጀመሪያ፣ ቀጥሎ የቀረበውን የጊዜ ገደብ አስቀምጧል።',
    'Wodey aadhdhidaagaa koyro, kaallidi matattida wodiyan giigiis.',
  );
  String get checkedAndClosedByOffice => _t(
    'Checked and closed by the maintenance office.',
    'በጥገና ቢሮው ተረጋግጦ ተዘግቷል።',
    'Giigisso biiruwan xeellettidi gorddettiis.',
  );
  String studentVerifiedBadge(int? rating) => rating != null
      ? _t(
          'Student verified · $rating/5',
          'በተማሪ ተረጋግጧል · $rating/5',
          'Tamaariyan minttettiis · $rating/5',
        )
      : _t('Student verified', 'በተማሪ ተረጋግጧል', 'Tamaariyan minttettiis');

  // Task actions
  String get actionCouldNotComplete => _t(
    'That action could not be completed. Please try again.',
    'ያንን እርምጃ ማጠናቀቅ አልተቻለም። እባክዎ እንደገና ይሞክሩ።',
    'He oosuwa polana danddayibeenna. Hayyanaa zaaretta mala.',
  );
  String get workActionsTitle =>
      _t('Work actions', 'የሥራ እርምጃዎች', 'Ooso oottota');
  String get startingEllipsis =>
      _t('Starting…', 'በመጀመር ላይ…', 'Doommiiddi de\'ees…');
  String get acceptTask => _t('Accept task', 'ተግባር ተቀበል', 'Oosuwa ekka');
  String get resumingEllipsis =>
      _t('Resuming…', 'በመቀጠል ላይ…', 'Kaalliiddi de\'ees…');
  String get resumeTask => _t('Resume task', 'ተግባሩን ቀጥል', 'Oosuwa kaalla');
  String get addNote => _t('Add note', 'ማስታወሻ አክል', 'Qofaa gujja');
  String get logTime => _t('Log time', 'ጊዜ መዝግብ', 'Wodiya xaafa');
  String get putOnHold => _t('Put on hold', 'አቆይ', 'Takki ootta');
  String get taskClosedMsg => _t(
    'This task is closed. No further technician action is needed.',
    'ይህ ተግባር ተዘግቷል። ተጨማሪ የባለሙያ እርምጃ አያስፈልግም።',
    'Ha oosoy gorddettiis. Hara oosanchaa oosoy koshshenna.',
  );
  String get completionPhotoTitle =>
      _t('Completion photo', 'የማጠናቀቂያ ፎቶ', 'Wurssetta misiliyaa');
  String get requiredLabel => _t('Required', 'ግዴታ', 'Koshshees');
  String photosReadyCount(int count) =>
      _t('$count ready', '$count ዝግጁ', '$count giigi uttiis');
  String get completionPhotoHint => _t(
    'Add one clear photo of the finished work. The admin sees it before approving the fix.',
    'የተጠናቀቀውን ሥራ ግልጽ ፎቶ ያክሉ። አስተዳዳሪው ጥገናውን ከማጽደቁ በፊት ያየዋል።',
    'Wurida oosuwa qoncce misiliyaa gujja. Haariyaagee tuma gaanappe kase be\'ees.',
  );
  String get workingEllipsis =>
      _t('Working…', 'በመሥራት ላይ…', 'Oottiiddi de\'ees…');
  String get addCompletionPhoto =>
      _t('Add completion photo', 'የማጠናቀቂያ ፎቶ አክል', 'Wurssetta misiliyaa gujja');
  String get addAnotherPhoto =>
      _t('Add another photo', 'ሌላ ፎቶ አክል', 'Hara misiliyaa gujja');
  String get sendingFixEllipsis =>
      _t('Sending fix…', 'ጥገና በመላክ ላይ…', 'Giigissuwa yeddiiddi de\'ees…');
  String get sendFixToAdmin => _t(
    'Send fix to admin',
    'ጥገናውን ለአስተዳዳሪ ላክ',
    'Giigissuwa haariyaawu yedda',
  );
  String get existingPhotoWillBeUsed => _t(
    'Any completion photo you already uploaded for this task will be used.',
    'ለዚህ ተግባር ቀድመው የጫኑት የማጠናቀቂያ ፎቶ ጥቅም ላይ ይውላል።',
    'Ha oosuwawu kasetada yeddido wurssetta misiley go\'ettana.',
  );
  String get adminChecksBeforeClosing => _t(
    'The admin will check the photo and your summary before closing the task.',
    'አስተዳዳሪው ተግባሩን ከመዝጋቱ በፊት ፎቶውን እና ማጠቃለያዎን ይመለከታል።',
    'Haariyaagee oosuwa gorddanappe kase misiliyaanne ne qonccissuwa xellees.',
  );
  String completionPhotoA11y(int num) => _t(
    'Completion photo $num',
    'የማጠናቀቂያ ፎቶ $num',
    'Wurssetta misiliyaa $num',
  );
  String get acceptingTaskEllipsis =>
      _t('Accepting task…', 'ተግባሩን በመቀበል ላይ…', 'Oosuwa ekkiiddi de\'ees…');
  String get taskAcceptedSuccess => _t(
    'Task accepted. You can now log work.',
    'ተግባሩ ተቀባይነት አግኝቷል። አሁን ሥራ መመዝገብ ይችላሉ።',
    'Oosoy ekettiis. Ha\'i oosuwa xaafana danddayaasa.',
  );
  String get whyOnHoldTitle => _t(
    'Why is this task on hold?',
    'ይህ ተግባር ለምን ቆመ?',
    'Ha oosoy ayssi takkidee?',
  );
  String get holdReasonHint => _t(
    'Waiting for a replacement part, access, approval…',
    'መለዋወጫ ዕቃ፣ መዳረሻ ወይም ፈቃድ በመጠበቅ ላይ…',
    'Laammiyo miishshaa, geluwaa woy eeshshaa naagiiddi de\'ees…',
  );
  String get reasonLabel => _t('Reason', 'ምክንያት', 'Gaasuwa');
  String get savingEllipsis =>
      _t('Saving…', 'በማስቀመጥ ላይ…', 'Minjjiiddi de\'ees…');
  String get taskOnHoldSuccess =>
      _t('Task is on hold.', 'ተግባሩ ቆሟል።', 'Oosoy takki uttiis.');
  String get readyToResumeTitle =>
      _t('Ready to resume?', 'ለመቀጠል ዝግጁ ነዎት?', 'Kaallanawu giigadii?');
  String get whatChangedHint =>
      _t('What changed?', 'ምን ተለወጠ?', 'Aybi laamettidee?');
  String get noteLabel => _t('Note', 'ማስታወሻ', 'Qofaa');
  String get taskResumedSuccess =>
      _t('Task resumed.', 'ተግባሩ ቀጥሏል።', 'Oosoy kaalliis.');
  String get addInternalNoteTitle =>
      _t('Add internal note', 'የውስጥ ማስታወሻ አክል', 'Giddo qofaa gujja');
  String get whatFoundOrDidHint => _t(
    'What did you find or do?',
    'ምን አገኙ ወይም ምን አደረጉ?',
    'Ayba demmadii woy ayba oottadii?',
  );
  String get saveNote => _t('Save note', 'ማስታወሻ አስቀምጥ', 'Qofaa minjja');
  String get savingNoteEllipsis =>
      _t('Saving note…', 'ማስታወሻ በማስቀመጥ ላይ…', 'Qofaa minjjiiddi de\'ees…');
  String get noteSavedSuccess =>
      _t('Note saved.', 'ማስታወሻ ተቀምጧል።', 'Qofay minjjettiis.');
  String get minutesSpentHint => _t(
    'Minutes spent on this task',
    'ለዚህ ተግባር የጠፋ ደቂቃ',
    'Ha oosuwan aadhdhida daqiiqaa',
  );
  String get minutesLabel => _t('Minutes', 'ደቂቃዎች', 'Daqiiqaa');
  String get enterMinutesRange => _t(
    'Enter a whole number from 1 to 1440.',
    'ከ1 እስከ 1440 ያለ ሙሉ ቁጥር ያስገቡ።',
    '1-ppe 1440 gakkanaashin kumetta payduwa gela.',
  );
  String get savingTimeEllipsis =>
      _t('Saving time…', 'ጊዜ በማስቀመጥ ላይ…', 'Wodiya minjjiiddi de\'ees…');
  String minutesLoggedSuccess(int minutes) => _t(
    '$minutes minutes logged.',
    '$minutes ደቂቃ ተመዝግቧል።',
    '$minutes daqiiqay xaafettiis.',
  );
  String get sendFixConfirmTitle => _t(
    'Send fix to admin?',
    'ጥገናውን ለአስተዳዳሪ ይላኩ?',
    'Giigissuwa haariyaawu yeddayii?',
  );
  String get sendFixSummaryHint => _t(
    'Example: Replaced the socket and tested it with a charger.',
    'ምሳሌ፡ ሶኬቱ ተቀይሮ በቻርጀር ተፈትሿል።',
    'Leemisuwawu: Sookkeetiya laammada chaarjeran paaccaas.',
  );
  String get summaryOptionalLabel =>
      _t('Summary (optional)', 'ማጠቃለያ (አማራጭ)', 'Qantta qofaa (dooro)');
  String get sendFix => _t('Send fix', 'ጥገና ላክ', 'Giigissuwa yedda');
  String get fixSentSuccess => _t(
    'Fix sent to the admin for approval.',
    'ጥገናው ለማጽደቅ ወደ አስተዳዳሪ ተልኳል።',
    'Giigisoy tuma gaana mala haariyaawu yeddettiis.',
  );
  String get couldNotOpenCameraGallery => _t(
    'Could not open the camera or gallery. Try choosing an existing photo.',
    'ካሜራ ወይም ጋለሪ መክፈት አልተቻለም። ያለ ፎቶ ለመምረጥ ይሞክሩ።',
    'Kaameraa woy gaaleriyaa dooyana danddayibeenna. De\'iya misiliyaa dooranawu mala.',
  );
  String get photoUnreadable => _t(
    'That photo could not be read. Choose a different image.',
    'ያንን ፎቶ ማንበብ አልተቻለም። ሌላ ምስል ይምረጡ።',
    'He misiliyaa nabbabana danddayibeenna. Hara misiliyaa doora.',
  );
  String get photoEmpty => _t(
    'That photo is empty. Choose a different image.',
    'ያ ፎቶ ባዶ ነው። ሌላ ምስል ይምረጡ።',
    'He misiley mela. Hara misiliyaa doora.',
  );
  String get photoTooLargeChooseUnder10 => _t(
    'That photo is too large. Choose one under 10 MB.',
    'ያ ፎቶ በጣም ትልቅ ነው። ከ10 ሜባ በታች የሆነ ይምረጡ።',
    'He misiley daro gita. 10 MB-ppe garssaagaa doora.',
  );
  String get uploadingPhotoEllipsis =>
      _t('Uploading photo…', 'ፎቶ በመጫን ላይ…', 'Misiliyaa yeddiiddi de\'ees…');
  String get completionPhotoAdded => _t(
    'Completion photo added.',
    'የማጠናቀቂያ ፎቶ ታክሏል።',
    'Wurssetta misiley gujettiis.',
  );
  String get save => _t('Save', 'አስቀምጥ', 'Minjja');
  String get pleaseEnterValue =>
      _t('Please enter a value.', 'እባክዎ ዋጋ ያስገቡ።', 'Hayyanaa issibaa xaafa.');
  String get workLogTitle => _t('Work log', 'የሥራ መዝገብ', 'Ooso mazgabiya');
  String get workLogPrivacyNote => _t(
    'Only you and the maintenance office can see these notes.',
    'እነዚህን ማስታወሻዎች ማየት የሚችሉት እርስዎ እና የጥገና ቢሮው ብቻ ናቸው።',
    'Ha qofata neeninne giigisso biiroy xalaali be\'ana danddayeeta.',
  );
  String get noNotesOrTimeLogged => _t(
    'No notes or time logged yet.',
    'እስካሁን ምንም ማስታወሻ ወይም ጊዜ አልተመዘገበም።',
    'Ha\'i gakkanaashin qofay woy wodey xaafettibeenna.',
  );
  String get workLogResumed => _t('Resumed', 'ቀጥሏል', 'Kaalliis');
  String minutesLoggedEntry(int minutes) => _t(
    '$minutes minutes logged',
    '$minutes ደቂቃ ተመዝግቧል',
    '$minutes daqiiqay xaafettiis',
  );
  String get internalNoteEntry =>
      _t('Internal note', 'የውስጥ ማስታወሻ', 'Giddo qofaa');

  // --- Due / Formatters ---
  String get noDueDate =>
      _t('No due date', 'የጊዜ ገደብ የለውም', 'Wursiyo gallassi baawa');
  String dueSince(String dateText) => _t(
    'Overdue since $dateText',
    'ከ$dateText ጀምሮ ጊዜው አልፏል',
    '$dateText-ppe doommidi wodey aadhiis',
  );
  String dueOn(String dateText) =>
      _t('Due $dateText', 'የሚያበቃው $dateText', 'Wursiyoogee $dateText');
  String overdueBadge(String dateText) =>
      _t('Overdue $dateText', 'ጊዜው ያለፈ $dateText', 'Aadhdhida $dateText');
  String get dueToday => _t('Due today', 'ዛሬ የሚያበቃ', 'Hachi wurees');
  String get dueTomorrow => _t('Due tomorrow', 'ነገ የሚያበቃ', 'Wontto wurees');

  // --- Status & Priority Presentation ---
  String statusLabel(String status) => switch (status) {
    'Submitted' => _t('Submitted', 'ቀርቧል', 'Shiiqiis'),
    'UnderReview' => _t('Under review', 'በግምገማ ላይ', 'Xelliyoogan de\'ees'),
    'Assigned' => _t('Assigned technician', 'ባለሙያ ተመድቧል', 'Oosanchay imettiis'),
    'InProgress' => _t('In progress', 'በሥራ ላይ', 'Oosettiiddi de\'ees'),
    'OnHold' => _t('On hold', 'ቆሟል', 'Takki uttiis'),
    'PendingVerification' => _t(
      'Waiting for approval',
      'ማረጋገጫ በመጠበቅ ላይ',
      'Tumu giyoogaa naagees',
    ),
    'Resolved' => _t('Resolved', 'ተፈቷል', 'Giigiis'),
    'Rejected' => _t(
      'Closed without fix',
      'ሳይፈታ ተዘግቷል',
      'Giigennan gorddettiis',
    ),
    'Reopened' => _t('Reopened', 'እንደገና ተከፍቷል', 'Zaarettidi dooyettiis'),
    'Withdrawn' => _t('Withdrawn', 'ተሰርዟል', 'Attiis'),
    _ => _t('Updated', 'ተዘምኗል', 'Oorattisiis'),
  };

  String statusExplanation(String status) => switch (status) {
    'Submitted' => _t(
      'Your report has been received by the maintenance office.',
      'ሪፖርትዎ በጥገና ቢሮው ደርሷል።',
      'Ne erissoy giigisso biiruwa gakkiis.',
    ),
    'UnderReview' => _t(
      'A staff member is reviewing the details and assigning a technician.',
      'አንድ ሠራተኛ ዝርዝሩን እየገመገመ እና ባለሙያ እየመደበ ነው።',
      'Issi oosanchay naqaashaa xellidi oosanchaa immiiddi de\'ees.',
    ),
    'Assigned' => _t(
      'A technician has been assigned and will start work soon.',
      'ባለሙያ ተመድቧል እና በቅርቡ ሥራ ይጀምራል።',
      'Oosanchay imettiis, qassi matan oosuwa doommidooga.',
    ),
    'InProgress' => _t(
      'A technician is actively working on the repair.',
      'ባለሙያው ጥገናውን በንቃት እየሠራ ነው።',
      'Oosanchay ha\'i giigissuwa oottiiddi de\'ees.',
    ),
    'OnHold' => _t(
      'Work is paused while waiting for parts or access.',
      'መለዋወጫ ወይም መዳረሻ እስኪገኝ ሥራው ቆሟል።',
      'Miishshaa woy geluwaa naagiyoogaappe denddidaagan oosoy takkiis.',
    ),
    'PendingVerification' => _t(
      'The technician finished the repair. The office is checking it.',
      'ባለሙያው ጥገናውን አጠናቋል። ቢሮው እያረጋገጠ ነው።',
      'Oosanchay giigissuwa wursiis. Biiroy xeelliiddi de\'ees.',
    ),
    'Resolved' => _t(
      'The issue has been fixed and verified.',
      'ችግሩ ተስተካክሎ ተረጋግጧል።',
      'Metoy giigidi tuma giidoogee erettiis.',
    ),
    'Rejected' => _t(
      'The office closed this report. Check the history note for the reason.',
      'ቢሮው ይህን ሪፖርት ዘግቶታል። ምክንያቱን በታሪክ ማስታወሻ ውስጥ ይመልከቱ።',
      'Biiroy ha erissuwa gorddiis. Gaasuwa taarikiyaa qofaa giddon xeella.',
    ),
    'Reopened' => _t(
      'The report was reopened for further maintenance work.',
      'ሪፖርቱ ለተጨማሪ የጥገና ሥራ እንደገና ተከፍቷል።',
      'Erissoy gujo giigisso oosuwawu zaaretti dooyettiis.',
    ),
    'Withdrawn' => _t(
      'You withdrew this report.',
      'ይህን ሪፖርት ሰርዘውታል።',
      'Ha erissuwa neeni aggadasa.',
    ),
    _ => _t(
      'The report has an update.',
      'ሪፖርቱ አዲስ ማሻሻያ አለው።',
      'Erissoy ooratta naqaashaa oyqqiis.',
    ),
  };

  String technicianNextStep(String status) => switch (status) {
    'Assigned' => _t(
      'Accept this task to start working and unlock time and note logs.',
      'ሥራ ለመጀመር እና የጊዜና የማስታወሻ መዝገቦችን ለመክፈት ይህን ተግባር ይቀበሉ።',
      'Oosuwa doommanawunne wodiyaanne qofaa mazgabiyaa dooyanawu ha oosuwa ekka.',
    ),
    'InProgress' => _t(
      'Log your notes or minutes as you go, then attach a completion photo and send the fix to the admin.',
      'በሚሠሩበት ጊዜ ማስታወሻ ወይም ደቂቃ ይመዝግቡ፣ ከዚያ የማጠናቀቂያ ፎቶ አያይዘው ለአስተዳዳሪ ይላኩ።',
      'Oottiyo wode qofaa woy daqiiqaa xaafa; yaatada wurssetta misiliyaa gattada giigissuwa haariyaawu yedda.',
    ),
    'OnHold' => _t(
      'Task is paused. Resume work as soon as parts or access are ready.',
      'ተግባሩ ቆሟል። መለዋወጫ ወይም መዳረሻ እንደተዘጋጀ ሥራውን ይቀጥሉ።',
      'Oosoy takkiis. Miishshay woy geloy giigidoogaara oosuwa kaalla.',
    ),
    'PendingVerification' => _t(
      'Your fix is with the admin for review. No action is needed from you right now.',
      'ጥገናዎ ለግምገማ ከአስተዳዳሪ ጋር ነው። በአሁኑ ጊዜ ከእርስዎ ምንም እርምጃ አያስፈልግም።',
      'Ne giigisoy haariyaagee xellanaadan imettiis. Ha\'i neeppe oosoy koshshenna.',
    ),
    'Resolved' => _t(
      'The admin verified this repair and closed the task.',
      'አስተዳዳሪው ይህን ጥገና አጽድቆ ተግባሩን ዘግቶታል።',
      'Haariyaagee ha giigissuwa tuma giidi oosuwa gorddiis.',
    ),
    'Rejected' => _t(
      'The office closed this report without a repair.',
      'ቢሮው ይህን ሪፖርት ያለ ጥገና ዘግቶታል።',
      'Biiroy ha erissuwa giigissennan gorddiis.',
    ),
    'Reopened' => _t(
      'This task was reopened and may be reassigned shortly.',
      'ይህ ተግባር እንደገና ተከፍቷል እና በቅርቡ እንደገና ሊመደብ ይችላል።',
      'Ha oosoy zaaretti dooyettiis, matan zaaretti imettana danddayees.',
    ),
    _ => _t(
      'Check the details and history below for the latest state.',
      'የቅርብ ጊዜውን ሁኔታ ከታች ባሉት ዝርዝሮች እና ታሪክ ውስጥ ይመልከቱ።',
      'Ha\'i hanotaa garssan de\'iya naqaashaaninne taarikiyan xeella.',
    ),
  };

  String priorityLabel(String priority) => switch (priority) {
    'Low' => _t('Low', 'ዝቅተኛ', 'Guutta'),
    'Normal' => _t('Normal', 'መደበኛ', 'Meeze'),
    'High' => _t('High', 'ከፍተኛ', 'Gita'),
    'Urgent' => _t('Urgent', 'አስቸኳይ', 'Eesuwa'),
    _ => _t('Normal', 'መደበኛ', 'Meeze'),
  };

  String priorityWindow(String priority) => switch (priority) {
    'Low' => _t(
      'usually fixed in 7 days',
      'ብዙውን ጊዜ በ7 ቀናት ውስጥ ይስተካከላል',
      'darotoo 7 gallassan giigees',
    ),
    'Normal' => _t(
      'usually fixed in 3 days',
      'ብዙውን ጊዜ በ3 ቀናት ውስጥ ይስተካከላል',
      'darotoo 3 gallassan giigees',
    ),
    'High' => _t(
      'usually fixed in 24 hours',
      'ብዙውን ጊዜ በ24 ሰዓታት ውስጥ ይስተካከላል',
      'darotoo 24 saatiyan giigees',
    ),
    'Urgent' => _t(
      'usually fixed in 4 hours',
      'ብዙውን ጊዜ በ4 ሰዓታት ውስጥ ይስተካከላል',
      'darotoo 4 saatiyan giigees',
    ),
    _ => _t(
      'usually fixed in 3 days',
      'ብዙውን ጊዜ በ3 ቀናት ውስጥ ይስተካከላል',
      'darotoo 3 gallassan giigees',
    ),
  };

  String priorityDescription(String priority) =>
      '${priorityLabel(priority)} · ${priorityWindow(priority)}';

  String priorityBadgeText(String priority) => _t(
    '${priorityLabel(priority)} priority',
    '${priorityLabel(priority)} ቅድሚያ',
    '${priorityLabel(priority)} kaseyetettaa',
  );

  // --- Router fallbacks ---
  String get useWebDashboardTitle =>
      _t('Use the web dashboard', 'የድር ዳሽቦርድ ይጠቀሙ', 'Weebiya ooso bessa go\'etta');
  String get useWebDashboardMessage => _t(
    'Administrators manage UniFix from the web dashboard.',
    'አስተዳዳሪዎች UniFixን ከድር ዳሽቦርድ ያስተዳድራሉ።',
    'Haariyaati UniFix weebiya ooso bessan oottoosona.',
  );
  String get pageNotFoundTitle =>
      _t('Page not found', 'ገጽ አልተገኘም', 'Koyido somi beettibeenna');
  String get pageNotFoundMessage =>
      _t('That page does not exist.', 'ይህ ገጽ አይኖርም።', 'Ha somi baawa.');
  String get goToHome => _t('Go to home', 'ወደ መነሻ ይሂዱ', 'Doomettawu simma');
}
