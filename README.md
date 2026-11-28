# GitOps & Infrastructure as Code Avancée (ArgoCD + Crossplane + OpenTofu)

## Vue d'ensemble
Plateforme de déploiement d'infrastructure pilotée par Git (`main`) combinant :
- **Crossplane** (`XRD` + `Composition` + `Claim` : `storage.cloud.io/v1alpha1`) pour modéliser l'infrastructure sous forme de ressources Kubernetes déclaratives.
- **ArgoCD** (`aws-infrastructure-gitops`, surveillant `claims/` avec `automated`, `selfHeal: true` et `prune: true`) pour détecter les dérives et réappliquer automatiquement l'état souhaité depuis Git.
- **OpenTofu** (`opentofu/modules/s3-baseline` et `opentofu/environments/lab-s3`) validé en CI via **TFLint** et **Checkov**.
- **GitHub Actions** (`.github/workflows/iac-security-ci.yml`) pour l'automatisation et les contrôles qualité/sécurité.

## Architecture et flux GitOps
1. **Commit / PR sur GitHub (`main`)** -> déclenche **GitHub Actions** (**OpenTofu fmt/init/validate**, **TFLint**, **Checkov**).
2. **ArgoCD** surveille `claims/` sur la branche `main` et synchronise les `BucketClaim` vers le cluster.
3. **Crossplane** résout le `BucketClaim` (`BC`) via la `Composition` (`XBucket` / `XB`) et provisionne la ressource cloud (`Bucket` / `B`).
4. **Auto-remédiation** : toute modification manuelle via `kubectl` est écrasée automatiquement par `selfHeal: true` ; toute suppression d'un manifeste dans `claims/` sur `main` supprime la ressource correspondante via `prune: true`.

## Stratégie Multi-Cloud (AWS / Azure / GCP)
- L'environnement actif déploie sur **AWS** (S3 via Crossplane et OpenTofu).
- L'architecture reste extensible vers **Azure** et **GCP** en ajoutant les `Provider` / `ProviderConfig` Crossplane et les `Composition` correspondantes tout en conservant le même modèle de `Claim` et le même workflow GitOps ArgoCD.

## Démonstration rapide
- Vérifier les ressources : `kubectl get bucketclaim && kubectl get xbucket`
- Tester le drift & self-heal : `./scripts/demo-gitops-healing.sh demo-autoheal-claim`
- Tester le prune : supprimer un fichier dans `claims/` puis `git push origin main`
