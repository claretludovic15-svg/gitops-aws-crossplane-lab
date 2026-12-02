# Plateforme GitOps multi-cloud avec gestion de la dérive

Plateforme de déploiement d'infrastructure pilotée uniquement par des commits Git, avec détection et correction automatique des modifications manuelles (dérives).

**Stack** : Crossplane, ArgoCD, OpenTofu, GitHub Actions, TFLint, Checkov, AWS (cloud validé), Azure et GCP (compositions de démonstration).

## 1. Principe

Les équipes demandent une infrastructure en ajoutant un fichier `BucketClaim` dans `claims/`. Un commit sur `main` suffit : aucune action manuelle sur le cloud ni sur le cluster n'est nécessaire.

```
Développeur --commit--> GitHub (main)
                           |
                           +--> GitHub Actions : OpenTofu fmt/validate, TFLint, Checkov
                           |
                           +--> ArgoCD (Git <-> Kubernetes)
                                   |  selfHeal + prune
                                   v
                              Crossplane (Kubernetes <-> Cloud)
                                   |
                                   v
                              AWS / Azure / GCP
```

## 2. Gestion de la dérive : deux niveaux

| Niveau | Outil | Ce qui est comparé | Exemple testé |
|---|---|---|---|
| 1 | ArgoCD (`selfHeal: true`) | Git et ressources Kubernetes | Modification du label `environment` d'un claim avec `kubectl` : remis à la valeur de Git |
| 2 | Crossplane (réconciliation continue) | Ressources Kubernetes et cloud réel | Versioning S3 suspendu à la main sur AWS : remis à `Enabled` |

- `prune: true` : la suppression d'un fichier dans `claims/` supprime la ressource Kubernetes puis le bucket AWS.
- **Délais observés** : correction ArgoCD en quelques secondes (de l'ordre de 3 à 30 s selon la charge de la VM). Correction côté AWS en quelques minutes, car elle dépend de l'intervalle de réconciliation du provider.
- **Détection** : ArgoCD Notifications envoie un message Discord quand une application passe en `OutOfSync` (voir section 6).

## 3. Structure du dépôt

| Dossier | Rôle |
|---|---|
| `claims/` | Demandes d'infrastructure (surveillé par ArgoCD, `prune` et `selfHeal` actifs) |
| `crossplane-compositions/` | XRD `XBucket` / `BucketClaim` et compositions AWS, Azure, GCP |
| `argocd/` | Manifests des Applications ArgoCD et configuration des notifications |
| `bootstrap/` | Provider AWS et Function `function-patch-and-transform` |
| `opentofu/` | Module `s3-baseline` et environnement `lab-s3` (contrôlés en CI) |
| `scripts/` | Script de démonstration de la dérive |
| `docs/examples/` | Exemples de claims Azure et GCP (non appliqués) |
| `.github/workflows/` | Pipeline CI |

## 4. Modélisation Crossplane (livrable 1)

- **XRD** `xbuckets.storage.cloud.io` : expose `XBucket` et le claim `BucketClaim` (`bucketName`, `region`).
- **Composition AWS** (`provider: aws`, par défaut via `defaultCompositionRef`) : crée 4 ressources, soit `Bucket`, `BucketVersioning`, `BucketServerSideEncryptionConfiguration` et `BucketPublicAccessBlock`.
- **Compositions Azure et GCP** (`provider: azure` / `provider: gcp`) : même XRD, sélection par `compositionSelector` dans le claim.

Exemple de claim :

    apiVersion: storage.cloud.io/v1alpha1
    kind: BucketClaim
    metadata:
      name: demo
      namespace: default
    spec:
      bucketName: nom-de-bucket-unique
      region: us-east-1

## 5. Pipeline CI (livrable 2)

`.github/workflows/iac-security-ci.yml`, déclenché à chaque push ou pull request sur `main` :

1. `tofu fmt -check`, `tofu init -backend=false`, `tofu validate`
2. **TFLint** avec le plugin AWS (`opentofu/.tflint.hcl`)
3. **Checkov** (`soft_fail: false` : le pipeline échoue s'il y a un problème)

**Exceptions Checkov** : déclarées dans `opentofu/modules/s3-baseline/main.tf` avec leur justification (`#checkov:skip=...`). Il s'agit de la réplication cross-région, des logs d'accès, du chiffrement KMS et des notifications d'évènements, tous écartés pour le lab (coût et complexité). Les autres contrôles passent (13 réussis, 0 échec).

## 6. Auto-remédiation et notifications (livrable 3)

- `aws-infrastructure-gitops` (dossier `claims/`) : `automated`, `selfHeal: true`, `prune: true`.
- `crossplane-platform` (dossier `crossplane-compositions/`) : `selfHeal: true`, `prune: false` (précaution pour ne pas supprimer la définition par erreur).
- **Notifications** : `argocd/notifications-cm.yaml` définit un service webhook Discord et un trigger `on-out-of-sync`. L'URL du webhook est stockée dans le Secret Kubernetes `argocd-notifications-secret` et n'est **jamais versionnée**.

## 7. Mise en place (ordre)

1. Cluster Kubernetes local (kind) sur une VM Ubuntu (VMware).
2. Installer Crossplane et ArgoCD.
3. Appliquer `bootstrap/` (provider AWS, Function).
4. Créer le Secret `aws-creds` (namespace `crossplane-system`) et le `ProviderConfig` `default`. Ces éléments ne sont pas dans Git.
5. Appliquer `crossplane-compositions/` puis `argocd/application-*.yaml`.
6. Notifications : créer le webhook Discord, l'enregistrer dans le Secret, puis appliquer `argocd/notifications-cm.yaml` (appliqué manuellement, il n'est pas suivi par une Application).

## 8. Démonstration

1. Ajouter un claim dans `claims/` et pousser sur `main`. Attendre `READY=True` : `kubectl get bucketclaim,xbucket,managed`
2. Dérive Kubernetes : `./scripts/demo-gitops-healing.sh <nom-du-claim>`
3. Dérive AWS : suspendre le versioning du bucket, puis constater le retour à `Enabled`.
4. Prune : supprimer le claim dans Git et pousser. Le bucket disparaît d'AWS.

## 9. Limites connues

- **AWS** est le seul cloud testé de bout en bout. Les compositions Azure et GCP sont appliquées au cluster mais non validées sur un compte réel (providers non installés).
- La XRD utilise `apiextensions.crossplane.io/v1`, signalée comme dépréciée au profit de `v2`.
- Les identifiants AWS sont une clé d'accès longue durée stockée dans un Secret. En production : OIDC/IRSA et une politique limitée aux ressources nécessaires (moindre privilège).
- Le délai de correction côté cloud n'est pas immédiat (intervalle de réconciliation du provider).
- L'état Crossplane et le module OpenTofu créent des buckets différents : OpenTofu sert ici de contrôle qualité en CI, Crossplane de plan de contrôle runtime.
