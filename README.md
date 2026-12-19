# AWS High Availability Architecture with Terraform

Dự án triển khai hạ tầng web **High Availability (HA)** trên AWS bằng **Terraform** theo cấu trúc modular, kết hợp **Multi-AZ VPC**, **Application Load Balancer (ALB)**, **Auto Scaling Group (ASG)** chạy ứng dụng Django bằng Docker, quản trị không cần SSH qua **AWS SSM Session Manager**, và kịch bản kiểm thử tải bằng **Apache JMeter**.

---

## Kiến trúc hệ thống (Architecture Diagram)

```mermaid
flowchart TB
    User(["User / JMeter Load Test"])
    IGW["Internet Gateway"]

    subgraph VPC["VPC (10.0.0.0/16) — Multi-AZ High Availability"]
        ALB["Application Load Balancer + Target Group\nPublic Subnets | HTTP :80"]

        subgraph AZ1["Availability Zone 1 (us-east-1a)"]
            NAT1["Public Subnet (10.0.1.0/24)\nNAT Gateway 1 + EIP"]
            EC2_1["Private Subnet (10.0.3.0/24)\nEC2 t3.micro — Docker Django :80"]
            EC2_1 -.->|"Outbound Internet"| NAT1
        end

        subgraph AZ2["Availability Zone 2 (us-east-1b)"]
            NAT2["Public Subnet (10.0.2.0/24)\nNAT Gateway 2 + EIP"]
            EC2_2["Private Subnet (10.0.4.0/24)\nEC2 t3.micro — Docker Django :80"]
            EC2_2 -.->|"Outbound Internet"| NAT2
        end

        subgraph OPS["Auto Scaling & Management"]
            ASG["Auto Scaling Group\nmin: 1 | desired: 2 | max: 5"]
            CW["CloudWatch Alarm\nTarget Tracking CPU 40%"]
            SSM["AWS SSM Session Manager\nIAM Role (No Port 22)"]
        end
    end

    User -->|"HTTP :80"| IGW --> ALB
    ALB -->|"SG: ALB Only :80"| EC2_1
    ALB -->|"SG: ALB Only :80"| EC2_2

    ASG -.->|"Manage & Health Check"| EC2_1
    ASG -.->|"Manage & Health Check"| EC2_2
    CW -->|"Scale Out / Scale In"| ASG
    SSM -.->|"Secure Shell"| ASG

    classDef entry fill:#1d4ed8,stroke:#1e40af,color:#ffffff
    classDef public fill:#047857,stroke:#065f46,color:#ffffff
    classDef private fill:#b45309,stroke:#92400e,color:#ffffff
    classDef ops fill:#6d28d9,stroke:#5b21b6,color:#ffffff

    class User,IGW,ALB entry
    class NAT1,NAT2 public
    class EC2_1,EC2_2 private
    class ASG,CW,SSM ops
```

**Luồng hoạt động chính:**
1. **Inbound:** `User / JMeter` → `Internet Gateway` → `ALB (:80)` → phân tải đều xuống `EC2` ở 2 AZ (Security Group chỉ mở port 80 cho ALB).
2. **Outbound:** `EC2` trong Private Subnet đi ra Internet (tải Docker image, cập nhật gói, kết nối SSM) qua `NAT Gateway` cùng AZ.
3. **Auto Scaling:** `CloudWatch` theo dõi CPU trung bình; vượt `40%` trong 3 phút → `ASG` tự mở thêm EC2 (tối đa 5); thấp liên tục 15 phút → giảm về tối thiểu 1.
4. **Quản trị:** Kết nối terminal vào EC2 qua `AWS SSM Session Manager`, không mở port 22.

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

> **Lưu ý khi xóa hạ tầng (`terraform destroy`):** `enable_deletion_protection` trên `aws_lb.this` chỉ tự động bật khi `environment == "production"`. Ở `dev`/`staging` có thể chạy `terraform destroy` trực tiếp.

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
