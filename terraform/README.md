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

## Chạy bằng GitHub Actions

1. Trong IAM, thêm OIDC provider `https://token.actions.githubusercontent.com` với audience `sts.amazonaws.com`. Tạo IAM role cho GitHub Actions và dùng [trust policy mẫu](oidc-trust-policy.example.json) sau khi thay `<AWS_ACCOUNT_ID>`. Policy chỉ cho workflow chạy từ nhánh `main` của repo này assume role. GitHub đưa ID của chủ sở hữu và repo vào giá trị `sub`. [Tài liệu GitHub OIDC](https://docs.github.com/en/actions/reference/security/oidc#immutable-subject-claims)
2. Cấp cho role triển khai quyền đọc và thay đổi tài nguyên VPC/EC2 của bài lab, `ssm:GetParameter` cho AMI công khai mặc định, và `iam:PassRole` giới hạn ở role EC2 dùng cho Session Manager. Với S3, cấp `s3:ListBucket`, `s3:GetObject` và `s3:PutObject` cho state theo phạm vi bucket và key của lab, cộng `s3:DeleteObject` cho file `.tflock`. [Quyền S3 backend](https://developer.hashicorp.com/terraform/language/backend/s3#permissions-required)
3. Trong GitHub, vào **Settings → Secrets and variables → Actions → Variables**, rồi thêm các biến cấp repo dưới đây.

| Biến | Giá trị |
| --- | --- |
| `AWS_ROLE_ARN` | ARN của IAM role dùng cho GitHub Actions |
| `TF_STATE_BUCKET` | Tên S3 bucket chứa state |
| `TF_STATE_REGION` | Region của S3 bucket |
| `TF_INPUTS_JSON` | JSON chứa biến Terraform theo Bài 1 |
| `TF_DEPLOY_ENABLED` | Đặt thành `true` để các thay đổi Terraform trên `main` tự triển khai |

Ví dụ `TF_INPUTS_JSON`. Thay thông số theo Bài 1 và dùng tên instance profile đã tạo.

```json
{
  "aws_region": "ap-southeast-1",
  "availability_zone": "ap-southeast-1a",
  "instance_profile_name": "nt548-lab02-ec2-ssm",
  "vpc_cidr": "10.0.0.0/16",
  "public_subnet_cidr": "10.0.1.0/24",
  "private_subnet_cidr": "10.0.2.0/24",
  "instance_type": "t3.micro"
}
```

Pull request chạy `fmt`, `validate` và Checkov. Để chạy lần đầu sau khi đặt các biến AWS, vào **Actions → Terraform - Cau 1 → Run workflow**, chọn `main` và xem log của từng job. Job triển khai tạo một plan và apply chính plan đó. Dùng cùng key `nt548/lab02/cau1/terraform.tfstate` khi cần xem output hoặc dọn tài nguyên từ máy cá nhân.

## Kiểm tra sau triển khai

1. Chạy `terraform -chdir=terraform output` để lấy ID của VPC, route tables, NAT Gateway và EC2.
2. Trong AWS Console, kiểm tra route mặc định của public subnet trỏ tới Internet Gateway. Route mặc định của private subnet phải trỏ tới NAT Gateway ở trạng thái `Available`. EC2 phải ở trạng thái `running` và không có public IPv4.
3. Trong EC2 Console, chọn instance rồi mở **Connect → Session Manager**. Chạy `curl -fsS https://checkip.amazonaws.com`. Kết quả phải bằng giá trị `nat_public_ip` trong Terraform output. Nếu Session Manager chưa kết nối được, kiểm tra instance profile và chờ SSM Agent đăng ký.

Để dọn tài nguyên, dùng đúng AWS account và state đã triển khai rồi chạy `terraform -chdir=terraform destroy`. Kiểm tra NAT Gateway và Elastic IP đã được giải phóng. NAT Gateway, EC2, public IPv4 và chế độ EC2 detailed monitoring có thể phát sinh phí.

Mã có một ngoại lệ Checkov `CKV2_AWS_11` cho VPC Flow Logs. Bài lab ngắn hạn dùng kiểm tra HTTPS qua Session Manager để đối chiếu đường ra qua NAT.
