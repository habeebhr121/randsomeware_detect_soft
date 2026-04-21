Ransomware & Link Safety Detector
A Flutter-based security utility designed to identify compromised files and validate URL safety. This application leverages machine learning to detect ransomware patterns and integrates an external link scanner to protect users from malicious web content.

🚀 Features
Ransomware Detection: Scans specific directories for files that exhibit characteristics of encryption or compromise.

Link Scanner: A dedicated module to input and verify the safety of URLs before you visit them.

Flexible ML Models: Built with a modular approach to machine learning. Currently supports:

Logistic Regression: For fast, baseline binary classification.

Random Forest: For more robust, non-linear pattern recognition.

Customizable: Easily toggle between different pre-trained models depending on your performance or accuracy needs.

🧠 How it Works
The core of the detection engine uses static and behavioral file analysis, feeding features into our ML models to determine if a file has been targeted by ransomware.

Machine Learning Architectures

The project currently implements two primary algorithms:

Logistic Regression: Used for its efficiency and interpretability in detecting high-level file anomalies.

Random Forest: Utilizes an ensemble of decision trees to provide higher accuracy and reduce the risk of false positives.

Note: The architecture is designed to be "Model Agnostic." You can swap the .tflite or backend model files to use custom neural networks or other classification algorithms.

🛠️ Getting Started
Prerequisites

Flutter SDK (latest stable version)

Dart 3.x

A mobile device or emulator (Android/iOS)

Installation

Clone the repository:

Bash
git clone https://github.com/habeebhr121/randsomeware_detect_soft.git
Navigate to the directory:

Bash
cd randsome_ware_flutter
Install dependencies:

Bash
flutter pub get
Run the app:

Bash
flutter run
📖 Usage
Scan Folders: Navigate to the "File Scanner" tab, select the directory you wish to monitor, and hit "Start Scan."

Verify Links: Paste any suspicious URL into the "Link Scanner" to check its reputation against safety databases.

Switch Models: Go to Settings to toggle between Logistic Regression and Random Forest for the file scanning engine.