Everything you need before the first upload: the IDE, the board package and the right port.

## 1 Install the Arduino IDE
![](media/img-0002.jpg)
Download and install the IDE first. The steps depend on your operating system.
See [Install Arduino IDE](../Install%20Arduino%20IDE/_book.md).

## 2a Use the Boards Manager
![](media/img-0003.jpg)
![](media/vid-0001.mp4)
The easiest way: add the ESP32 URL to the Boards Manager and install the package from there.
### 2a.1 Open Preferences
![](media/img-0004.jpg)
Open **File > Preferences** (on macOS: **Arduino IDE > Settings**).
### 2a.2 Paste the Boards Manager URL
Paste this line into *Additional boards manager URLs* and press OK:
```text
https://espressif.github.io/arduino-esp32/package_esp32_index.json
```
### 2a.3 Install the esp32 package
Open the Boards Manager, search for `esp32` and install the package by Espressif Systems.

## 2b Install the package by hand
Use this way if the board URL is blocked on your network. You need Git.
See [Install PlatformIO](../Install%20PlatformIO/_book.md) for another tool chain.
### 2b.1 Download the package
```bash
git clone https://github.com/espressif/arduino-esp32.git
```
### 2b.2 Copy it into the hardware folder
Copy the folder into `Arduino/hardware/espressif/esp32` and restart the IDE.

## 3 Select the board and port
![](media/img-0005.jpg)
### 3.1 Choose "ESP32 Dev Module"
Open **Tools > Board > esp32** and choose **ESP32 Dev Module**.
### 3.2 Choose the serial port
Plug in the board, then open **Tools > Port** and choose the new entry.
