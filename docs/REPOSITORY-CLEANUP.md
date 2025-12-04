# Repository Cleanup Guide

## Current Repository Structure
```
AKS-keda-demo-1/
├── Refernce/                 # [TO REMOVE/RENAME]
│   ├── api-dev.tf
│   ├── main.tf
│   ├── outputs.tf
│   └── providers.tf
├── docs/                     # [TO REMOVE - mentioned by user]
├── examples/                 # [TO REMOVE - mentioned by user]  
├── Other files...
```

## Recommended Clean Repository Structure for GitHub

```
AKS-KEDA-Demo/                           # Repository name
├── README.md                            # ✅ Created - Main project documentation
├── ARCHITECTURE.md                      # ✅ Created - Detailed architecture & flow
├── LINKEDIN-STORY.md                    # ✅ Created - Professional content
├── infrastructure/                      # Infrastructure as Code
│   ├── README.md                        # Infrastructure setup guide
│   ├── terraform/
│   │   ├── aks-cluster/
│   │   │   ├── main.tf                  # Move from Reference/main.tf
│   │   │   ├── outputs.tf               # Move from Reference/outputs.tf
│   │   │   └── providers.tf             # Move from Reference/providers.tf
│   │   ├── storage/
│   │   │   └── storage-main.tf          # Customer-managed key storage
│   │   └── variables/
│   │       └── terraform.tfvars.example # Example variables
├── application/                         # Kubernetes manifests
│   ├── README.md                        # Application deployment guide
│   ├── namespace/
│   │   └── namespace.yaml
│   ├── secrets/
│   │   └── storage-secret.yaml.example
│   ├── keda/
│   │   ├── scaledobject.yaml
│   │   └── triggerauthentication.yaml
│   └── deployment/
│       └── image-processor.yaml
├── testing/                             # Test automation scripts
│   ├── README.md                        # Testing guide
│   ├── load-testing/
│   │   ├── add-messages.ps1
│   │   ├── clear-queue.ps1
│   │   └── upload-images.ps1
│   └── monitoring/
│       ├── monitor-scaling.ps1
│       └── get-metrics.ps1
├── scripts/                             # Utility scripts
│   ├── setup.sh                         # One-click setup script
│   ├── install-keda.sh                  # KEDA installation
│   └── cleanup.sh                       # Environment cleanup
└── .github/                             # GitHub specific files
    ├── ISSUE_TEMPLATE/
    ├── workflows/
    │   └── terraform-validate.yml       # CI/CD pipeline
    └── dependabot.yml
```

## Cleanup Steps

### 1. Remove Unwanted Directories
```powershell
# Remove docs and examples directories as requested
Remove-Item -Recurse -Force "docs"
Remove-Item -Recurse -Force "examples"
```

### 2. Rename and Reorganize
```powershell
# Fix typo and reorganize
Rename-Item "Refernce" "infrastructure"
```

### 3. Create Proper Structure
```powershell
# Create new directory structure
New-Item -ItemType Directory -Path "infrastructure/terraform/aks-cluster"
New-Item -ItemType Directory -Path "infrastructure/terraform/storage"
New-Item -ItemType Directory -Path "application/keda"
New-Item -ItemType Directory -Path "application/deployment"
New-Item -ItemType Directory -Path "testing/load-testing"
New-Item -ItemType Directory -Path "testing/monitoring"
New-Item -ItemType Directory -Path "scripts"

# Move existing Terraform files
Move-Item "infrastructure/main.tf" "infrastructure/terraform/aks-cluster/"
Move-Item "infrastructure/outputs.tf" "infrastructure/terraform/aks-cluster/"
Move-Item "infrastructure/providers.tf" "infrastructure/terraform/aks-cluster/"
Move-Item "infrastructure/api-dev.tf" "infrastructure/terraform/aks-cluster/"
```

### 4. Create Missing READMEs
Each subdirectory should have its own README.md explaining:
- **infrastructure/README.md**: How to deploy the infrastructure
- **application/README.md**: How to deploy the KEDA application
- **testing/README.md**: How to run the test suites

### 5. Add GitHub Workflow
Create `.github/workflows/terraform-validate.yml` for CI/CD:
```yaml
name: Terraform Validation
on: [push, pull_request]
jobs:
  validate:
    runs-on: ubuntu-latest
    steps:
    - uses: actions/checkout@v3
    - uses: hashicorp/setup-terraform@v2
    - run: terraform fmt -check
    - run: terraform validate
```

## Professional Touch

### Add These Files for GitHub
1. **LICENSE** - Choose appropriate license (MIT recommended)
2. **.gitignore** - Terraform and IDE specific ignores
3. **CONTRIBUTING.md** - Guidelines for contributors
4. **CHANGELOG.md** - Version history
5. **CODE_OF_CONDUCT.md** - Community guidelines

### Documentation Standards
- All READMEs should have consistent formatting
- Include prerequisites and dependencies
- Add troubleshooting sections
- Provide example outputs
- Include links to Azure documentation

### Security Considerations
- Remove any sensitive data from committed files
- Use `.tfvars.example` instead of real `.tfvars` files  
- Add security scanning workflow
- Include security best practices in documentation

This structure will make your repository GitHub-ready and professional for sharing with potential employers or the community.