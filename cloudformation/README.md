# Câu 2 · Hạ tầng AWS bằng CloudFormation

Template [`network.yaml`](network.yaml) dựng VPC với subnet public và private trong cùng một Availability Zone. Public route table đi qua Internet Gateway. Private route table đi qua NAT Gateway có Elastic IP. EC2 nằm trong private subnet và dùng Session Manager qua HTTPS.

Các giá trị mặc định lấy từ cấu hình minh họa của Câu 1. Đối chiếu với Bài 1 trước khi triển khai. Chọn Region và Availability Zone, sau đó kiểm tra các tham số CIDR, AMI và loại EC2. Nếu chỉ định `AmiId`, kiểm tra cả tên root device và SSM Agent trên AMI đó.

## Kiểm tra template

Chạy từ gốc repo với Python 3.12.

```powershell
python -m pip install -r cloudformation/requirements-ci.txt
cfn-lint --regions ap-southeast-1 --template cloudformation/network.yaml cloudformation/pipeline.yaml
```

## Tạo CodeCommit và CodePipeline

Pipeline lấy commit từ CodeCommit, chạy `cfn-lint` và TaskCat trong CodeBuild, rồi dùng artifact từ build để cập nhật stack mạng. TaskCat triển khai stack thử trong cùng Region và thu dọn sau kiểm thử. CodePipeline dừng trước Deploy nếu Build thất bại.

Cài AWS CLI v2, Git và `git-remote-codecommit`. Các lệnh dưới đây dùng AWS CLI profile mặc định đã đăng nhập và thư mục repo GitHub được clone về máy. Nếu dùng named profile, đặt `AWS_PROFILE` tương ứng và dùng URL HTTPS (GRC) từ CodeCommit Console. Thay Region, AZ và các giá trị trong [`network.parameters.json`](network.parameters.json) bằng thông số Bài 1.

```powershell
$labRegion = 'ap-southeast-1'
$labZone = 'ap-southeast-1a'
$labCodeCommitRepo = 'nt548-lab02'
$labPipeline = 'nt548-lab02-cfn-pipeline'
$labNetworkStack = 'nt548-lab02-cfn-network'

aws sts get-caller-identity
aws codecommit create-repository --region $labRegion --repository-name $labCodeCommitRepo
python -m pip install git-remote-codecommit
git remote add codecommit "codecommit::$($labRegion)://$labCodeCommitRepo"
git push codecommit main:main
```

Chạy `create-repository` và `git remote add` một lần. Nếu dùng repo đã có sẵn, xác nhận tên repo, nhánh và Region trước khi push. Kiểm tra `main` trên CodeCommit có `cloudformation/buildspec.yml`. GitHub vẫn là repo dùng để nộp bài. [Kết nối CodeCommit](https://docs.aws.amazon.com/codecommit/latest/userguide/setting-up-git-remote-codecommit.html)

Tài khoản bootstrap cần quyền tạo stack CloudFormation và các tài nguyên IAM, S3, Logs, CodeBuild, CodePipeline và EventBridge của stack. Template tự tạo các role cho pipeline, stack mạng và EC2 Session Manager. Khi cập nhật cấu hình pipeline, chạy lại cùng lệnh `deploy`.

```powershell
aws cloudformation deploy --region $labRegion --stack-name $labPipeline --template-file cloudformation/pipeline.yaml --capabilities CAPABILITY_IAM --parameter-overrides "RepositoryName=$labCodeCommitRepo" "BranchName=main" "NetworkAvailabilityZone=$labZone" "NetworkStackName=$labNetworkStack" --no-fail-on-empty-changeset
aws codepipeline get-pipeline-state --region $labRegion --name $labPipeline
```

Nếu chưa có lần chạy sau khi tạo pipeline, chạy `aws codepipeline start-pipeline-execution --region $labRegion --name $labPipeline`. Với các lần sau, commit thay đổi giá trị `NamePrefix` trong `network.parameters.json` rồi push `main` lên CodeCommit. EventBridge sẽ khởi động pipeline cho đúng commit. [CodeCommit và EventBridge](https://docs.aws.amazon.com/codepipeline/latest/userguide/pipelines-trigger-source-repo-changes-cfn.html)

Trong CodeBuild, xác nhận cả `cfn-lint` và TaskCat đều chạy thành công. Báo cáo TaskCat có trong `BuildArtifact` cùng template mạng và bộ tham số đã kiểm thử. Trong CodePipeline, lưu execution ID, commit SHA và kết quả Source/Build/Deploy để đưa vào báo cáo.

## Kiểm tra hạ tầng trên AWS

1. Trong CloudFormation, mở tab **Outputs** của stack mạng để lấy VPC, route table, NAT Gateway và instance ID.
2. Trong VPC Console, xác nhận `0.0.0.0/0` của public subnet trỏ tới Internet Gateway. Route tương ứng của private subnet phải trỏ tới NAT Gateway có trạng thái `Available`.
3. Trong EC2 Console, kiểm tra instance đang chạy, không có public IPv4 và dùng Security Group của stack. Kết nối bằng Session Manager rồi chạy `curl -fsS https://checkip.amazonaws.com`. Kết quả phải khớp với `NatPublicIp`.

## Dọn tài nguyên

Chờ pipeline hoàn tất trước khi dọn. Dừng các lần push lên nhánh CodeCommit đang theo dõi. Xóa stack mạng và kiểm tra các stack `tCaT-nt548-lab02-cfn-network-*` đã được dọn trước khi xóa stack pipeline, vì role dùng để xóa hạ tầng nằm trong stack pipeline.

```powershell
aws cloudformation delete-stack --region $labRegion --stack-name $labNetworkStack
aws cloudformation wait stack-delete-complete --region $labRegion --stack-name $labNetworkStack
aws cloudformation describe-stacks --region $labRegion --stack-name $labPipeline --query "Stacks[0].Outputs[?OutputKey=='ArtifactBucketName'].OutputValue" --output text
aws cloudformation delete-stack --region $labRegion --stack-name $labPipeline
aws cloudformation wait stack-delete-complete --region $labRegion --stack-name $labPipeline
```

Bucket artifact được giữ lại sau khi xóa stack để có thể lấy báo cáo. Sau khi lưu minh chứng, có thể dọn bucket đó và repo CodeCommit dành riêng cho lab. Kiểm tra NAT Gateway và Elastic IP của stack mạng đã được giải phóng. [Giá Amazon VPC](https://aws.amazon.com/vpc/pricing/)
