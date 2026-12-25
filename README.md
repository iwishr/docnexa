
# DocNexa — PDF & Image Tools

**Convert. Compress. Simplify.**

[![Google Play](https://img.shields.io/badge/Google_Play-Download_DocNexa-34A853?style=for-the-badge&logo=googleplay&logoColor=white)](https://play.google.com/store/apps/details?id=com.iwishr.docnexa)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg?style=for-the-badge)](LICENSE)
![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white)
![Android](https://img.shields.io/badge/Android-3DDC84?style=for-the-badge&logo=android&logoColor=white)

## Overview

DocNexa is a free, offline-first Android utility application built with Flutter and Dart. It provides practical PDF and image conversion tools with a simple, accessible, and privacy-focused user experience.

The project aims to make everyday document processing convenient without requiring cloud conversion services or unnecessary user registration.

## Download

DocNexa is available on Google Play.

[Download DocNexa Converter](https://play.google.com/store/apps/details?id=com.iwishr.docnexa)

## Features

### Image to PDF Converter

- Convert JPG, JPEG, and PNG images into PDF documents.
- Combine multiple images into a single PDF.
- Customize page size, orientation, and margins.
- Rename and save generated documents.

### PDF to Image Converter

- Convert PDF pages into JPG or PNG images.
- Extract supported embedded images from PDF documents.
- Select available image quality settings.
- Save multiple converted images as a ZIP file.

### Image Compressor

- Reduce image file sizes.
- Adjust available compression settings.
- Optimize images for storage and sharing.

### Additional Benefits

- Offline document processing.
- No account or registration required for core functionality.
- No in-app advertisements.
- Simple and user-friendly interface.

## Privacy First

DocNexa is designed to process documents and images locally on the user's device.

Core conversion and compression functionality does not require external conversion APIs or cloud processing.

- [Privacy Policy](https://iwishr.github.io/docnexa/privacy-policy.html)
- [Application Support](https://iwishr.github.io/docnexa/support.html)
- [Security Policy](SECURITY.md)

## Technology Stack

| Technology | Purpose |
|---|---|
| Flutter | Application framework |
| Dart | Application development |
| Material Design | User interface |
| Android SDK | Android platform integration |
| PDF libraries | Document creation and conversion |
| Image libraries | Image processing and compression |
| Git and GitHub | Version control and collaboration |

## Getting Started

### Prerequisites

- Flutter SDK
- Dart SDK
- Android SDK
- Git
- Android device or emulator

### Clone the Repository

```bash
git clone https://github.com/iwishr/docnexa.git
cd docnexa
```

### Install Dependencies

```bash
flutter pub get
```

### Run the Application

```bash
flutter run
```

### Development Validation

```bash
flutter analyze
flutter test
```

### Build Android APK

```bash
flutter build apk
```

Release distribution requires appropriate Android signing configuration. Private signing credentials are not included in this repository.

## Project Status

DocNexa is publicly available on Google Play and remains under active development.

- Initial public release: December 2026
- Platform: Android
- Development framework: Flutter
- Source code license: MIT
- Maintainer: iWishr

Ongoing development focuses on application stability, document conversion performance, privacy, accessibility, and additional utility features.

## Roadmap

- [x] Project initialization
- [x] Application architecture
- [x] Home dashboard
- [x] Image to PDF converter
- [x] PDF to Image converter
- [x] Image compressor
- [x] Google Play production release
- [ ] Expanded automated testing
- [ ] Conversion performance improvements
- [ ] Enhanced batch processing
- [ ] Accessibility improvements
- [ ] Additional document utilities
- [ ] Improved multilingual support

## Open Source Goals

DocNexa aims to provide a practical, maintainable example of an offline-first Flutter application.

The project encourages:

- Learning through accessible source code.
- Privacy-conscious application development.
- Reusable document processing implementations.
- Responsible dependency management.
- Community-driven improvements.
- Transparent software maintenance.

## Contributing

Bug reports, technical suggestions, feature requests, and documentation improvements are welcome.

Before contributing, please read the [Contribution Guidelines](CONTRIBUTING.md).

You can submit suggestions and report problems through [GitHub Issues](https://github.com/iwishr/docnexa/issues).

## Security

Please do not include personal documents, private images, credentials, or other sensitive information in public issues.

Report security vulnerabilities privately using the instructions in [SECURITY.md](SECURITY.md).

## Maintainer

**Pankaj Singh — iWishr**

Independent software developer focused on Flutter applications, reusable software foundations, and practical developer tools.

- GitHub: https://github.com/iwishr
- Website: https://iwishr.com
- Google Play: https://play.google.com/store/apps/details?id=com.iwishr.docnexa
- Support: iwishrcorporation@gmail.com

## License

DocNexa's original source code is licensed under the MIT License.

See the [LICENSE](LICENSE) file for details.

Third-party dependencies, native components, and assets remain subject to their respective licenses.

Copyright (c) 2026 Pankaj Singh.

---

Developed by iWishr with a focus on simplicity, privacy, accessibility, and practical everyday utilities.
