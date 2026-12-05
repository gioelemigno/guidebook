/// Examples copied from FORMAT.md, used by the data layer tests.
library;

import 'package:guidebook/data/progress/progress_store.dart';
import 'package:guidebook/data/repository/shelf_repository.dart';
import 'package:guidebook/data/storage/memory_storage.dart';

const esp32Setup = '''Optional introduction.

## 1 Install the Arduino IDE
![](media/img-0001.jpg)
Comment in full Markdown. Code blocks get a copy button in the viewer.
See [Install Arduino IDE](../Install%20Arduino%20IDE/_book.md).

## 2a Use the Boards Manager
![](media/img-0002.jpg)
![](media/vid-0001.mp4)
Add the ESP32 URL to the board manager.
### 2a.1 Open Preferences
### 2a.2 Paste the Boards Manager URL
![](media/img-0003.jpg)
Paste the URL and press OK.
### 2a.3 Install the esp32 package

## 2b Install the package by hand
### 2b.1 Download the package

## 3 Select the board and port
### 3.1 Choose "ESP32 Dev Module"
### 3.2 Choose the serial port
''';

const esp32Book = '''---
handbook: false
chapters:
  - Setup
  - First program
  - Wi-Fi connection
cover: media/cover.jpg
details:
  MCU: ESP32-WROOM-32
  Clock: 240 MHz
  Flash: 4 MB
---
''';

const handbookBook = '''---
handbook: true
chapters:
  - Windows
  - macOS
  - Linux
---
''';

const boardType = '''name: Board programming
accent: green
icon: chip
fields:
  - name: MCU
    description: Microcontroller or SoC on the board
    type: text
  - name: Voltage
    description: Operating logic level
    type: choice
    options: [3.3 V, 5 V]
chapters:
  - name: Setup
    description: Install the tools and prepare the board
  - name: First program
    description: Upload a first sketch and see it run
''';

/// A shelf as in FORMAT.md section 1: book ESP32 + handbook Install Arduino IDE.
MemoryStorage electronicsShelf() => MemoryStorage.withFiles({
      '.guidebook/type.yaml': boardType,
      'ESP32/_book.md': esp32Book,
      'ESP32/Setup.md': esp32Setup,
      'ESP32/First program.md': '## 1 Blink\nUpload [Setup step](Setup.md#3%20Select%20the%20board%20and%20port).\n',
      'ESP32/Wi-Fi connection.md': '## 1 Connect\n',
      'ESP32/media/img-0001.jpg': 'x',
      'ESP32/media/img-0002.jpg': 'x',
      'ESP32/media/img-0003.jpg': 'x',
      'ESP32/media/vid-0001.mp4': 'x',
      'Install Arduino IDE/_book.md': handbookBook,
      'Install Arduino IDE/Windows.md': '## 1 Download\nGet it.\n',
      'Install Arduino IDE/macOS.md': '## 1 Download\n',
      'Install Arduino IDE/Linux.md': '## 1 Download\n',
    });

/// Watch example (FORMAT.md): ETA 2824-2 in "Mechanical watches".
MemoryStorage watchShelf() => MemoryStorage.withFiles({
      '.guidebook/type.yaml': 'name: Mechanical watches\naccent: brass\nicon: watch\nfields:\n  - name: Jewels\n    type: number\n  - name: Beat rate\n    type: text\nchapters:\n  - name: Disassembly\n',
      'ETA 2824-2/_book.md': '---\nhandbook: false\nchapters:\n  - Disassembly\ndetails:\n  Jewels: 25\n  Beat rate: 28800 bph\n---\n',
      'ETA 2824-2/Disassembly.md': '## 1 Remove the crown\n### 1.1 Pull the stem\n## 2 Remove the balance\n',
    });

ShelfRepository repoFor(MemoryStorage s, [ProgressStore? p]) =>
    ShelfRepository(s, progress: p ?? MemoryProgressStore(), shelfKey: 'shelf');
