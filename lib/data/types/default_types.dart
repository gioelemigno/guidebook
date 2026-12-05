import '../model/shelf_type.dart';

/// The three templates a new install starts with (boards `ShelfTypes`).
const defaultShelfTypes = <ShelfType>[
  ShelfType(
    name: 'Board programming',
    accent: 'green',
    icon: 'chip',
    fields: [
      FieldDef(name: 'MCU', description: 'Microcontroller or SoC on the board'),
      FieldDef(name: 'Clock', description: 'Maximum CPU frequency'),
      FieldDef(name: 'Flash', description: 'Program memory size'),
      FieldDef(name: 'Voltage', description: 'Operating logic level', type: FieldType.choice, options: ['3.3 V', '5 V']),
      FieldDef(name: 'Connectivity', description: 'Wi-Fi, Bluetooth or none'),
    ],
    chapters: [
      StandardChapter(name: 'Setup', description: 'Install the tools and prepare the board'),
      StandardChapter(name: 'First program', description: 'Upload a first sketch and see it run'),
      StandardChapter(name: 'Flashing and serial monitor', description: "Upload code and read the board's output"),
    ],
  ),
  ShelfType(
    name: 'Mechanical watches',
    accent: 'brass',
    icon: 'watch',
    fields: [
      FieldDef(name: 'Jewels', description: 'Number of jewels', type: FieldType.number),
      FieldDef(name: 'Beat rate', description: 'Vibrations per hour'),
      FieldDef(name: 'Power reserve', description: 'Hours when fully wound'),
      FieldDef(name: 'Winding', description: 'How the watch is wound', type: FieldType.choice, options: ['Automatic', 'Manual']),
    ],
    chapters: [
      StandardChapter(name: 'Disassembly', description: 'Take the movement apart'),
      StandardChapter(name: 'Assembly', description: 'Put it together and lubricate'),
      StandardChapter(name: 'Regulation', description: 'Check the rate and adjust it'),
    ],
  ),
  ShelfType(
    name: 'Software',
    accent: 'blue',
    icon: 'phone',
    fields: [
      FieldDef(name: 'Version', description: 'Version of the software'),
      FieldDef(name: 'Platform', description: 'Android, iOS, web or desktop'),
    ],
    chapters: [
      StandardChapter(name: 'Getting started', description: 'Install and open the app for the first time'),
    ],
  ),
];
