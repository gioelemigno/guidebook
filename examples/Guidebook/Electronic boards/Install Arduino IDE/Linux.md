## 1 Download the AppImage
Download the Linux AppImage from arduino.cc/en/software.
## 2 Make it executable
```bash
chmod +x arduino-ide_*.AppImage
```
## 3 Allow serial access
```bash
sudo usermod -a -G dialout $USER
```
Log out and back in for the change to apply.
