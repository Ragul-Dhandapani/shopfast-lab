# aft-account-provisioning-customizations (lab: use the upstream sample as-is)

This repo holds a **Step Functions state machine** named `aft-account-provisioning-customizations`
(declared in Terraform: `terraform/states.tf` + `terraform/states/customizations.asl.json` + IAM).
AFT calls it for every vended account **after** the account exists and **before** the global and
account customizations run. Use it for steps that are not "Terraform inside the account", e.g.
calling a CMDB/ServiceNow API, registering the account in an IPAM, or waiting for an approval.

**For this lab, push the official sample unchanged** — its state machine is a single `Pass` state:
https://github.com/aws-ia/terraform-aws-control_tower_account_factory/tree/main/sources/aft-customizations-repos/aft-account-provisioning-customizations

> ⚠️ The repo must not stay empty. Its pipeline (`ct-aft-account-provisioning-customizations`) creates the
> state machine; AFT's provisioning framework calls it by name, so push this repo and let that pipeline
> succeed **before** you merge the first account request.

GCP lab equivalent: a post-apply step in the project-factory pipeline (e.g. a job after `terraform apply`).
