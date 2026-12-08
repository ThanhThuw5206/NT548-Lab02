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

## Chạy bằng Docker Compose

Cài Docker hỗ trợ Linux containers và Compose. Chạy từ gốc repo.

```powershell
docker compose -f services/compose.yaml up -d --build --wait
Invoke-RestMethod 'http://localhost:8081/quote?product_id=notebook&quantity=2'
docker compose -f services/compose.yaml down
```

## Triển khai lên Kubernetes bằng kind

Cài kind và `kubectl` tương thích với phiên bản Kubernetes. Repo dùng kind v0.31.0 và Kubernetes v1.35.0. Từ gốc repo, tạo cụm và đưa hai image Docker vào cụm. [Tài liệu kind](https://kind.sigs.k8s.io/docs/user/quick-start/)

```powershell
kind create cluster --name nt548-lab02 --wait 120s
$env:IMAGE_TAG = 'local'
docker compose -f services/compose.yaml build
kind load docker-image nt548-products:local nt548-orders:local --name nt548-lab02
kubectl --context kind-nt548-lab02 apply -k k8s
kubectl --context kind-nt548-lab02 -n nt548-lab02 rollout status deployment/products --timeout=180s
kubectl --context kind-nt548-lab02 -n nt548-lab02 rollout status deployment/orders --timeout=180s
kubectl --context kind-nt548-lab02 -n nt548-lab02 get deployments,pods,svc
kubectl --context kind-nt548-lab02 -n nt548-lab02 port-forward svc/orders 8081:8081
```

Trong một cửa sổ khác, chạy `Invoke-RestMethod 'http://localhost:8081/quote?product_id=notebook&quantity=2'`. Kết quả `total_vnd: 50000` xác nhận `orders` gọi được `products` qua Kubernetes Service.
