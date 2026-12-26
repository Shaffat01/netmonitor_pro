import os

basedir = os.path.abspath(os.path.dirname(__file__))


def _int_env(name, default):
    try:
        return int(os.environ.get(name, default))
    except (TypeError, ValueError):
        return default


def _bool_env(name, default):
    value = os.environ.get(name)
    if value is None:
        return default
    return value.strip().lower() in ('1', 'true', 'yes', 'on')


class Config:
    SECRET_KEY = os.environ.get('SECRET_KEY') or 'network-monitor-secret-key-2024'
    SQLALCHEMY_DATABASE_URI = os.environ.get('DATABASE_URL') or \
        'sqlite:///' + os.path.join(basedir, 'nodes.db')
    SQLALCHEMY_TRACK_MODIFICATIONS = False
    UPLOAD_FOLDER = os.environ.get('UPLOAD_FOLDER') or os.path.join(basedir, 'uploads')
    MAX_CONTENT_LENGTH = 16 * 1024 * 1024

    # ============ POLLING SETTINGS ============
    PING_INTERVAL = _int_env('PING_INTERVAL', 10)      # seconds between full cycles
    PING_TIMEOUT = _int_env('PING_TIMEOUT', 1)
    PING_COUNT = _int_env('PING_COUNT', 4)
    PING_PRIVILEGED = _bool_env('PING_PRIVILEGED', True)
    MAX_CONCURRENT_PINGS = _int_env('MAX_CONCURRENT_PINGS', 250)

    # ============ FLAP PROTECTION ============
    FAIL_THRESHOLD = _int_env('FAIL_THRESHOLD', 3)      # 3 fails = DOWN
    SUCCESS_THRESHOLD = _int_env('SUCCESS_THRESHOLD', 2)  # 2 successes = UP

    # Warning thresholds (need consecutive checks too)
    WARNING_PACKET_LOSS = _int_env('WARNING_PACKET_LOSS', 75)   # >75% loss = Warning
    WARNING_THRESHOLD = _int_env('WARNING_THRESHOLD', 3)

    SCHEDULER_API_ENABLED = True

    # ============ DATABASE SETTINGS ============
    SQLALCHEMY_ENGINE_OPTIONS = {
        'pool_size': 20,
        'max_overflow': 30,
        'pool_pre_ping': True,
        'pool_recycle': 300,
        'connect_args': {
            'timeout': 30,
            'check_same_thread': False
        }
    }
