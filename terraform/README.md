# Câu 1 · Hạ tầng AWS bằng Terraform

EC2 nằm trong private subnet và chỉ mở chiều ra TCP 443. Private route table gửi lưu lượng Internet tới NAT Gateway. NAT Gateway dùng Elastic IP trong public subnet có đường ra Internet Gateway. Kết nối vào EC2 qua Systems Manager Session Manager.

Các giá trị minh họa là Region `ap-southeast-1`, AZ `ap-southeast-1a`, VPC `10.0.0.0/16`, public subnet `10.0.1.0/24`, private subnet `10.0.2.0/24` và EC2 `t3.micro`. Đối chiếu Region, AZ, CIDR, subnet, cấu hình EC2 và rule Security Group với Bài 1 trước khi triển khai. Đặt `availability_zone` theo AZ thực tế và khai báo `ami_id` nếu cần dùng một AMI cụ thể.

## Chuẩn bị trên AWS

1. Cài Terraform 1.14.6 và AWS CLI v2. Đăng nhập tài khoản AWS dùng cho lab rồi chạy `aws sts get-caller-identity` để kiểm tra tài khoản đang hoạt động.
2. Tạo S3 bucket dành cho Terraform state. Bật Block Public Access, Versioning và mã hóa mặc định. Terraform dùng file `.tflock` trong cùng bucket để khóa state.
3. Tạo một IAM role với use case **EC2** và policy `AmazonSSMManagedInstanceCore`. Nếu tạo role qua IAM Console, use case EC2 cũng tạo instance profile cùng tên. Điền tên instance profile vào `instance_profile_name`. Người chạy Terraform cần quyền `iam:PassRole` trên role này.

## Chạy từ máy cá nhân

Chạy từ gốc repo trong PowerShell. Sau khi sao chép hai file mẫu, chỉnh thông số trước khi chạy `init` và `plan`.

```powershell
Copy-Item terraform/backend.hcl.example terraform/backend.hcl
Copy-Item terraform/terraform.tfvars.example terraform/terraform.tfvars
terraform -chdir=terraform init -reconfigure -backend-config=backend.hcl
terraform -chdir=terraform fmt -check
terraform -chdir=terraform validate
terraform -chdir=terraform plan -out=lab.tfplan
terraform -chdir=terraform show lab.tfplan
terraform -chdir=terraform apply lab.tfplan
```

## Kiểm tra sau triển khai

1. Chạy `terraform -chdir=terraform output` để lấy ID của VPC, route tables, NAT Gateway và EC2.
2. Trong AWS Console, kiểm tra route mặc định của public subnet trỏ tới Internet Gateway. Route mặc định của private subnet phải trỏ tới NAT Gateway ở trạng thái `Available`. EC2 phải ở trạng thái `running` và không có public IPv4.
3. Trong EC2 Console, chọn instance rồi mở **Connect → Session Manager**. Chạy `curl -fsS https://checkip.amazonaws.com`. Kết quả phải bằng giá trị `nat_public_ip` trong Terraform output. Nếu Session Manager chưa kết nối được, kiểm tra instance profile và chờ SSM Agent đăng ký.

Để dọn tài nguyên, dùng đúng AWS account và state đã triển khai rồi chạy `terraform -chdir=terraform destroy`. Kiểm tra NAT Gateway và Elastic IP đã được giải phóng. NAT Gateway, EC2, public IPv4 và chế độ EC2 detailed monitoring có thể phát sinh phí.

Mã có một ngoại lệ Checkov `CKV2_AWS_11` cho VPC Flow Logs. Bài lab ngắn hạn dùng kiểm tra HTTPS qua Session Manager để đối chiếu đường ra qua NAT.
