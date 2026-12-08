import os
from http import HTTPStatus
from urllib.parse import urlsplit

from services.common.http_json import JsonHandler, serve

PRODUCTS = {
    "pencil": {"id": "pencil", "name": "Pencil", "unit_price_vnd": 5000},
    "notebook": {"id": "notebook", "name": "Notebook", "unit_price_vnd": 25000},
}


class ProductsHandler(JsonHandler):
    def do_GET(self):
        path = urlsplit(self.path).path
        if path == "/health":
            self.send_json(HTTPStatus.OK, {"status": "ok", "service": "products"})
            return

        if path == "/products":
            self.send_json(HTTPStatus.OK, list(PRODUCTS.values()))
            return

        prefix, separator, product_id = path.rpartition("/")
        if separator and prefix == "/products" and product_id in PRODUCTS:
            self.send_json(HTTPStatus.OK, PRODUCTS[product_id])
            return

        self.send_json(HTTPStatus.NOT_FOUND, {"error": "not_found"})


if __name__ == "__main__":
    serve(ProductsHandler, int(os.environ.get("PORT", "8080")))
