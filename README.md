# AWS High Availability Architecture with Terraform

Dự án triển khai hạ tầng web **High Availability (HA)** trên AWS bằng **Terraform** theo cấu trúc modular, kết hợp **Multi-AZ VPC**, **Application Load Balancer (ALB)**, **Auto Scaling Group (ASG)** chạy ứng dụng Django bằng Docker, quản trị không cần SSH qua **AWS SSM Session Manager**, và kịch bản kiểm thử tải bằng **Apache JMeter**.

---

## Kiến trúc hệ thống (Architecture Diagram)

```mermaid
flowchart TB
    User["User / JMeter Load Test"]
    SSM["AWS SSM Session Manager"]
    CW["CloudWatch Alarm (CPU > 40%)"]

    subgraph AWS["AWS Cloud (Region: us-east-1)"]
        IGW["Internet Gateway"]

        subgraph VPC["VPC (10.0.0.0/16)"]
            subgraph AZ1["Availability Zone 1"]
                subgraph Pub1["Public Subnet 1 (10.0.1.0/24)"]
                    ALB1["ALB Node 1"]
                    NAT1["NAT Gateway 1 + EIP"]
                end
                subgraph Priv1["Private Subnet 1 (10.0.3.0/24)"]
                    EC2_1["EC2 (t3.micro) - Docker Django :80"]
                end
            end

            subgraph AZ2["Availability Zone 2"]
                subgraph Pub2["Public Subnet 2 (10.0.2.0/24)"]
                    ALB2["ALB Node 2"]
                    NAT2["NAT Gateway 2 + EIP"]
                end
                subgraph Priv2["Private Subnet 2 (10.0.4.0/24)"]
                    EC2_2["EC2 (t3.micro) - Docker Django :80"]
                end
            end

            TG["ALB Target Group (HTTP :80)"]
            ASG["Auto Scaling Group (min: 1 | desired: 2 | max: 5)"]
        end
    end

    User -->|"HTTP :80"| IGW
    IGW --> ALB1
    IGW --> ALB2
    ALB1 --> TG
    ALB2 --> TG
    TG -->|"SG: ALB Only (:80)"| EC2_1
    TG -->|"SG: ALB Only (:80)"| EC2_2

    EC2_1 -.->|"Outbound Internet"| NAT1
    EC2_2 -.->|"Outbound Internet"| NAT2
    NAT1 -.-> IGW
    NAT2 -.-> IGW

    ASG -.->|"Manages"| EC2_1
    ASG -.->|"Manages"| EC2_2
    CW -->|"Target Tracking Scale Out / In"| ASG
    SSM -.->|"IAM Instance Profile (No Port 22)"| EC2_1
    SSM -.->|"IAM Instance Profile (No Port 22)"| EC2_2
```

---

## Điểm nổi bật của kiến trúc

- **High Availability Multi-AZ:** Triển khai đồng đều trên **2 Availability Zones**; mỗi AZ có **1 NAT Gateway & 1 Private Route Table riêng**, loại bỏ *Single Point of Failure* và tránh phí truyền dữ liệu *cross-AZ*.
- **Bảo mật theo lớp (Defense in Depth):**
  - EC2 đặt hoàn toàn trong **Private Subnets**, không có Public IP.
  - Security Group của EC2 **chỉ cho phép inbound port 80 từ Security Group của ALB**.
  - Không mở port 22 (SSH); truy cập quản trị bảo mật qua **AWS SSM Session Manager** (IAM Role `AmazonSSMManagedInstanceCore`).
  - Bắt buộc **IMDSv2** (`http_tokens = "required"`).
- **Tự động mở rộng (Auto Scaling):**
  - Chính sách `TargetTrackingScaling` theo `ASGAverageCPUUtilization` với ngưỡng mục tiêu **40%**.
  - Health check theo **ELB** (`GET /`, port 80), tự động thay thế instance lỗi.
  - Tự động lấy AMI Ubuntu 22.04 LTS mới nhất theo region bằng `data "aws_ami"`.
- **Remote State an toàn:** Lưu `terraform.tfstate` trên **Amazon S3** với mã hóa (`encrypt = true`) và state locking (`use_lockfile = true`).

---

## Cấu trúc thư mục

```text
architecture-available/
├── backend.tf               # Cấu hình Terraform version, providers & S3 remote backend
├── provider.tf              # Cấu hình AWS Provider & default tags
├── main.tf                  # Root module kết nối VPC, ALB, ASG
├── locals.tf                # Biến cục bộ (name_prefix, common_tags, AZs)
├── variables.tf             # Khai báo biến đầu vào root
├── terraform.tfvars         # Giá trị cấu hình môi trường (dev/staging/prod)
├── outputs.tf               # Xuất region và link truy cập ALB
├── modules/
│   ├── vpc/                 # VPC, Public/Private Subnets, IGW, NAT GW, Route Tables
│   ├── lb/                  # ALB, Security Group, Target Group, HTTP Listener
│   └── asg/                 # Launch Template, ASG, Target Tracking Policy, IAM SSM Role
├── script/
│   └── user_data.sh         # Bootstrap cài Docker & chạy container Django (port 80:8000)
└── loadtest/
    └── asg-test.jmx         # Kịch bản kiểm thử tải Apache JMeter
```

---

## Yêu cầu chuẩn bị (Prerequisites)

- [Terraform](https://developer.hashicorp.com/terraform/downloads) `>= 1.0`
- [AWS CLI](https://aws.amazon.com/cli/) đã cấu hình credentials (`aws configure`)
- S3 bucket dùng cho remote backend (cập nhật tên bucket trong `backend.tf` nếu triển khai trên tài khoản AWS khác)
- *(Tùy chọn)* [Apache JMeter](https://jmeter.apache.org/) để chạy load test

---

## Hướng dẫn triển khai

```bash
# 1. Khởi tạo providers và remote backend
terraform init

# 2. Kiểm tra cấu hình và xem trước tài nguyên sẽ tạo
terraform validate
terraform plan

# 3. Triển khai hạ tầng lên AWS
terraform apply

# 4. Lấy URL truy cập ứng dụng qua ALB
terraform output alb_url
```

> **Lưu ý khi xóa hạ tầng (`terraform destroy`):** `aws_lb.this` hiện đang bật `enable_deletion_protection = true`. Cần đổi thành `false` và chạy `terraform apply` trước khi chạy `terraform destroy`.

---

## Biến đầu vào & Giá trị xuất ra

### Inputs (`variables.tf`)

| Biến | Mô tả | Giá trị mặc định |
|---|---|---|
| `project_name` | Tên dự án (dùng làm tiền tố tài nguyên) | *(bắt buộc)* |
| `environment` | Môi trường (`dev`, `staging`, `production`) | `"staging"` |
| `region` | AWS Region triển khai | `"us-east-1"` |
| `vpc` | CIDR block của VPC | `"10.0.0.0/16"` |
| `public_subnets` | Danh sách CIDR của Public Subnets | `["10.0.1.0/24", "10.0.2.0/24"]` |
| `private_subnets` | Danh sách CIDR của Private Subnets | `["10.0.3.0/24", "10.0.4.0/24"]` |

### Outputs (`outputs.tf`)

| Output | Mô tả |
|---|---|
| `region` | AWS Region đang triển khai |
| `alb_url` | Link HTTP truy cập Application Load Balancer (`http://<alb-dns-name>`) |

---

## Kiểm thử tải & Xác minh Auto Scaling

### Cách 1: Chạy tải qua Apache JMeter (Non-GUI mode)

```bash
jmeter -n -t loadtest/asg-test.jmx \
  -Jhost="<ALB_DNS_NAME>" \
  -Jport=80 \
  -Jpath="/" \
  -Jthreads=100 \
  -Jrampup=60 \
  -Jduration=600 \
  -l loadtest/result.jtl \
  -e -o loadtest/report
```

### Cách 2: Giả lập tải CPU trực tiếp qua AWS SSM Session Manager

Kết nối vào EC2 qua **AWS Console → EC2 → Connect → Session Manager** và chạy:

```bash
sudo apt-get update && sudo apt-get install -y stress-ng
stress-ng --cpu 2 --timeout 300s
```

- **Scale Out:** Sau ~3 phút CPU trung bình vượt **40%**, CloudWatch `AlarmHigh` kích hoạt và ASG tự động tăng số lượng EC2 (tối đa `max_size = 5`).
- **Scale In:** Sau khi hết tải ~15 phút, CloudWatch `AlarmLow` kích hoạt và ASG tự động giảm dần số lượng EC2 về `min_size = 1`.
