import json
import threading
import unittest
from contextlib import contextmanager
from http.server import ThreadingHTTPServer
from urllib.error import HTTPError
from urllib.request import urlopen

from services.common.http_json import JsonHandler
from services.orders.app import OrdersHandler
from services.products.app import ProductsHandler


@contextmanager
def running(handler):
    with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
        worker = threading.Thread(target=server.serve_forever, args=(0.01,))
        worker.start()
        try:
            yield f"http://127.0.0.1:{server.server_port}"
        finally:
            server.shutdown()
            worker.join()


def get(url):
    try:
        response = urlopen(url, timeout=3)
    except HTTPError as error:
        response = error
    with response:
        return response.status, json.load(response)


def orders_with(products_url):
    return type("TestOrdersHandler", (OrdersHandler,), {"products_url": products_url})


class BrokenProductsHandler(JsonHandler):
    def do_GET(self):
        self.send_json(200, {"unit_price_vnd": "bad"})


class FailingProductsHandler(JsonHandler):
    def do_GET(self):
        self.send_json(503, {"error": "unavailable"})


class MicroservicesTests(unittest.TestCase):
    def test_catalog(self):
        with running(ProductsHandler) as products:
            self.assertEqual(get(products + "/health"), (200, {"status": "ok", "service": "products"}))
            self.assertEqual(len(get(products + "/products")[1]), 2)
            self.assertEqual(get(products + "/products/notebook")[1]["unit_price_vnd"], 25000)
            self.assertEqual(get(products + "/products/unknown")[0], 404)

    def test_quote_uses_live_products_service(self):
        with running(ProductsHandler) as products, running(orders_with(products)) as orders:
            self.assertEqual(get(orders + "/health"), (200, {"status": "ok", "service": "orders"}))
            self.assertEqual(
                get(orders + "/quote?product_id=notebook&quantity=2"),
                (200, {"product_id": "notebook", "quantity": 2, "unit_price_vnd": 25000, "total_vnd": 50000}),
            )
            self.assertEqual(get(orders + "/quote?product_id=unknown&quantity=1")[0], 404)

    def test_invalid_requests(self):
        with running(OrdersHandler) as orders:
            for query in ("", "product_id=../x&quantity=1", "product_id=pencil&quantity=0", "product_id=pencil&quantity=1&quantity=2"):
                with self.subTest(query=query):
                    self.assertEqual(get(orders + "/quote?" + query)[0], 400)
            self.assertEqual(get(orders + "/missing")[0], 404)

    def test_invalid_or_unavailable_catalog(self):
        for handler in (BrokenProductsHandler, FailingProductsHandler):
            with self.subTest(handler=handler), running(handler) as products, running(orders_with(products)) as orders:
                self.assertEqual(
                    get(orders + "/quote?product_id=pencil&quantity=1"),
                    (502, {"error": "catalog_unavailable"}),
                )
