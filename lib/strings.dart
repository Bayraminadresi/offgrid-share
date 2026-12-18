/// App UI language. English is the default; Turkish can be chosen in the tour or Settings.
enum AppLang { en, tr }

/// All user-facing UI strings in English and Turkish.
class S {
  static AppLang lang = AppLang.en;

  static String _t(String en, String tr) => lang == AppLang.tr ? tr : en;

  static const String appName = 'Off-Grid Share';
  static const String appVersion = '1.1.0';
  static const String license = 'MIT';
  static const String githubUrl = 'https://github.com/Bayraminadresi/offgrid-share';

  // Language
  static String get language => _t('Language', 'Dil');
  static const String langEnglish = 'English';
  static const String langTurkish = 'Türkçe';
  static String get languageTitle => _t('Choose your language', 'Dilini seç');
  static String get languageText =>
      _t('You can change it later in Settings.', 'Daha sonra Ayarlar\'dan değiştirebilirsin.');

  // Common
  static String get ok => _t('OK', 'Tamam');
  static String get next => _t('Next', 'İleri');
  static String get start => _t('Start', 'Başla');
  static String get cancel => _t('Cancel', 'İptal');
  static String get done => _t('Done', 'Bitti');
  static String get close => _t('Close', 'Kapat');
  static String get save => _t('Save', 'Kaydet');
  static String get delete => _t('Delete', 'Sil');
  static String get settings => _t('Settings', 'Ayarlar');
  static String get history => _t('History', 'Geçmiş');
  static String get openSettings => _t('Open settings', 'Ayarları aç');

  // Onboarding
  static String get skip => _t('Skip', 'Geç');
  static String get welcomeTitle => _t('Welcome to Off-Grid Share', 'Off-Grid Share\'e hoş geldin');
  static String get welcomeText =>
      _t('Send files from phone to phone, without internet. Choose your language:', 'Dosyaları telefondan telefona internetsiz gönder. Dilini seç:');
  static String get tour1Title => _t('Same Wi-Fi? Just open the app', 'Aynı Wi-Fi\'da mısınız? Uygulamayı açın');
  static String get tour2Title => _t('No Wi-Fi? Make your own network', 'Wi-Fi yok mu? Kendi ağını kur');
  static String get tour3Title => _t('Pair once with a code', 'Bir kez kodla eşleş');
  static String get chipNoServer => _t('No server', 'Sunucu yok');
  static String get chipEncrypted => _t('Encrypted', 'Şifreli');
  static String get chipNoAccount => _t('No account', 'Hesap yok');
  static String get chipNoAds => _t('No ads', 'Reklam yok');
  static String get howTitle => _t('How it works', 'Nasıl çalışır');
  static String get howSameWifi => _t(
      'Same Wi-Fi: open the app on both phones. They find each other automatically.',
      'Aynı Wi-Fi: iki telefonda da uygulamayı aç. Birbirlerini kendiliğinden bulurlar.');
  static String get howCreate => _t(
      'No shared Wi-Fi: the receiver taps "Receive files" and shows a QR code. The sender taps "Share files" and scans it.',
      'Ortak Wi-Fi yoksa: alan telefon "Dosya al"a dokunur ve QR kod gösterir. Gönderen "Dosya paylaş"a dokunup okutur.');
  static String get howPair => _t(
      'The first time two phones connect, both show the same 6-digit code. Check it, then you are paired.',
      'İki telefon ilk kez bağlanınca ikisinde de aynı 6 haneli kod görünür. Kontrol et, eşleşmiş olursunuz.');
  static String get privacyTitle => _t('Your files stay yours', 'Dosyaların sende kalır');
  static String get privacyNoInternet => _t(
      'No internet, no server, no account. Files go straight from phone to phone.',
      'İnternet yok, sunucu yok, hesap yok. Dosyalar doğrudan telefondan telefona gider.');
  static String get privacyTls => _t(
      'Every transfer is end-to-end encrypted (TLS). Each phone has its own key.',
      'Her aktarım uçtan uca şifrelidir (TLS). Her telefonun kendi anahtarı vardır.');
  static String get privacyNothingLeaves => _t(
      'Nothing leaves your phone except to the phone you choose. No analytics, no ads, no crash reports.',
      'Seçtiğin telefon dışında hiçbir yere bir şey gitmez. Analitik, reklam, çökme raporu yok.');
  static String get privacyInternetPerm => _t(
      'Android needs the "internet" permission even for local Wi-Fi sockets. The app only talks to local addresses.',
      'Android yerel Wi-Fi bağlantıları için bile "internet" iznini ister. Uygulama yalnız yerel adreslerle konuşur.');

  // Home
  static String get nearbyPhones => _t('Nearby phones', 'Yakındaki telefonlar');
  static String get searching => _t(
      'Looking for phones on this Wi-Fi… Open the app on the other phone, or scan its QR code below.',
      "Bu Wi-Fi'da telefon aranıyor… Diğer telefonda uygulamayı aç ya da aşağıdan QR kodunu okut.");
  static String get tryAgain => _t('Try again', 'Tekrar dene');
  static String get files => _t('Files', 'Dosyalar');
  static String get photosVideos => _t('Photos & videos', 'Fotoğraf ve video');
  static String get createNetwork => _t('Receive files', 'Dosya al');
  static String get shareFiles => _t('Share files', 'Dosya paylaş');
  static String get receiveFiles => _t('Receive files', 'Dosya al');
  static String get shareFilesSub => _t('Pick files, then a phone', 'Dosya seç, sonra telefonu seç');
  static String get receiveFilesSub => _t('Show your QR code', 'QR kodunu göster');
  static String get sendToTitle => _t('Send to', 'Kime gönderilsin?');
  static String get scanReceiver => _t("Scan the receiver's QR code", 'Alıcının QR kodunu okut');
  static String get scanReceiverHint => _t(
      'Not on the same Wi-Fi? On the other phone tap "Receive files", then scan its code.',
      "Aynı Wi-Fi'da değil misiniz? Diğer telefonda \"Dosya al\"a dokun, sonra kodunu okut.");
  static String get addFiles => _t('Add files', 'Dosya ekle');
  static String get noFilesYet => _t('Pick the files to send', 'Göndereceğin dosyaları seç');
  static String sendToPeer(String name) => _t('Send files to $name', 'Dosya gönder: $name');
  static String get sendBack => _t('Send files back', 'Geri dosya gönder');
  static String get sendToAnother => _t('Send to another phone', 'Başka telefona gönder');
  static String addFilesTo(String name) => _t('Add files for $name', '$name için dosya ekle');
  static String get recentFiles => _t('Recent files', 'Son dosyalar');
  static String get seeAll => _t('See all', 'Tümü');
  static String get noRecentFiles =>
      _t('Files you send and receive show up here.', 'Gönderdiğin ve aldığın dosyalar burada görünür.');
  static String get tapToOpen => _t('Tap a file to open it', 'Açmak için dosyaya dokun');
  static String sentTo(String name) => _t('Sent to $name', 'Gönderildi · $name');
  static String receivedFrom(String name) => _t('From $name', 'Alındı · $name');
  static String get joinNetwork => _t('Join network', 'Ağa katıl');
  static String get paired => _t('Paired', 'Eşleşmiş');
  static String get pickFirst => _t('Pick files first', 'Önce dosya seç');
  static String get tapToSend => _t('Tap a phone to send', 'Göndermek için bir telefona dokun');
  static String filesSummary(int n, String size) =>
      _t(n == 1 ? '1 file · $size' : '$n files · $size', '$n dosya · $size');
  static String get clearFiles => _t('Clear', 'Temizle');
  static String get busyNow => _t('A transfer is in progress', 'Bir aktarım sürüyor');
  static String joinedTo(String name) => _t('Connected to $name\'s network', '$name ağına bağlı');
  static String get leaveNetwork => _t('Leave network', 'Ağdan ayrıl');
  static String get networkLost => _t('The network was closed', 'Ağ kapandı');

  // Host
  static String get hostTitle => _t('Receive files', 'Dosya al');
  static String get hostStarting => _t('Starting the network…', 'Ağ açılıyor…');
  static String get hostScan => _t(
      'On the sending phone: Share files → scan this code.',
      'Gönderen telefonda: Dosya paylaş → bu kodu okut.');
  static String get hostWaiting => _t('Waiting for the other phone…', 'Diğer telefon bekleniyor…');
  static String hostJoined(String name) => _t('$name joined', '$name katıldı');
  static String get hostClosed => _t('The network is closed.', 'Ağ kapalı.');
  static String get closeNetwork => _t('Stop receiving', 'Almayı bitir');
  static String get hostKeepOpen => _t(
      "On the same Wi-Fi no code is needed: this phone shows up in the sender's list. The network stays on until you stop receiving.",
      "Aynı Wi-Fi'daysanız koda gerek yok: bu telefon gönderenin listesinde görünür. Almayı bitirene kadar ağ açık kalır.");
  static String get hostActive => _t('Ready to receive files', 'Dosya almaya hazır');
  static String get showQr => _t('Show QR', 'QR göster');

  // Join
  static String get joinTitle => _t('Scan the receiver', 'Alıcıyı okut');
  static String get scanPrompt => _t('Scan the QR code on the receiving phone', 'Alan telefondaki QR kodu okut');
  static String get joinConnecting => _t('Connecting to the network…', 'Ağa bağlanılıyor…');
  static String get joinTapConnect => _t(
      'Android will ask you to connect. Tap "Connect".',
      'Android bağlanmak isteyip istemediğini soracak. "Bağlan"a dokun.');
  static String joinConnected(String name) => _t('Connected to $name', '$name ile bağlandı');
  static String get badQr => _t('This is not an Off-Grid Share code.', 'Bu bir Off-Grid Share kodu değil.');
  static String get scanAgain => _t('Scan again', 'Tekrar okut');

  // Pairing / incoming
  static String get pairTitle => _t('Pair with this phone?', 'Bu telefonla eşleşilsin mi?');
  static String pairText(String name) => _t(
      'Check that $name shows the same code.',
      '$name ekranında aynı kodun göründüğünü kontrol et.');
  static String get codesMatch => _t('Codes match', 'Kodlar aynı');
  static String get codesDifferent => _t('Different', 'Farklı');
  static String incomingTitle(String name) => _t('$name wants to send', '$name dosya göndermek istiyor');
  static String get accept => _t('Accept', 'Kabul et');
  static String get reject => _t('Reject', 'Reddet');
  static String autoReject(int s) => _t('Auto-reject in $s s', '$s sn sonra reddedilecek');

  // Transfer
  static String get sending => _t('Sending', 'Gönderiliyor');
  static String get receiving => _t('Receiving', 'Alınıyor');
  static String toPeer(String name) => _t('To $name', 'Alıcı: $name');
  static String fromPeer(String name) => _t('From $name', 'Gönderen: $name');
  static String get connecting => _t('Connecting…', 'Bağlanılıyor…');
  static String get pairing => _t('Check the code…', 'Kodu kontrol et…');
  static String get waitingAnswer => _t('Waiting for the other phone to accept…', 'Diğer telefonun kabulü bekleniyor…');
  static String get sentOk => _t('Sent', 'Gönderildi');
  static String get receivedOk => _t('Received. Saved to Download/Off-Grid Share.', 'Alındı. Download/Off-Grid Share klasörüne kaydedildi.');
  static String speed(String mbs) => _t('$mbs MB/s', '$mbs MB/sn');
  static String average(String mbs, String time) =>
      _t('Average $mbs MB/s · $time', 'Ortalama $mbs MB/sn · $time');
  static String wifiLink(String link) => _t('Wi-Fi: $link', 'Wi-Fi: $link');

  // History
  static String get historyEmpty => _t('No transfers yet.', 'Henüz aktarım yok.');
  static String get clearHistory => _t('Clear history', 'Geçmişi temizle');
  static String get sent => _t('Sent', 'Gönderildi');
  static String get received => _t('Received', 'Alındı');
  static String get fileMissing => _t('This file is no longer there.', 'Bu dosya artık yok.');
  static String outcomeLabel(String o) => switch (o) {
        'ok' => _t('Done', 'Tamamlandı'),
        'rejected' => _t('Rejected', 'Reddedildi'),
        'busy' => _t('Busy', 'Meşgul'),
        'cancelled' => _t('Cancelled', 'İptal edildi'),
        _ => _t('Failed', 'Başarısız'),
      };

  // Settings
  static String get deviceName => _t('Phone name', 'Telefon adı');
  static String get deviceNameHint => _t('Shown to other phones', 'Diğer telefonlarda görünür');
  static String get pairedPhones => _t('Paired phones', 'Eşleşmiş telefonlar');
  static String get noPaired => _t('No paired phones yet.', 'Henüz eşleşmiş telefon yok.');
  static String get unpairHint => _t(
      'Remove a phone to ask for the code again next time.',
      'Bir telefonu silersen bir dahaki sefere kod yeniden sorulur.');
  static String get myFingerprint => _t('This phone\'s key', 'Bu telefonun anahtarı');
  static String get privacy => _t('Privacy', 'Gizlilik');
  static String get version => _t('Version', 'Sürüm');
  static String get appearance => _t('Appearance', 'Görünüm');
  static String get theme => _t('Theme', 'Tema');
  static String get themeSystem => _t('System', 'Sistem');
  static String get themeLight => _t('Light', 'Açık');
  static String get themeDark => _t('Dark', 'Koyu');
  static String get about => _t('About', 'Hakkında');
  static String get showTour => _t('Show the tour again', 'Tanıtımı tekrar göster');
  static String get shareApp => _t('Share the app', 'Uygulamayı paylaş');
  static String get shareAppLink => _t('Share download link', 'İndirme bağlantısını paylaş');
  static String get shareAppApk => _t('Send the app file (APK)', 'Uygulama dosyasını (APK) gönder');
  static String get shareAppApkSub =>
      _t('Works without internet: Quick Share, Bluetooth', 'İnternetsiz çalışır: Quick Share, Bluetooth');
  static String get shareAppText => _t(
        'Off-Grid Share sends files from phone to phone without internet, end-to-end encrypted: $githubUrl',
        'Off-Grid Share dosyaları telefondan telefona internetsiz ve uçtan uca şifreli gönderir: $githubUrl',
      );
  static String get shareFailed => _t('Could not share', 'Paylaşılamadı');
  static String get sourceCode => _t('Source code', 'Kaynak kodu');
  static String get saveFolder => _t('Files are saved to Download/Off-Grid Share.', 'Dosyalar Download/Off-Grid Share klasörüne kaydedilir.');

  // Permissions
  static String get wifiPermTitle => _t('Wi-Fi permission needed', 'Wi-Fi izni gerekli');
  static String get wifiPermText => _t(
      'To create or join a network, Android needs the "Nearby devices" (or location) permission. The app does not use your location.',
      'Ağ kurmak ya da katılmak için Android "Yakındaki cihazlar" (ya da konum) iznini istiyor. Uygulama konumunu kullanmaz.');
  static String get wifiOffTitle => _t('Turn on Wi-Fi', "Wi-Fi'ı aç");
  static String get wifiOffText => _t(
      "Wi-Fi is off on this phone. Turn it on to join the other phone's network. You do not need to connect to any Wi-Fi network.",
      "Bu telefonda Wi-Fi kapalı. Diğer telefonun ağına katılmak için Wi-Fi'ı aç. Herhangi bir Wi-Fi ağına bağlanman gerekmez.");
  static String get turnOnWifi => _t('Turn on Wi-Fi', "Wi-Fi'ı aç");
  static String get locationOffTitle => _t('Turn on location', 'Konumu aç');
  static String get locationOffText => _t(
      'On this Android version, location must be on to create or join a network. The app does not read your location.',
      'Bu Android sürümünde ağ kurmak ya da katılmak için konum açık olmalı. Uygulama konumunu okumaz.');
  static String get notifPermText => _t(
      'Allow notifications to see transfer progress when the screen is off.',
      'Ekran kapalıyken aktarım ilerlemesini görmek için bildirimlere izin ver.');
  static String get keepAliveTitle => _t('Transferring files', 'Dosyalar aktarılıyor');

  // Errors
  static String error(String? code) => switch (code) {
        'identity_mismatch' => _t(
            'This is not the phone you paired with. Remove it in Settings and pair again.',
            'Bu, eşleştiğin telefon değil. Ayarlar\'dan silip yeniden eşleş.'),
        'busy' => _t('The other phone is busy with another transfer.', 'Diğer telefon başka bir aktarımla meşgul.'),
        'rejected' => _t('Rejected', 'Reddedildi'),
        'cancelled' => _t('Cancelled', 'İptal edildi'),
        'hash' => _t('A file arrived damaged. Try again.', 'Bir dosya bozuk geldi. Tekrar dene.'),
        'io' => _t('A file could not be read or saved.', 'Bir dosya okunamadı ya da kaydedilemedi.'),
        'protocol' => _t('The other phone sent something unexpected.', 'Diğer telefon beklenmeyen bir şey gönderdi.'),
        'timeout' => _t('The other phone did not answer in time.', 'Diğer telefon zamanında cevap vermedi.'),
        'connection_lost' => _t('Connection lost', 'Bağlantı koptu'),
        'hotspot_failed' => _t(
            'The network could not be created. Turn Wi-Fi hotspot off and try again.',
            'Ağ kurulamadı. Wi-Fi erişim noktasını kapatıp tekrar dene.'),
        'join_failed' => _t('Could not join the network.', 'Ağa katılınamadı.'),
        'location_off' => _t('Location is off.', 'Konum kapalı.'),
        'wifi_off' => _t('Wi-Fi is off. Turn it on, then scan again.', 'Wi-Fi kapalı. Açıp yeniden tara.'),
        'permission_denied' || 'permission_denied_forever' =>
          _t('Permission denied.', 'İzin verilmedi.'),
        'pairing_failed' => _t('The codes were not confirmed. Not paired.', 'Kodlar onaylanmadı. Eşleşilmedi.'),
        _ => _t('Something went wrong.', 'Bir şeyler ters gitti.'),
      };
}
