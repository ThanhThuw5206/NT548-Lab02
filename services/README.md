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

## Chạy pipeline Jenkins và SonarQube

1. Tạo cụm kind theo bước trên. Jenkins kết nối với cụm `nt548-lab02` qua Docker network `kind`. Kiểm tra Docker có đủ RAM cho Jenkins, PostgreSQL, SonarQube và Kubernetes. Nếu SonarQube báo lỗi Elasticsearch khi khởi động, kiểm tra các giới hạn của máy Docker theo tài liệu. [Yêu cầu SonarQube Community Build](https://docs.sonarsource.com/sonarqube-community-build/server-installation/server-host-requirements)
2. Từ gốc repo, sao chép `ci/.env.example` thành `ci/.env`. Đặt mật khẩu cơ sở dữ liệu cục bộ và điền số nhóm của Docker socket vào `DOCKER_GID`. Lệnh dưới đây in số nhóm từ Docker engine. Jenkins cần quyền sử dụng socket để build image và nạp chúng vào kind.

   ```powershell
   Copy-Item ci/.env.example ci/.env
   docker run --rm -v /var/run/docker.sock:/var/run/docker.sock alpine:3.22 stat -c '%g' /var/run/docker.sock
   docker compose --env-file ci/.env -f ci/compose.yaml up -d --build
   docker compose --env-file ci/.env -f ci/compose.yaml exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword
   ```

3. Mở Jenkins tại `http://localhost:8080`, dùng mật khẩu khởi tạo để hoàn thành wizard. Mở SonarQube tại `http://localhost:9000`, đăng nhập `admin/admin` lần đầu và đổi mật khẩu. Tạo một local project với project key `nt548-lab02-microservices`, rồi tạo project analysis token.
4. Trong Jenkins, thêm credential loại **Secret text** với ID `sonarqube-token` và giá trị là token SonarQube. Tạo job dạng **Pipeline → Pipeline script from SCM → Git**, đặt URL repo GitHub, nhánh `*/main` và Script Path `Jenkinsfile`. Chọn **Build Now**. Có thể bật **Poll SCM** với lịch `H/5 * * * *` nếu muốn Jenkins tự chạy khi `main` có commit mới.
5. Kiểm tra Jenkins đã chạy Test, SonarQube quality gate, Docker smoke test và Kubernetes rollout. SonarScanner chờ kết quả quality gate và dừng pipeline nếu phân tích không đạt. Jenkins gắn tag image theo commit SHA, nạp thẳng hai image vào kind rồi kiểm thử endpoint báo giá sau rollout. [Tham số SonarScanner](https://docs.sonarsource.com/sonarqube-community-build/analyzing-source-code/analysis-parameters/parameters-not-settable-in-ui)

Lưu Jenkins Console Output, báo cáo `coverage.xml`, trạng thái quality gate trên SonarQube và phản hồi báo giá trên Kubernetes.

```powershell
docker compose --env-file ci/.env -f ci/compose.yaml down
kind delete cluster --name nt548-lab02
```
