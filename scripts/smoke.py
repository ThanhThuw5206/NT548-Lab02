import json
import sys
from urllib.request import urlopen


def get_json(base_url, path):
    with urlopen(base_url + path, timeout=5) as response:
        return json.load(response)


def main(base_url):
    health = get_json(base_url, "/health")
    if health != {"status": "ok", "service": "orders"}:
        raise SystemExit(f"Orders health check failed: {health}")

    quote = get_json(base_url, "/quote?product_id=notebook&quantity=2")
    expected = {
        "product_id": "notebook",
        "quantity": 2,
        "unit_price_vnd": 25000,
        "total_vnd": 50000,
    }
    if quote != expected:
        raise SystemExit(f"Unexpected order quote: {quote}")
    print(json.dumps(quote))


if __name__ == "__main__":
    main(sys.argv[1].rstrip("/"))
