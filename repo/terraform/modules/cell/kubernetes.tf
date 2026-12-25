# 📂 Folder step 5 of 6 (module): modules/cell = the cell recipe; called by 03-cells/live/<cell>/main.tf · read files: versions.tf -> variables.tf -> vpc.tf -> eks.tf -> iam.tf -> rds.tf -> kubernetes.tf -> observability.tf -> outputs.tf · this is file 7/9
# Everything inside the cluster that is "platform", not "app".
# App manifests (deploy/) are applied by Argo CD, not Terraform.

# ▶ 20/28 module.eks -> ★ kubernetes_namespace_v1.orders -> next 21: kubernetes_secret_v1.origin_verify  | feeds: kubernetes_secret_v1.origin_verify
#   ↳ creates namespace 'orders' up front so the secret below has somewhere to live
resource "kubernetes_namespace_v1" "orders" {
  metadata {
    name = "orders"
  }

  # deploy/base also declares this namespace; Argo CD adds its own
  # labels/annotations - don't fight over them.
  lifecycle {
    ignore_changes = [metadata[0].labels, metadata[0].annotations]
  }

  depends_on = [module.eks]
}

# deploy/base/deployment.yaml reads env ORIGIN_VERIFY from this Secret
# (secretKeyRef). Created here so the value never lands in Git.
# ▶ 21/28 kubernetes_namespace_v1.orders -> ★ kubernetes_secret_v1.origin_verify -> next 22: helm_release.argocd  | feeds: helm_release.cell_bootstrap
#   ↳ k8s secret with the X-Origin-Verify value the app checks on every request
resource "kubernetes_secret_v1" "origin_verify" {
  metadata {
    name      = "orders-api-origin-verify"
    namespace = kubernetes_namespace_v1.orders.metadata[0].name
  }
  data = {
    ORIGIN_VERIFY = var.origin_verify_secret
  }
}

# --- Argo CD, inside the cell (pull model) -----------------------------------
# ▶ 22/28 module.eks -> ★ helm_release.argocd -> next 23: kubernetes_secret_v1.argocd_repo  | feeds: kubernetes_secret_v1.argocd_repo, helm_release.cell_bootstrap
#   ↳ installs Argo CD into this cell (pull-model GitOps; each cell deploys itself)
resource "helm_release" "argocd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.argocd_chart_version
  namespace        = "argocd"
  create_namespace = true
  timeout          = 900 # first pods wait for Auto Mode to launch a node

  values = [yamlencode({
    dex = { enabled = false } # no SSO for the lab; use the admin secret
    configs = {
      params = { "server.insecure" = true } # reached via kubectl port-forward
    }
  })]

  depends_on = [module.eks]
}

# Repo credentials only for a private GitHub repo.
# ▶ 23/28 helm_release.argocd -> ★ kubernetes_secret_v1.argocd_repo -> next 24: helm_release.cell_bootstrap  | feeds: helm_release.cell_bootstrap
#   ↳ only if the repo is private: gives Argo CD a token to read it
resource "kubernetes_secret_v1" "argocd_repo" {
  count = var.gitops_repo_token == null ? 0 : 1

  metadata {
    name      = "shopfast-lab-repo"
    namespace = "argocd"
    labels    = { "argocd.argoproj.io/secret-type" = "repository" }
  }
  data = {
    type     = "git"
    url      = var.gitops_repo_url
    username = "git"
    password = var.gitops_repo_token
  }

  depends_on = [helm_release.argocd]
}

# The Argo CD Application orders-api-<cell>, packaged as a tiny local chart.
# Helm (unlike kubernetes_manifest) doesn't need the Application CRD to exist
# at *plan* time, so a fresh cell applies in one pass.
# NOTE: IngressClass/IngressClassParams "alb" are NOT created here - they ship
# in deploy/base/ingressclass.yaml and are applied by Argo CD.
# ▶ 24/28 eks_pod_identity_association.orders_api, kubernetes_secret_v1.origin_verify, helm_release.argocd +1 more -> ★ helm_release.cell_bootstrap -> next 25: helm_release.argo_rollouts
#   ↳ local chart that creates the Argo CD Application watching deploy/overlays/<cell>
resource "helm_release" "cell_bootstrap" {
  name      = "cell-bootstrap"
  chart     = "${path.module}/charts/cell-bootstrap"
  namespace = "argocd"

  values = [yamlencode({
    cellName = var.cell_name
    gitops = {
      repoURL  = var.gitops_repo_url
      revision = var.gitops_revision
      path     = "deploy/overlays/${var.cell_name}"
    }
  })]

  depends_on = [
    helm_release.argocd,
    kubernetes_secret_v1.argocd_repo,
    kubernetes_secret_v1.origin_verify,
    aws_eks_pod_identity_association.orders_api,
  ]
}

# Optional chapter O4: canary inside a cell.
# ▶ 25/28 module.eks -> ★ helm_release.argo_rollouts -> next 26: data.lbs.ingress
#   ↳ optional O4: installs Argo Rollouts for canary inside the cell
resource "helm_release" "argo_rollouts" {
  count            = var.enable_argo_rollouts ? 1 : 0
  name             = "argo-rollouts"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-rollouts"
  version          = var.argo_rollouts_chart_version
  namespace        = "argo-rollouts"
  create_namespace = true
  depends_on       = [module.eks]
}

# --- ALB lookup ----------------------------------------------------------------
# Auto Mode creates the ALB when Argo CD applies the Ingress, i.e. AFTER this
# root's first apply, and gives it a generated name (k8s-orders-...). Every LB
# Auto Mode creates carries the tag eks:eks-cluster-name=<cluster> (required by
# AmazonEKSLoadBalancingPolicy), so find it by tag. Empty set until it exists;
# just re-run `terraform apply` once the Ingress has an address.
# ▶ 26/28 no deps -> ★ data.lbs.ingress -> next 27: data.lb.ingress  | feeds: data.lb.ingress
#   ↳ looks for the ALB that the Ingress created (none on the first apply; re-apply later)
data "aws_lbs" "ingress" {
  tags = { "eks:eks-cluster-name" = var.cell_name }
}

# ▶ 27/28 data.lbs.ingress -> ★ data.lb.ingress -> next 28: oam_link.shared (observability.tf)  | output: alb_dns_name, alb_arn_suffix
#   ↳ reads that ALB's DNS name and metric dimension once it exists
data "aws_lb" "ingress" {
  count = length(data.aws_lbs.ingress.arns) > 0 ? 1 : 0
  arn   = sort(tolist(data.aws_lbs.ingress.arns))[0] # one Ingress per cell
}
