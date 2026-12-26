# =========================================================
#  NetMonitor Pro - Docker image
#  Base: Debian slim + Python 3.11 (matches the pinned Flask 2.3.x stack)
# =========================================================
FROM python:3.11-slim

LABEL org.opencontainers.image.title="NetMonitor Pro" \
      org.opencontainers.image.description="ICMP network monitoring dashboard (Flask)"

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PIP_NO_CACHE_DIR=1 \
    TZ=Asia/Dhaka \
    DATABASE_URL=sqlite:////data/nodes.db \
    UPLOAD_FOLDER=/data/uploads \
    DB_DIR=/data

# iputils-ping -> fallback path of monitor.py (_system_ping)
# tzdata/curl   -> Asia/Dhaka time + container healthcheck
RUN apt-get update \
    && apt-get install -y --no-install-recommends iputils-ping tzdata curl \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY requirements-docker.txt ./
RUN pip install --no-cache-dir -r requirements-docker.txt

COPY . .

RUN chmod +x /app/entrypoint.sh \
    && mkdir -p /data /data/uploads

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=5s --start-period=25s --retries=3 \
    CMD curl -fsS http://127.0.0.1:3000/api/stats || exit 1

ENTRYPOINT ["/app/entrypoint.sh"]

# waitress = production WSGI server, single process (so only ONE scheduler runs),
# 16 threads to serve the dashboard while pings are in flight.
CMD ["waitress-serve", "--host=0.0.0.0", "--port=3000", "--threads=16", "app:app"]
