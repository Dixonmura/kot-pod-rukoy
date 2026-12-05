import '../catalog.dart';
import '../downloads.dart';

enum DocumentationFormat {
  pythonZip,
  javaDeb,
  javaZip,
  devDocsTar,
  markdownZip,
}

class DocumentationSource {
  const DocumentationSource({
    required this.id,
    required this.label,
    required this.website,
    required this.download,
    required this.format,
    required this.edition,
    required this.archiveMiB,
    required this.freeMiB,
    this.checksum,
    this.exactSize,
    this.markdownRoot,
    this.defaultHome = 'index.html',
  });

  final String id;
  final String label;
  final String website;
  final String download;
  final DocumentationFormat format;
  final String edition;
  final int archiveMiB;
  final int freeMiB;
  final String? checksum;
  final int? exactSize;
  final String? markdownRoot;
  final String defaultHome;

  Uri get uri => Uri.parse(download);
  Uri get official => Uri.parse(website);

  bool allows(Uri target) =>
      isHttpsSource(target) &&
      target.host == uri.host &&
      target.path == uri.path;

  static DocumentationSource forLanguage(Language language) =>
      language == Language.python ? pythonDocs : javaDocs;
}

const pythonDocs = DocumentationSource(
  id: 'python',
  label: 'Python 3.12',
  website: 'https://docs.python.org/3.12/download.html',
  download: 'https://docs.python.org/3.12/archives/python-3.12-docs-html.zip',
  format: DocumentationFormat.pythonZip,
  edition: 'Руководство и стандартная библиотека Python',
  archiveMiB: 50,
  freeMiB: 180,
);

const javaDocs = DocumentationSource(
  id: 'java',
  label: 'Java 21',
  website: 'https://www.oracle.com/java/technologies/javase-jdk21-doc-downloads.html',
  download: 'https://security.debian.org/debian-security/pool/updates/main/o/openjdk-21/openjdk-21-doc_21.0.13.1%2B2-1~deb13u1_all.deb',
  format: DocumentationFormat.javaDeb,
  edition: 'Справочник API OpenJDK 21 из Debian',
  archiveMiB: 13,
  freeMiB: 350,
  exactSize: 13216096,
  checksum: '06789da9c12c7767712edaf5088f62af49b37a0757112f2519e311ee354fd686',
);

const documentationSources = [
  pythonDocs,
  javaDocs,
  DocumentationSource(
    id: 'javascript',
    label: 'JavaScript',
    website:
        'https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference',
    download: 'https://downloads.devdocs.io/javascript.tar.gz',
    format: DocumentationFormat.devDocsTar,
    edition: 'Справочник JavaScript от MDN · DevDocs',
    archiveMiB: 4,
    freeMiB: 25,
  ),
  DocumentationSource(
    id: 'typescript',
    label: 'TypeScript',
    website: 'https://www.typescriptlang.org/docs/',
    download: 'https://downloads.devdocs.io/typescript.tar.gz',
    format: DocumentationFormat.devDocsTar,
    edition: 'Руководство и справочник TypeScript · DevDocs',
    archiveMiB: 2,
    freeMiB: 10,
  ),
  DocumentationSource(
    id: 'c',
    label: 'C',
    website: 'https://en.cppreference.com/w/c',
    download: 'https://downloads.devdocs.io/c.tar.gz',
    format: DocumentationFormat.devDocsTar,
    edition: 'Язык и стандартная библиотека C · DevDocs',
    archiveMiB: 2,
    freeMiB: 15,
  ),
  DocumentationSource(
    id: 'cpp',
    label: 'C++',
    website: 'https://en.cppreference.com/w/cpp',
    download: 'https://downloads.devdocs.io/cpp.tar.gz',
    format: DocumentationFormat.devDocsTar,
    edition: 'Язык и стандартная библиотека C++ · DevDocs',
    archiveMiB: 11,
    freeMiB: 90,
  ),
  DocumentationSource(
    id: 'go',
    label: 'Go',
    website: 'https://go.dev/doc/',
    download: 'https://downloads.devdocs.io/go.tar.gz',
    format: DocumentationFormat.devDocsTar,
    edition: 'Руководство и стандартная библиотека Go · DevDocs',
    archiveMiB: 3,
    freeMiB: 15,
  ),
  DocumentationSource(
    id: 'rust',
    label: 'Rust',
    website: 'https://doc.rust-lang.org/',
    download: 'https://downloads.devdocs.io/rust.tar.gz',
    format: DocumentationFormat.devDocsTar,
    edition: 'Справочник Rust и стандартная библиотека · DevDocs',
    archiveMiB: 14,
    freeMiB: 110,
  ),
  DocumentationSource(
    id: 'kotlin',
    label: 'Kotlin 2',
    website: 'https://kotlinlang.org/docs/home.html',
    download: 'https://downloads.devdocs.io/kotlin~2.tar.gz',
    format: DocumentationFormat.devDocsTar,
    edition: 'Руководство и API Kotlin · DevDocs',
    archiveMiB: 23,
    freeMiB: 145,
  ),
  DocumentationSource(
    id: 'php',
    label: 'PHP',
    website: 'https://www.php.net/manual/en/',
    download: 'https://downloads.devdocs.io/php.tar.gz',
    format: DocumentationFormat.devDocsTar,
    edition: 'Руководство и справочник PHP · DevDocs',
    archiveMiB: 7,
    freeMiB: 85,
  ),
  DocumentationSource(
    id: 'ruby',
    label: 'Ruby 4.0',
    website: 'https://docs.ruby-lang.org/en/4.0/',
    download: 'https://downloads.devdocs.io/ruby~4.0.tar.gz',
    format: DocumentationFormat.devDocsTar,
    edition: 'Язык и стандартная библиотека Ruby · DevDocs',
    archiveMiB: 3,
    freeMiB: 20,
  ),
  DocumentationSource(
    id: 'sql',
    label: 'SQL · PostgreSQL 18',
    website: 'https://www.postgresql.org/docs/18/sql.html',
    download: 'https://downloads.devdocs.io/postgresql~18.tar.gz',
    format: DocumentationFormat.devDocsTar,
    edition: 'Руководство PostgreSQL с командами SQL · DevDocs',
    archiveMiB: 4,
    freeMiB: 25,
  ),
  DocumentationSource(
    id: 'html',
    label: 'HTML',
    website: 'https://developer.mozilla.org/en-US/docs/Web/HTML',
    download: 'https://downloads.devdocs.io/html.tar.gz',
    format: DocumentationFormat.devDocsTar,
    edition: 'Справочник HTML от MDN · DevDocs',
    archiveMiB: 3,
    freeMiB: 15,
  ),
  DocumentationSource(
    id: 'css',
    label: 'CSS',
    website: 'https://developer.mozilla.org/en-US/docs/Web/CSS',
    download: 'https://downloads.devdocs.io/css.tar.gz',
    format: DocumentationFormat.devDocsTar,
    edition: 'Справочник CSS от MDN · DevDocs',
    archiveMiB: 5,
    freeMiB: 35,
  ),
  DocumentationSource(
    id: 'bash',
    label: 'Bash',
    website: 'https://www.gnu.org/software/bash/manual/',
    download: 'https://downloads.devdocs.io/bash.tar.gz',
    format: DocumentationFormat.devDocsTar,
    edition: 'Руководство GNU Bash · DevDocs',
    archiveMiB: 1,
    freeMiB: 10,
  ),
  DocumentationSource(
    id: 'powershell',
    label: 'PowerShell 7.6',
    website: 'https://learn.microsoft.com/powershell/',
    download: 'https://downloads.devdocs.io/powershell~7.6.tar.gz',
    format: DocumentationFormat.devDocsTar,
    edition: 'Руководство по командам и модулям PowerShell · DevDocs',
    archiveMiB: 3,
    freeMiB: 20,
    defaultHome: 'microsoft.powershell.core/about/about.html',
  ),
  DocumentationSource(
    id: 'csharp',
    label: 'C#',
    website: 'https://learn.microsoft.com/en-us/dotnet/csharp/language-reference/language-specification/',
    download: 'https://codeload.github.com/dotnet/csharpstandard/zip/refs/heads/draft-v8',
    format: DocumentationFormat.markdownZip,
    edition: 'Спецификация языка C# · редакция v8',
    archiveMiB: 3,
    freeMiB: 12,
    markdownRoot: 'standard',
    defaultHome: 'README.md',
  ),
  DocumentationSource(
    id: 'swift',
    label: 'Swift',
    website: 'https://docs.swift.org/swift-book/documentation/the-swift-programming-language/',
    download:
        'https://codeload.github.com/swiftlang/swift-book/zip/refs/heads/main',
    format: DocumentationFormat.markdownZip,
    edition: 'Официальная книга The Swift Programming Language',
    archiveMiB: 6,
    freeMiB: 15,
    markdownRoot: 'TSPL.docc',
    defaultHome: 'The-Swift-Programming-Language.md',
  ),
];

String directoryKey(String id) => '${id}_v1';
