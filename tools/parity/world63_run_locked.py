from world23_capture_lock import capture_lock
from run_case import main

if __name__ == "__main__":
    with capture_lock("world63-strict-six-gates", wait_seconds=1800):
        raise SystemExit(main())
