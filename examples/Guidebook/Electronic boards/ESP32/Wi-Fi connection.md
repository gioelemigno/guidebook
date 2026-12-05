## 1 Include the Wi-Fi library
```cpp
#include <WiFi.h>
```
## 2 Connect to your network
```cpp
const char* ssid = "YourNetwork";
const char* password = "YourPassword";

void setup() {
  Serial.begin(115200);
  WiFi.begin(ssid, password);
  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
    Serial.print(".");
  }
  Serial.println(WiFi.localIP());
}
```
## 3 Read the IP address
Open the serial monitor at 115200 baud. The board prints its IP address once connected.
