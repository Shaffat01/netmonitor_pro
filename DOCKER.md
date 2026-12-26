# NetMonitor Pro — Docker দিয়ে চালানোর গাইড

Repo: https://github.com/Shaffat01/netmonitor_pro
Image বানানো হয়েছে: **python:3.11-slim + waitress** (production WSGI) দিয়ে, port **3000**, ডেটা থাকবে `./data/nodes.db`-তে।

---

## 1. এক নজরে চালু করা (৩টা কমান্ড)

```bash
cd netmonitor_pro
docker compose up -d --build
docker compose logs -f
```

তারপর ব্রাউজারে যান: **http://localhost:3000**

বন্ধ করতে:

```bash
docker compose down          # ডেটা ./data-তে থেকে যাবে
```

পুরো রিসেট (সব নোড ও লগ মুছে ফেলে আবার seed ডেটা আসবে):

```bash
docker compose down
rm -rf data/
docker compose up -d
```

---

## 2. কী কী ফাইল যোগ/বদল করা হয়েছে

| ফাইল | কাজ |
|---|---|
| `Dockerfile` | python:3.11-slim, `iputils-ping`, healthcheck, waitress দিয়ে সার্ভ |
| `docker-compose.yml` | port 3000, `./data` volume, `NET_RAW` capability, env দিয়ে টিউনিং |
| `entrypoint.sh` | প্রথম রানে `seed/nodes.db` থেকে ডেটাবেস কপি করে, তারপর সার্ভার চালু |
| `seed/nodes.db` | আপনার বর্তমান snapshot (297 nodes + 49,644 downtime log) |
| `requirements-docker.txt` | শুধু আসলে দরকারি package (হাল্কা image) |
| `.dockerignore` | `.git`, `data/`, `*.db` বাদ দিয়ে image ছোট রাখে |
| `app.py` (fix) | Windows-only admin escalation কোডটা Linux-এ crash করত → platform guard |
| `monitor.py` (fix) | `notify_node_down/up` ফাংশন Windows-only ছিল → Linux-এ log হিসেবে print হয় |
| `config.py` (fix) | threshold/PING সেটিংস এখন env variable থেকে পড়ে |
| `templates/base.html` (cleanup) | ভুল করে সেভ হওয়া Cloudflare challenge `<script>` বাদ দেওয়া হয়েছে |

আগের কোডের ব্যাকআপ: `app.py.orig`, `monitor.py.orig`

### কেন এই fix গুলো দরকার ছিল
- `app.py`-এর প্রথম লাইনে `ctypes.windll.shell32...` ছিল — Linux container-এ `AttributeError: module 'ctypes' has no attribute 'windll'` দিয়ে অ্যাপ সাথে সাথে মরে যেত।
- `monitor.py`-তে `notify_node_*` import করা ছিল না (ফাইলটার নামও `win_notify.pyy` — typo), তাই status change-এ NameError হতো। এখন non-Windows-এ `[ALERT] Node DOWN ...` লগে দেখাবে (docker logs-এ)।

---

## 3. ICMP / ping-এর ব্যাপার (গুরুত্বপূর্ণ)

নেটওয়ার্ক মনিটরিং টুল তাই raw socket লাগে:

```yaml
cap_add:
  - NET_RAW
```

- container **root** হিসেবে চলে + `NET_RAW` ⇒ `icmplib` privileged mode কাজ করবে (দ্রুত, 297 নোড একসাথে)।
- কোনো কারণে raw socket না পেলে কোড নিজেই `iputils-ping` দিয়ে fallback করবে (ধীর কিন্তু কাজ করবে)।

### LAN-এর ডিভাইস ping করতে পারবে কি?
ডিফল্ট bridge network + NAT দিয়েও `192.168.x.x` / `10.8.x.x` ping সাধারণত কাজ করে, কারণ container-এর ICMP হোস্ট দিয়েই বেরোয়। তবে **সবচেয়ে নিখুঁত RTT ও কম ঝামেলা** চাইলে Linux হোস্টে host-network ব্যবহার করুন:

```yaml
# docker-compose.yml
    # ports:  --- সরিয়ে দিন
    network_mode: host
```
(তখন `http://<host-ip>:3000` দিয়ে ঢুকবেন। Docker Desktop / Windows / Mac-এ `network_mode: host` কাজ করে না — ওখানে bridge-ই রাখুন।)

---

## 4. সেটিংস বদলানো (rebuild ছাড়াই)

`docker-compose.yml`-এর `environment:` এ বদলে `docker compose up -d` দিন:

```yaml
PING_INTERVAL: "10"        # প্রতি কত সেকেন্ডে সব নোড ping হবে
PING_TIMEOUT: "1"
PING_COUNT: "4"            # প্রতি নোডে কতগুলো ping
MAX_CONCURRENT_PINGS: "250"
FAIL_THRESHOLD: "3"        # ৩ বার fail = Node Down
SUCCESS_THRESHOLD: "2"     # ২ বার success = Node Up
SECRET_KEY: "নিজের-সিক্রেট"
```

---

## 5. ডেটা কোথায় থাকে

- হোস্টে: `./data/nodes.db` (SQLite WAL mode)
- `data/` ফোল্ডার মুছলে বা নতুন মেশিনে নিলে — প্রথম রানে আবার `seed/nodes.db` (297 নোড) কপি হয়ে যাবে।
- ব্যাকআপ: `docker compose down` → `cp data/nodes.db backup-$(date +%F).db`
  (চলন্ত অবস্থায় কপি করলে `-wal`/`-shm` ফাইলও সাথে নিন, নইলে নতুন লগগুলো বাদ পড়তে পারে।)

Mac/Windows-এ bind mount-এ SQLite ধীর মনে হলে named volume ব্যবহার করতে পারেন:

```yaml
    volumes:
      - netmonitor_data:/data
volumes:
  netmonitor_data:
```

---

## 6. সমস্যা হলে

| লক্ষণ | সমাধান |
|---|---|
| সব নোড `Node Down` | container থেকে LAN পৌঁছাচ্ছে না। টেস্ট: `docker compose exec netmonitor ping -c 2 192.168.159.249` |
| `Root privileges are required to create the socket` | `cap_add: NET_RAW` আছে কিনা দেখুন, অথবা `PING_PRIVILEGED: "false"` করে non-privileged চেষ্টা করুন |
| `port is already allocated` | 3000 port অন্য কিছু ব্যবহার করছে — compose-এ `"3001:3000"` করে দিন |
| ড্যাশবোর্ড খোলে কিন্তু আইকন/ফন্ট নেই | Font Awesome ও Google Fonts CDN থেকে আসে; অফিস নেটওয়ার্কে ইন্টারনেট ব্লক থাকলে আইকন দেখাবে না |
| লগ দেখতে | `docker compose logs -f --tail=100` |
| হেলথ চেক ফেল | `docker inspect --format '{{.State.Health.Status}}' netmonitor-pro` |

---

## 7. ছোট নোট

- এই workspace-এ Docker ইনস্টল নেই, তাই **image build টা এখানে চালানো যায়নি**। যা টেস্ট করা হয়েছে: patched কোড + `entrypoint.sh` + waitress সার্ভার লোকালি চালিয়ে `/`, `/logs`, `/api/stats`, `/api/nodes`, `/api/logs` — সব 200 OK এবং seed ডেটাবেসের 297 নোড ঠিকঠাক লোড হয়েছে, ping cycle ও status-change লগিং কাজ করেছে। আপনার মেশিনে `docker compose up -d --build` দিলেই হবে।
- একই container-এ শুধু **একটা** scheduler চালানোর জন্য waitress single-process ব্যবহার করা হয়েছে — gunicorn দিয়ে `--workers 2+` করলে দুইবার ping হবে, তাই করবেন না।
- `pysnmp`, `pandas`, `plotly`, `plyer`, `openpyxl` কোডে কোথাও import হয় না, তাই image হাল্কা রাখতে বাদ দেওয়া হয়েছে (`requirements-docker.txt`)। ওগুলো লাগলে `requirements.txt` ব্যবহার করতে পারেন।
