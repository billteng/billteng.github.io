import time
import threading

class TTLCache:
    def __init__(self):
        self.store = {}
        self.lock = threading.Lock()

    def set(self, key, value, ttl=None):
          with self.lock:
               expiry = time.time() + ttl if ttl else None
               self.store[key] = (value, expiry)

    def get(self, key):
          with self.lock:
               if key not in self.store:
                    return None

               (value, expiry) = self.store[key]

               if expiry and time.time() > expiry:
                    del self.store[key]
                    return None

               return value

    def delete(self, key):
          with self.lock:
               if key in self.store:
                    del self.store[key]

# Use Case example
kv = TTLCache()
key = 'session_id'
kv.set(key, 'abc123', ttl=2)
value = kv.get(key)
print(f'key:{key}, value: {value}')

time.sleep(3)
value = kv.get(key)
print(f'after sleep 3 seconds, key:{key}, value: {value}')
