import 'packs.dart';

// Available to language packs downloaded before these screens were added.
const studioLabels = <AppLanguage, Map<String, String>>{
  AppLanguage.ru: {
    'About': 'О программе',
    'Developed by Dixon Studio': 'Разработано Dixon Studio',
    'Version {version} · build {build}': 'Версия {version} · сборка {build}',
    'Version information unavailable': 'Сведения о версии недоступны',
    'Rights holder of original material':
        'Правообладатель оригинальных материалов',
    'Third-party materials follow their own license terms.':
        'На сторонние материалы распространяются условия их лицензий.',
    'Third-party licenses': 'Лицензии сторонних материалов',
  },
  AppLanguage.es: {
    'About': 'Acerca de la aplicación',
    'Developed by Dixon Studio': 'Desarrollado por Dixon Studio',
    'Version {version} · build {build}':
        'Versión {version} · compilación {build}',
    'Version information unavailable':
        'No se dispone de información sobre la versión',
    'Rights holder of original material':
        'Titular de los derechos del material original',
    'Third-party materials follow their own license terms.':
        'Los materiales de terceros se rigen por sus propias licencias.',
    'Third-party licenses': 'Licencias de terceros',
  },
  AppLanguage.zh: {
    'About': '关于应用',
    'Developed by Dixon Studio': '由 Dixon Studio 开发',
    'Version {version} · build {build}': '版本 {version} · 构建 {build}',
    'Version information unavailable': '无法获取版本信息',
    'Rights holder of original material': '原创材料权利人',
    'Third-party materials follow their own license terms.': '第三方材料适用各自的许可条款。',
    'Third-party licenses': '第三方许可',
  },
  AppLanguage.hi: {
    'About': 'ऐप के बारे में',
    'Developed by Dixon Studio': 'Dixon Studio द्वारा विकसित',
    'Version {version} · build {build}': 'संस्करण {version} · बिल्ड {build}',
    'Version information unavailable': 'संस्करण की जानकारी उपलब्ध नहीं है',
    'Rights holder of original material': 'मूल सामग्री के अधिकारधारक',
    'Third-party materials follow their own license terms.':
        'तृतीय-पक्ष सामग्री पर उसकी अपनी लाइसेंस शर्तें लागू होती हैं।',
    'Third-party licenses': 'तृतीय-पक्ष लाइसेंस',
  },
  AppLanguage.ar: {
    'About': 'حول التطبيق',
    'Developed by Dixon Studio': 'تطوير Dixon Studio',
    'Version {version} · build {build}': 'الإصدار {version} · البنية {build}',
    'Version information unavailable': 'معلومات الإصدار غير متاحة',
    'Rights holder of original material': 'صاحب حقوق المواد الأصلية',
    'Third-party materials follow their own license terms.':
        'تخضع مواد الجهات الخارجية لشروط تراخيصها.',
    'Third-party licenses': 'تراخيص الجهات الخارجية',
  },
  AppLanguage.fr: {
    'About': 'À propos de l’application',
    'Developed by Dixon Studio': 'Développé par Dixon Studio',
    'Version {version} · build {build}': 'Version {version} · build {build}',
    'Version information unavailable': 'Informations de version indisponibles',
    'Rights holder of original material':
        'Titulaire des droits sur les contenus originaux',
    'Third-party materials follow their own license terms.':
        'Les contenus tiers sont soumis à leurs propres licences.',
    'Third-party licenses': 'Licences des contenus tiers',
  },
  AppLanguage.bn: {
    'About': 'অ্যাপ সম্পর্কে',
    'Developed by Dixon Studio': 'Dixon Studio দ্বারা তৈরি',
    'Version {version} · build {build}': 'সংস্করণ {version} · বিল্ড {build}',
    'Version information unavailable': 'সংস্করণের তথ্য পাওয়া যাচ্ছে না',
    'Rights holder of original material': 'মূল উপকরণের স্বত্বাধিকারী',
    'Third-party materials follow their own license terms.':
        'তৃতীয় পক্ষের উপকরণে তাদের নিজস্ব লাইসেন্সের শর্ত প্রযোজ্য।',
    'Third-party licenses': 'তৃতীয় পক্ষের লাইসেন্স',
  },
  AppLanguage.pt: {
    'About': 'Sobre o aplicativo',
    'Developed by Dixon Studio': 'Desenvolvido pelo Dixon Studio',
    'Version {version} · build {build}':
        'Versão {version} · compilação {build}',
    'Version information unavailable': 'Informações da versão indisponíveis',
    'Rights holder of original material':
        'Titular dos direitos do material original',
    'Third-party materials follow their own license terms.':
        'Os materiais de terceiros seguem suas próprias licenças.',
    'Third-party licenses': 'Licenças de terceiros',
  },
  AppLanguage.id: {
    'About': 'Tentang aplikasi',
    'Developed by Dixon Studio': 'Dikembangkan oleh Dixon Studio',
    'Version {version} · build {build}': 'Versi {version} · build {build}',
    'Version information unavailable': 'Informasi versi tidak tersedia',
    'Rights holder of original material': 'Pemegang hak atas materi asli',
    'Third-party materials follow their own license terms.':
        'Materi pihak ketiga tunduk pada ketentuan lisensinya masing-masing.',
    'Third-party licenses': 'Lisensi pihak ketiga',
  },
  AppLanguage.ur: {
    'About': 'ایپ کے بارے میں',
    'Developed by Dixon Studio': 'Dixon Studio کی تیار کردہ',
    'Version {version} · build {build}': 'ورژن {version} · بلڈ {build}',
    'Version information unavailable': 'ورژن کی معلومات دستیاب نہیں ہیں',
    'Rights holder of original material': 'اصل مواد کے حقوق کا مالک',
    'Third-party materials follow their own license terms.':
        'تیسرے فریق کے مواد پر اس کے لائسنس کی شرائط لاگو ہوتی ہیں۔',
    'Third-party licenses': 'تیسرے فریق کے لائسنس',
  },
  AppLanguage.de: {
    'About': 'Über die App',
    'Developed by Dixon Studio': 'Entwickelt von Dixon Studio',
    'Version {version} · build {build}': 'Version {version} · Build {build}',
    'Version information unavailable': 'Versionsinformationen nicht verfügbar',
    'Rights holder of original material':
        'Rechteinhaber der Originalmaterialien',
    'Third-party materials follow their own license terms.':
        'Für Drittmaterial gelten dessen Lizenzbedingungen.',
    'Third-party licenses': 'Drittanbieterlizenzen',
  },
  AppLanguage.ja: {
    'About': 'アプリについて',
    'Developed by Dixon Studio': 'Dixon Studio が開発',
    'Version {version} · build {build}': 'バージョン {version} · ビルド {build}',
    'Version information unavailable': 'バージョン情報を取得できません',
    'Rights holder of original material': 'オリジナル素材の権利者',
    'Third-party materials follow their own license terms.':
        '第三者の素材にはそれぞれのライセンス条件が適用されます。',
    'Third-party licenses': '第三者のライセンス',
  },
};
