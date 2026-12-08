# Câu 2 · Hạ tầng AWS bằng CloudFormation

Template [`network.yaml`](network.yaml) dựng VPC với subnet public và private trong cùng một Availability Zone. Public route table đi qua Internet Gateway. Private route table đi qua NAT Gateway có Elastic IP. EC2 nằm trong private subnet và dùng Session Manager qua HTTPS.

Các giá trị mặc định lấy từ cấu hình minh họa của Câu 1. Đối chiếu với Bài 1 trước khi triển khai. Chọn Region và Availability Zone, sau đó kiểm tra các tham số CIDR, AMI và loại EC2. Nếu chỉ định `AmiId`, kiểm tra cả tên root device và SSM Agent trên AMI đó.

## Kiểm tra template

Chạy từ gốc repo với Python 3.12.

```powershell
python -m pip install cfn-lint
cfn-lint --template cloudformation/network.yaml
```

## Kiểm tra hạ tầng trên AWS

1. Trong CloudFormation, mở tab **Outputs** của stack mạng để lấy VPC, route table, NAT Gateway và instance ID.
2. Trong VPC Console, xác nhận `0.0.0.0/0` của public subnet trỏ tới Internet Gateway. Route tương ứng của private subnet phải trỏ tới NAT Gateway có trạng thái `Available`.
3. Trong EC2 Console, kiểm tra instance đang chạy, không có public IPv4 và dùng Security Group của stack. Kết nối bằng Session Manager rồi chạy `curl -fsS https://checkip.amazonaws.com`. Kết quả phải khớp với `NatPublicIp`.
