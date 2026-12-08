import json
import os
import re
from http import HTTPStatus
from urllib.error import HTTPError, URLError
from urllib.parse import parse_qs, urlsplit
from urllib.request import urlopen

from services.common.http_json import JsonHandler, serve


def read_quote_query(query):
    values = parse_qs(query, keep_blank_values=True)
    product_ids = values.get("product_id", [])
    quantities = values.get("quantity", [])
    if len(product_ids) != 1 or len(quantities) != 1:
        raise ValueError("Provide one product_id and one quantity.")
    if not re.fullmatch(r"[a-z0-9-]{1,40}", product_ids[0]):
        raise ValueError("Invalid product_id.")
    if not re.fullmatch(r"[1-9][0-9]{0,2}", quantities[0]):
        raise ValueError("Quantity must be between 1 and 999.")
    return product_ids[0], int(quantities[0])


def get_unit_price(products_url, product_id):
    url = f"{products_url.rstrip('/')}/products/{product_id}"
    with urlopen(url, timeout=3) as response:
        product = json.load(response)
    price = product["unit_price_vnd"]
    if type(price) is not int or price < 0:
        raise ValueError("Invalid catalog price.")
    return price


class OrdersHandler(JsonHandler):
    products_url = os.environ.get("PRODUCTS_URL", "http://127.0.0.1:8080")

    def do_GET(self):
        url = urlsplit(self.path)
        if url.path == "/health":
            self.send_json(HTTPStatus.OK, {"status": "ok", "service": "orders"})
            return
        if url.path != "/quote":
            self.send_json(HTTPStatus.NOT_FOUND, {"error": "not_found"})
            return

        try:
            product_id, quantity = read_quote_query(url.query)
        except ValueError as error:
            self.send_json(HTTPStatus.BAD_REQUEST, {"error": str(error)})
            return

        try:
            price = get_unit_price(self.products_url, product_id)
        except HTTPError as error:
            error.close()
            if error.code == HTTPStatus.NOT_FOUND:
                self.send_json(HTTPStatus.NOT_FOUND, {"error": "product_not_found"})
            else:
                self.send_json(HTTPStatus.BAD_GATEWAY, {"error": "catalog_unavailable"})
        except (URLError, TimeoutError, KeyError, TypeError, ValueError):
            self.send_json(HTTPStatus.BAD_GATEWAY, {"error": "catalog_unavailable"})
        else:
            self.send_json(
                HTTPStatus.OK,
                {
                    "product_id": product_id,
                    "quantity": quantity,
                    "unit_price_vnd": price,
                    "total_vnd": price * quantity,
                },
            )


if __name__ == "__main__":
    serve(OrdersHandler, int(os.environ.get("PORT", "8081")))
