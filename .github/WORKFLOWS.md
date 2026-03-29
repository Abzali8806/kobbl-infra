# GitHub Actions Workflows for Kobbl Infrastructure

This document describes the GitHub Actions workflows for managing the Kobbl ECS infrastructure with Terraform.

## 🔄 Workflow Overview

### GitOps Flow

```
1. Create feature branch
   ↓
2. Make infrastructure changes
   ↓
3. Push to remote branch
   ↓
4. 🤖 terraform-plan.yml runs automatically
   ↓
5. Create Pull Request to main
   ↓
6. 🤖 terraform-plan.yml runs again (posts plan to PR)
   ↓
7. Review plan in PR comments
   ↓
8. Merge to main
   ↓
9. 🤖 terraform-apply.yml runs automatically
   ↓
10. Infrastructure deployed! ✅
```

---

## 📋 Available Workflows

### 1. `terraform-plan.yml` - Preview Changes

**When it runs:**
- ✅ On push to any branch (except `main`)
- ✅ On pull requests to `main`

**What it does:**
1. Checkout code
2. Setup Terraform
3. Configure AWS credentials
4. Run `terraform fmt -check`
5. Run `terraform init`
6. Run `terraform validate`
7. Run `terraform plan`
8. Post plan as comment on PR (if PR)

**Purpose:** Preview infrastructure changes before they're applied.

**Example:**
```bash
# Create feature branch
git checkout -b feature/increase-ecs-memory

# Make changes
nano ecs.tf

# Commit and push
git add ecs.tf
git commit -m "Increase ECS task memory to 2048"
git push origin feature/increase-ecs-memory

# GitHub Actions runs terraform plan automatically
# View results in GitHub Actions tab
```

---

### 2. `terraform-apply.yml` - Deploy Infrastructure

**When it runs:**
- ✅ On push to `main` branch (after PR merge)
- ✅ Manual trigger via GitHub Actions UI

**What it does:**
1. Checkout code
2. Setup Terraform
3. Configure AWS credentials
4. Run `terraform init`
5. Run `terraform apply -auto-approve` (or destroy if manual)
6. Show outputs

**Purpose:** Apply infrastructure changes to AWS.

**Auto-deployment:**
```bash
# Merge PR to main
# GitHub Actions automatically applies changes
```

**Manual deployment:**
1. Go to GitHub Actions tab
2. Select "Terraform Apply" workflow
3. Click "Run workflow"
4. Choose action: `apply` or `destroy`
5. Click "Run workflow" button

---

## 🔐 Required Secrets

Configure these in GitHub repository settings: **Settings → Secrets and variables → Actions**

### Required Secrets:

| Secret Name | Description | Example |
|-------------|-------------|---------|
| `AWS_ACCESS_KEY_ID` | AWS IAM access key | `AKIAIOSFODNN7EXAMPLE` |
| `AWS_SECRET_ACCESS_KEY` | AWS IAM secret key | `wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY` |

### Optional Variables:

| Variable Name | Description | Default |
|---------------|-------------|---------|
| `AWS_REGION` | AWS region | `us-east-1` |

---

## 🚀 Usage Examples

### Example 1: Increase ECS Task Memory

```bash
# 1. Create feature branch
git checkout -b increase-memory

# 2. Edit terraform.tfvars
echo 'ecs_task_memory = 2048' >> terraform.tfvars

# 3. Commit and push
git add terraform.tfvars
git commit -m "Increase ECS memory to 2GB"
git push origin increase-memory

# 4. GitHub Actions runs plan - check the results

# 5. Create PR on GitHub
gh pr create --title "Increase ECS memory" --body "Increase to 2GB for larger workflows"

# 6. Review terraform plan in PR comments

# 7. Merge PR
gh pr merge --merge

# 8. GitHub Actions automatically applies changes!
```

### Example 2: Change AWS Region

```bash
git checkout -b change-region
nano terraform.tfvars  # Change aws_region = "us-west-2"
git add terraform.tfvars
git commit -m "Change region to us-west-2"
git push origin change-region

# Create PR, review plan, merge
# Automatic deployment on merge!
```

### Example 3: Manual Destroy (Testing Cleanup)

1. Go to: https://github.com/your-org/kobbl-infra/actions/workflows/terraform-apply.yml
2. Click "Run workflow"
3. Select `destroy` from dropdown
4. Click "Run workflow"
5. Confirm in AWS console that resources are being deleted

---

## 📊 Workflow Features

### Format Checking

Both workflows check Terraform formatting:

```bash
terraform fmt -check -recursive
```

If formatting is incorrect, the check fails. Fix with:

```bash
terraform fmt -recursive
git add .
git commit -m "Format Terraform files"
```

### PR Comments

The plan workflow posts results as PR comments:

```
## Terraform Plan

#### Format: ✅ success
#### Init: ✅ success
#### Validate: ✅ success
#### Plan: ✅ success

<details><summary>Show Plan</summary>

​```terraform
Terraform will perform the following actions:

  # aws_ecs_task_definition.workflow_executor will be updated in-place
  ~ resource "aws_ecs_task_definition" "workflow_executor" {
      ~ memory = "1024" -> "2048"
        # (10 unchanged attributes hidden)
    }

Plan: 0 to add, 1 to change, 0 to destroy.
​```

</details>
```

### Auto-approve

Both apply and destroy use `-auto-approve` to avoid manual confirmation.

⚠️ **Safety:** Changes are reviewed during PR, so auto-approve on merge is safe.

---

## 🛡️ Safety Features

### Pull Request Protection

1. **Plan runs first** - See changes before applying
2. **PR review** - Team can review plan
3. **No direct main pushes** - Recommended: enable branch protection
4. **Manual approval** - Can require PR approval before merge

### Branch Protection (Recommended)

Configure in GitHub: **Settings → Branches → Branch protection rules**

Add rule for `main`:
- ✅ Require pull request before merging
- ✅ Require status checks (terraform-plan)
- ✅ Require conversation resolution
- ✅ Require linear history

### Destroy Protection

The destroy action:
- Only available via manual workflow trigger
- Shows warning message before destroying
- Lists all resources that will be deleted
- Requires manual workflow run (no accidents)

---

## 🐛 Troubleshooting

### Workflow Fails: "Error acquiring state lock"

**Cause:** Previous workflow still running or crashed

**Fix:**
```bash
# Check DynamoDB for locks
aws dynamodb scan --table-name kobbl-terraform-locks

# Force unlock (use with caution!)
terraform force-unlock <LOCK-ID>
```

### Workflow Fails: "Error: configuring Terraform AWS Provider"

**Cause:** Invalid AWS credentials

**Fix:**
1. Verify secrets in GitHub Settings
2. Check AWS credentials are still valid
3. Verify IAM user has required permissions

### Plan Shows Unexpected Changes

**Cause:** State drift (manual changes in AWS console)

**Fix:**
```bash
# Pull latest code
git pull origin main

# Check state
terraform init
terraform plan

# If intentional, import changes
terraform import aws_ecs_cluster.main kobbl-workflow-executor
```

### Want to Skip Apply

**Cause:** Merged PR but don't want to apply yet

**Fix:**
1. Can't stop auto-apply on merge (by design)
2. Alternative: Don't merge yet, or add `[skip ci]` to commit message (but not recommended)
3. Better: Use manual apply workflow instead

---

## 📈 Monitoring Workflows

### View Workflow Status

```bash
# List recent workflow runs
gh run list --workflow=terraform-plan.yml

# View specific run
gh run view <RUN-ID>

# View logs
gh run view <RUN-ID> --log
```

### GitHub Actions Tab

View all workflows at:
```
https://github.com/your-org/kobbl-infra/actions
```

---

## 🔄 Workflow Updates

To update the workflows themselves:

```bash
git checkout -b update-workflows
nano .github/workflows/terraform-plan.yml
git add .github/
git commit -m "Update terraform-plan workflow"
git push origin update-workflows

# Create PR, review, merge
# New workflow version applies immediately!
```

---

## 📚 Additional Resources

- [GitHub Actions Documentation](https://docs.github.com/en/actions)
- [Terraform GitHub Actions](https://github.com/hashicorp/setup-terraform)
- [AWS Credentials for GitHub Actions](https://github.com/aws-actions/configure-aws-credentials)
- [Kobbl Infrastructure README](../README.md)

---

## ✅ Quick Reference

| Action | Command |
|--------|---------|
| Create feature branch | `git checkout -b feature/my-changes` |
| Make changes | Edit `.tf` files |
| Push changes | `git push origin feature/my-changes` |
| Create PR | `gh pr create` or via GitHub UI |
| View plan | Check PR comments or Actions tab |
| Merge PR | `gh pr merge` or via GitHub UI |
| Auto-deploy | Happens automatically on merge! |
| Manual apply | GitHub Actions → terraform-apply → Run workflow → apply |
| Manual destroy | GitHub Actions → terraform-apply → Run workflow → destroy |
| Format code | `terraform fmt -recursive` |
| View workflows | `gh run list` |

---

**Remember:** Always review the terraform plan in PR comments before merging!
