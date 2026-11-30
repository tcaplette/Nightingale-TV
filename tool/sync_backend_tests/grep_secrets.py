"""Finds the app's secrets in a dump of a household (see grep_secrets.sh).

argv: <data folder> <dump folder (rows.json, files/)>. Prints counts only."""
import json, os, sys

data, dump = sys.argv[1], sys.argv[2]

# Keys whose string values are secrets wherever they are in the data folder.
SECRET_KEYS = {
    'accessToken', 'refreshToken', 'access_token', 'refresh_token', 'token', 'accountToken', 'clientSecret',
    'client_secret', 'password', 'secret', 'installId', 'deviceId', 'key', 'keyHash', 'session', 'pin',
}
# Files that are secrets as a whole (encrypted SMB passwords, and the like).
SECRET_FILES = ('secrets', 'secret_store', '.key')

secrets = set()


def walk(value, key=None):
    if isinstance(value, dict):
        for k, v in value.items():
            walk(v, k)
    elif isinstance(value, list):
        for v in value:
            walk(v, key)
    elif isinstance(value, str) and key in SECRET_KEYS and len(value) >= 12:
        secrets.add(value)
        # A session stored as JSON text holds its tokens inside.
        if value.startswith('{'):
            try:
                walk(json.loads(value))
            except ValueError:
                pass


files_read = 0
for root, dirs, files in os.walk(data):
    # The backups hold no secrets by design; they're checked elsewhere.
    dirs[:] = [d for d in dirs if d not in ('backups', 'library', 'analysis', 'live_cache')]
    for name in files:
        path = os.path.join(root, name)
        if any(s in name for s in SECRET_FILES):
            with open(path, 'rb') as f:
                blob = f.read()
            if len(blob) >= 16:
                secrets.add(blob.decode('latin-1')[:64])
            continue
        if not name.endswith('.json') or os.path.getsize(path) > 32 * 1024 * 1024:
            continue
        try:
            with open(path, encoding='utf-8') as f:
                walk(json.load(f))
            files_read += 1
        except (ValueError, UnicodeDecodeError):
            continue

# The household: every row's data, and every stored file.
haystack = [open(os.path.join(dump, 'rows.json'), encoding='utf-8').read()]
files_dir = os.path.join(dump, 'files')
stored = sorted(os.listdir(files_dir)) if os.path.isdir(files_dir) else []
for name in stored:
    with open(os.path.join(files_dir, name), 'rb') as f:
        haystack.append(f.read().decode('latin-1'))
rows = len(json.loads(haystack[0]))

found = sum(1 for s in secrets if any(s in h for h in haystack))
print(f'{len(secrets)} secrets from {files_read} files in the data folder; '
      f'{rows} rows and {len(stored)} files in the household; {found} found')
sys.exit(1 if found else 0)
