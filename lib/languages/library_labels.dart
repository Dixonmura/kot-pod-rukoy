import 'packs.dart';

// These labels are also available to packs downloaded before the library update.
const bundledLibraryLabels = <AppLanguage, Map<String, String>>{
  AppLanguage.ru: {
    'Git and terminal': 'Git и терминал',
    'Installed libraries': 'Установленные библиотеки',
    'Available to download': 'Доступно для скачивания',
    'Select a library from the list': 'Выбери библиотеку из списка',
    'All installed libraries': 'Все установленные',
    'Git command reference · DevDocs': 'Справочник команд Git · DevDocs',
    'The installed copy will be removed from this device.':
        'Установленная копия будет удалена с этого устройства.',
  },
  AppLanguage.es: {
    'Git and terminal': 'Git y terminal',
    'Installed libraries': 'Bibliotecas instaladas',
    'Available to download': 'Disponibles para descargar',
    'Select a library from the list': 'Seleccione una biblioteca de la lista',
    'All installed libraries': 'Todas las instaladas',
    'Git command reference · DevDocs':
        'Referencia de comandos de Git · DevDocs',
    'The installed copy will be removed from this device.':
        'La copia instalada se eliminará de este dispositivo.',
  },
  AppLanguage.zh: {
    'Git and terminal': 'Git 和终端',
    'Installed libraries': '已安装的文档库',
    'Available to download': '可下载',
    'Select a library from the list': '从列表中选择一个文档库',
    'All installed libraries': '所有已安装的文档库',
    'Git command reference · DevDocs': 'Git 命令参考 · DevDocs',
    'The installed copy will be removed from this device.': '已安装的副本将从本设备移除。',
  },
  AppLanguage.hi: {
    'Git and terminal': 'Git और टर्मिनल',
    'Installed libraries': 'इंस्टॉल की गई लाइब्रेरी',
    'Available to download': 'डाउनलोड के लिए उपलब्ध',
    'Select a library from the list': 'सूची से लाइब्रेरी चुनें',
    'All installed libraries': 'सभी इंस्टॉल की गई लाइब्रेरी',
    'Git command reference · DevDocs': 'Git कमांड रेफ़रेंस · DevDocs',
    'The installed copy will be removed from this device.':
        'इंस्टॉल की गई कॉपी इस डिवाइस से हट जाएगी।',
  },
  AppLanguage.ar: {
    'Git and terminal': 'Git والطرفية',
    'Installed libraries': 'المكتبات المثبّتة',
    'Available to download': 'متاح للتنزيل',
    'Select a library from the list': 'اختر مكتبة من القائمة',
    'All installed libraries': 'كل المكتبات المثبّتة',
    'Git command reference · DevDocs': 'مرجع أوامر Git · DevDocs',
    'The installed copy will be removed from this device.':
        'ستُحذف النسخة المثبّتة من هذا الجهاز.',
  },
  AppLanguage.fr: {
    'Git and terminal': 'Git et le terminal',
    'Installed libraries': 'Bibliothèques installées',
    'Available to download': 'Disponibles au téléchargement',
    'Select a library from the list':
        'Sélectionnez une bibliothèque dans la liste',
    'All installed libraries': 'Toutes les bibliothèques installées',
    'Git command reference · DevDocs': 'Référence des commandes Git · DevDocs',
    'The installed copy will be removed from this device.':
        'La copie installée sera supprimée de cet appareil.',
  },
  AppLanguage.bn: {
    'Git and terminal': 'Git ও টার্মিনাল',
    'Installed libraries': 'ইনস্টল করা লাইব্রেরি',
    'Available to download': 'ডাউনলোড করা যাবে',
    'Select a library from the list': 'তালিকা থেকে একটি লাইব্রেরি বেছে নিন',
    'All installed libraries': 'ইনস্টল করা সব লাইব্রেরি',
    'Git command reference · DevDocs': 'Git কমান্ডের রেফারেন্স · DevDocs',
    'The installed copy will be removed from this device.':
        'ইনস্টল করা কপিটি এই ডিভাইস থেকে সরানো হবে।',
  },
  AppLanguage.pt: {
    'Git and terminal': 'Git e terminal',
    'Installed libraries': 'Bibliotecas instaladas',
    'Available to download': 'Disponíveis para download',
    'Select a library from the list': 'Selecione uma biblioteca na lista',
    'All installed libraries': 'Todas as bibliotecas instaladas',
    'Git command reference · DevDocs':
        'Referência de comandos do Git · DevDocs',
    'The installed copy will be removed from this device.':
        'A cópia instalada será removida deste dispositivo.',
  },
  AppLanguage.id: {
    'Git and terminal': 'Git dan terminal',
    'Installed libraries': 'Pustaka terinstal',
    'Available to download': 'Tersedia untuk diunduh',
    'Select a library from the list': 'Pilih pustaka dari daftar',
    'All installed libraries': 'Semua pustaka terinstal',
    'Git command reference · DevDocs': 'Referensi perintah Git · DevDocs',
    'The installed copy will be removed from this device.':
        'Salinan terinstal akan dihapus dari perangkat ini.',
  },
  AppLanguage.ur: {
    'Git and terminal': 'Git اور ٹرمینل',
    'Installed libraries': 'انسٹال شدہ لائبریریاں',
    'Available to download': 'ڈاؤن لوڈ کے لیے دستیاب',
    'Select a library from the list': 'فہرست سے لائبریری منتخب کریں',
    'All installed libraries': 'تمام انسٹال شدہ لائبریریاں',
    'Git command reference · DevDocs': 'Git کمانڈز کا حوالہ · DevDocs',
    'The installed copy will be removed from this device.':
        'انسٹال شدہ نقل اس ڈیوائس سے ہٹا دی جائے گی۔',
  },
  AppLanguage.de: {
    'Git and terminal': 'Git und Terminal',
    'Installed libraries': 'Installierte Bibliotheken',
    'Available to download': 'Zum Download verfügbar',
    'Select a library from the list': 'Wähle eine Bibliothek aus der Liste',
    'All installed libraries': 'Alle installierten Bibliotheken',
    'Git command reference · DevDocs': 'Git-Befehlsreferenz · DevDocs',
    'The installed copy will be removed from this device.':
        'Die installierte Kopie wird von diesem Gerät entfernt.',
  },
  AppLanguage.ja: {
    'Git and terminal': 'Git とターミナル',
    'Installed libraries': 'インストール済みのライブラリ',
    'Available to download': 'ダウンロード可能',
    'Select a library from the list': '一覧からライブラリを選択',
    'All installed libraries': 'インストール済みのすべてのライブラリ',
    'Git command reference · DevDocs': 'Git コマンドリファレンス · DevDocs',
    'The installed copy will be removed from this device.':
        'インストール済みのコピーがこの端末から削除されます。',
  },
};
