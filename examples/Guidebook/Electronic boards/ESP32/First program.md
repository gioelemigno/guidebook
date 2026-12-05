## 1 Open the Blink example
![](media/img-0006.jpg)
Open **File > Examples > 01.Basics > Blink**.
## 2 Set the LED pin
The ESP32 DevKit has its LED on pin 2:
```cpp
#define LED_BUILTIN 2

void setup() {
  pinMode(LED_BUILTIN, OUTPUT);
}

void loop() {
  digitalWrite(LED_BUILTIN, HIGH);
  delay(1000);
  digitalWrite(LED_BUILTIN, LOW);
  delay(1000);
}
```
Check that the board and port are set as in [Setup, step 3](Setup.md#3%20Select%20the%20board%20and%20port).

## 3 Upload
Press the upload button. If it hangs on "Connecting...", hold the **BOOT** button on the board until it starts.
### 3.1 Watch the LED
The blue LED blinks once per second.

## 4 Change the speed
Change both `delay(1000)` to `delay(250)` and upload again.
