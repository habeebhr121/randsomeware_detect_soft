# 🛡️ Ransomware Detection & Link Scanner

A security-focused Flutter application designed to protect users from modern cyber threats. This tool combines local file system scanning with URL reputation checks to provide a dual layer of defense.

## 核心 (Core) Capabilities

### 📂 Ransomware Analysis
The app scans specific directories to find files that show signs of ransomware activity (e.g., unusual entropy, high encryption signatures, or suspicious extension changes).
* **Logistic Regression:** Fast, efficient baseline detection.
* **Random Forest:** Ensemble learning for high-accuracy pattern recognition and reduced false positives.
* **Modular Engine:** Easily swap out models or update `.tflite` files as threats evolve.

### 🔗 Link Scanner
A built-in utility to verify URLs. It analyzes web addresses for phishing or malicious markers before you click, ensuring a safer browsing experience.

## 🛠️ Tech Stack
* **UI:** Flutter (Dart)
* **ML:** Python (Scikit-learn) converted for mobile/desktop use
* **Platform:** Designed for Cross-Platform Desktop/Mobile
