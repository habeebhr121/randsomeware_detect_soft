# ransom_detector.py
"""
Usage:
  Train:
    python ransom_detector.py --train --data data/
      data/should contain two subfolders: benign/ and malicious/
      Each subfolder: files to be used as examples (note: DO NOT upload malicious files on untrusted machines).
  Monitor:
    python ransom_detector.py --monitor --path "C:\\Users\\Habeeb\\Documents"
"""

import os, sys, time, argparse, hashlib, math, pickle
from pathlib import Path
from datetime import datetime
from collections import deque

# pip installs required: pip install scikit-learn watchdog numpy
import numpy as np
from sklearn.ensemble import RandomForestClassifier
from sklearn.model_selection import train_test_split
from sklearn.metrics import classification_report, confusion_matrix
from watchdog.observers import Observer
from watchdog.events import FileSystemEventHandler

# --------------------------
# Feature extraction utils
# --------------------------
def file_entropy_bytes(data: bytes) -> float:
    if not data:
        return 0.0
    freq = np.bincount(np.frombuffer(data, dtype=np.uint8), minlength=256)
    probs = freq / freq.sum()
    probs = probs[probs > 0]
    return -float(np.sum(probs * np.log2(probs)))

def file_magic_bytes(b: bytes) -> int:
    # map a few file header signatures -> small integer features
    if b.startswith(b'\x50\x4B\x03\x04'):  # ZIP / DOCX / OOXML
        return 1
    if b.startswith(b'\x7FELF') or b.startswith(b'\x4D\x5A'):  # ELF or PE (MZ)
        return 2
    if b.startswith(b'\x25PDF'):
        return 3
    return 0

def ext_category(ext: str) -> int:
    ext = ext.lower().lstrip('.')
    if ext in ('exe','dll','scr','sys','com'):
        return 3
    if ext in ('doc','docx','xls','xlsx','ppt','pptx','pdf','txt'):
        return 2
    if ext in ('jpg','jpeg','png','gif','bmp'):
        return 1
    if ext == '':
        return 0
    return 4

def hash_sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()

def extract_features_for_file(path: Path, read_bytes=4096):
    """Return a feature vector and metadata for a single file."""
    try:
        st = path.stat()
        size = st.st_size
        mtime = st.st_mtime
        atime = st.st_atime
        ctime = st.st_ctime
        ext_feat = ext_category(path.suffix)
        # read beginning bytes safely
        with open(path, 'rb', errors='ignore') as f:
            head = f.read(read_bytes)
        magic = file_magic_bytes(head)
        # full entropy on small files, partial on large
        if size <= 1024*1024:  # <=1MB
            with open(path, 'rb') as f:
                data = f.read()
            entropy = file_entropy_bytes(data)
        else:
            # compute entropy on head + tail sample
            tail = b''
            with open(path, 'rb') as f:
                f.seek(max(0, size - read_bytes))
                tail = f.read(read_bytes)
            entropy = file_entropy_bytes(head + tail)
        # compression ratio proxy: attempt small check using bytes freqs
        # (cheap heuristic)
        ratio = (len(head) / (size+1)) if size>0 else 1.0
        # feature vector
        # features: size (log), mtime delta (seconds since last mod), ext, magic, entropy, head_ratio
        size_log = math.log10(size+1)
        now = time.time()
        mtime_delta = now - mtime
        return np.array([size_log, mtime_delta, ext_feat, magic, entropy, ratio], dtype=float)
    except Exception as e:
        # if unreadable, return None
        return None

# --------------------------
# Dataset loader / trainer
# --------------------------


def build_dataset_from_folder(data_dir):
    X = []
    y = []
    data_dir = Path(data_dir)
    benign = data_dir / 'benign'
    malicious = data_dir / 'malicious'
    for p in (benign.glob('**/*') if benign.exists() else []):
        if p.is_file():
            fv = extract_features_for_file(p)
            if fv is not None:
                X.append(fv); y.append(0)
    for p in (malicious.glob('**/*') if malicious.exists() else []):
        if p.is_file():
            fv = extract_features_for_file(p)
            if fv is not None:
                X.append(fv); y.append(1)
    if len(X) == 0:
        raise RuntimeError("No files found. Make sure data/benign and data/malicious exist and contain files.")
    return np.vstack(X), np.array(y)


def train_and_save_model(X, y, out_path='ransom_model.pkl'):
    X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.2, stratify=y, random_state=42)
    clf = RandomForestClassifier(n_estimators=150, max_depth=12, random_state=42, n_jobs=-1)
    clf.fit(X_train, y_train)
    preds = clf.predict(X_test)
    print("=== Classification report (test set) ===")
    print(classification_report(y_test, preds))
    print("Confusion matrix:\n", confusion_matrix(y_test, preds))
    with open(out_path, 'wb') as f:
        pickle.dump({'model': clf}, f)
    print(f"Model saved to {out_path}")

# --------------------------
# Real-time monitor
# --------------------------


class RansomEventHandler(FileSystemEventHandler):
    def __init__(self, model_path='ransom_model.pkl', detections_window=5):
        super().__init__()
        self.model = None
        self.model_path = model_path
        self.load_model()
        # simple suppression queue to avoid repeated alerts for same file
        self.last_alerts = {}
        self.suppression_seconds = 20
        self.recent = deque(maxlen=500)

    def load_model(self):
        try:
            with open(self.model_path, 'rb') as f:
                d = pickle.load(f)
                self.model = d['model']
                print("Loaded model:", self.model)
        except Exception as e:
            print("Failed to load model:", e)
            self.model = None

    def predict_file(self, path):
        fv = extract_features_for_file(Path(path))
        if fv is None or self.model is None:
            return None
        p = self.model.predict_proba(fv.reshape(1,-1))[0,1]
        return float(p)

    def should_alert(self, path):
        now = time.time()
        prev = self.last_alerts.get(path, 0)
        if now - prev < self.suppression_seconds:
            return False
        self.last_alerts[path] = now
        return True

    def handle_path(self, path, event_type):
        # only process files
        p = Path(path)
        if not p.exists() or not p.is_file():
            return
        score = self.predict_file(path)
        if score is None:
            return
        # threshold: 0.6 (tune as needed)
        if score >= 0.6 and self.should_alert(path):
            print(f"[ALERT] Suspicious file ({event_type}): {path}  score={score:.3f}  time={datetime.now()}")
            # take simple action: create a copy with safe suffix (you can modify this)
            try:
                safe_copy = p.with_suffix(p.suffix + '.quarantine')
                p.rename(safe_copy)  # simple quarantine move (note: on same filesystem only)
                print(f"  -> moved to quarantine: {safe_copy}")
            except Exception as e:
                print("  -> couldn't quarantine automatically:", e)

    # Watchdog handlers
    def on_created(self, event):
        if event.is_directory: return
        self.handle_path(event.src_path, 'created')

    def on_modified(self, event):
        if event.is_directory: return
        self.handle_path(event.src_path, 'modified')

    def on_moved(self, event):
        # event.dest_path is new path
        if event.is_directory: return
        self.handle_path(event.dest_path, 'moved')

# --------------------------
# CLI
# --------------------------
def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--train', action='store_true')
    parser.add_argument('--data', type=str, help='path to data directory with benign/ and malicious/ subdirs')
    parser.add_argument('--monitor', action='store_true')
    parser.add_argument('--path', type=str, help='folder to monitor in monitor mode')
    parser.add_argument('--model', type=str, default='ransom_model.pkl', help='model file')
    args = parser.parse_args()

    if args.train:
        if not args.data:
            print("Please provide --data <data_dir> with benign/ and malicious/ subfolders")
            sys.exit(1)
        X, y = build_dataset_from_folder(args.data)
        train_and_save_model(X, y, out_path=args.model)
        return

    if args.monitor:
        if not args.path:
            print("Please provide --path to monitor")
            sys.exit(1)
        handler = RansomEventHandler(model_path=args.model)
        obs = Observer()
        obs.schedule(handler, path=args.path, recursive=True)
        print(f"Starting monitor on {args.path} with model {args.model} ... Press Ctrl-C to stop.")
        obs.start()
        try:
            while True:
                time.sleep(1)
        except KeyboardInterrupt:
            obs.stop()
        obs.join()
        return

    print("No mode specified. Use --train or --monitor.")
    parser.print_help()


if __name__ == '__main__':
    main()
