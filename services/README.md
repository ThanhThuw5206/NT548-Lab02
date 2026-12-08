# Câu 3 · CI/CD cho ứng dụng microservices

Ứng dụng có hai dịch vụ Python. `products` cung cấp danh mục và đơn giá. `orders` gọi API của `products` qua HTTP để tính tổng tiền theo số lượng. Cả hai trả trạng thái ở `/health`.

| Dịch vụ | Endpoint | Kết quả |
| --- | --- | --- |
| `products` | `GET /products` | Danh mục sản phẩm |
| `products` | `GET /products/notebook` | Đơn giá 25.000 VND |
| `orders` | `GET /quote?product_id=notebook&quantity=2` | Tổng tiền 50.000 VND |

## Chạy bằng Python

Chạy kiểm thử từ gốc repo với Python 3.12.

```powershell
python -m unittest discover -s tests -v
```

Để chạy trực tiếp, mở hai cửa sổ PowerShell ở gốc repo. Chạy `python -m services.products.app` trong cửa sổ thứ nhất và `python -m services.orders.app` trong cửa sổ thứ hai. Kiểm tra từ cửa sổ thứ ba.

```powershell
Invoke-RestMethod http://localhost:8080/products/notebook
Invoke-RestMethod 'http://localhost:8081/quote?product_id=notebook&quantity=2'
```
