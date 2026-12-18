# TaskList CI/CD cez Tekton

Pipeline nasadzuje do lokálneho Minikube v namespace `tasklist`.
Klonuje zvolenú vetvu alebo tag z GitHubu, zostaví a publikuje oba obrazy
a nasadí ich pomocou Helmu. Nepúšťaj ju v AWS profile s Traefikom. Používa
lokálne predvolené hodnoty chartov a vyhradí port 30080 pre frontend.

```mermaid
flowchart LR
    clone --> B[build-backend]
    clone --> F[build-frontend]
    B --> deploy
    F --> deploy
    deploy --> smoke-test
```

Každá vetva buildu používa rovnaký [Task](tasks/build-push.yaml).
Krok `build` zostaví obraz a krok `push` ho odošle na Docker Hub a vráti
jeho názov a digest. Oba kroky v rámci jedného Podu zdieľajú Buildah
úložisko `/var/lib/containers` cez `emptyDir`. Frontend a backend majú
vlastné úložiská. Helm dostane rovnaký tag pre obraz aj `APP_VERSION`.

## 1. Príprava klastra

Z koreňa repozitára spusti [Minikube](../README.md). Over, že aktuálny
kontext je `minikube`. Potrebuješ kubectl, Docker CLI, Bash,
[Tekton CLI 0.46.1](https://github.com/tektoncd/cli/releases/tag/v0.46.1)
a predvolenú StorageClass. Buildah používa privilegovaný kontajner. Spúšťaj
iba dôveryhodný kód vo vlastnom testovacom klastri.

```bash
kubectl config current-context
kubectl get storageclass
kubectl get namespace tekton-pipelines
```

Ak namespace chýba, nainštaluj Tekton Pipelines 1.15.3.

```bash
kubectl apply -f https://infra.tekton.dev/tekton-releases/pipeline/previous/v1.15.3/release.yaml
```

Počkaj na pripravenosť controllerov a priprav namespace aplikácie.

```bash
kubectl -n tekton-pipelines wait --for=condition=Available deployment --all --timeout=5m
kubectl get crd pipelines.tekton.dev pipelineruns.tekton.dev tasks.tekton.dev
tkn version
kubectl create namespace tasklist --dry-run=client -o yaml | kubectl apply -f -
```

## 2. Docker Hub

Vytvor dva verejné repozitáre vo svojom Docker Hub účte a osobný prístupový
token s oprávnením čítať a zapisovať. Ak už existuje platný Secret
`dockerhub-credentials` pre tieto repozitáre, pokračuj krokom 3.

Nasledujúci blok vlož do Bash celý. Token zadaj až na skrytú výzvu.
Dočasná Docker konfigurácia sa po ukončení bloku odstráni. Pri zmene tokenu
sa rovnakým postupom aktualizuje existujúci Secret.

```bash
(
  set -euo pipefail
  set +x
  umask 077
  config_dir="$(mktemp -d)"
  trap 'rm -rf -- "$config_dir"' EXIT
  read -rp "Docker Hub používateľ: " hub_user
  read -rsp "Docker Hub token: " hub_token
  echo
  printf '%s' "$hub_token" | docker --config "$config_dir" login \
    --username "$hub_user" --password-stdin
  unset hub_token
  if ! grep -q '"auth"[[:space:]]*:' "$config_dir/config.json"; then
    echo "V konfigurácii chýba prihlásenie pre Tekton. Skontroluj Docker credential helper." >&2
    exit 1
  fi
  kubectl -n tasklist create secret generic dockerhub-credentials \
    --type=kubernetes.io/dockerconfigjson \
    --from-file=.dockerconfigjson="$config_dir/config.json" \
    --dry-run=client -o yaml | kubectl apply --server-side -f -
)
kubectl -n tasklist get secret dockerhub-credentials
```

Očakávaný typ je `kubernetes.io/dockerconfigjson`. Docker CLI musí uložiť
prihlasovacie údaje priamo do dočasného súboru.
Do Gitu nevkladaj token ani konfiguračný súbor. Buildy používajú
ServiceAccount `tasklist-builder` s týmto Secretom. Buildah číta
`$(credentials.path)/.docker/config.json`. Ostatné tasky používajú
`tasklist-pipeline` s oprávneniami v namespace `tasklist`.

Pri nasadzovaní cez Helm môže `tasklist-pipeline` vytvárať a sledovať
ServiceAccounty v namespace `tasklist`. Oprávnenia na úpravu a odstránenie
účtu sú obmedzené na `tasklist-mongodb`. Samotná databáza používa tento
účet bez pripojeného API tokenu. Pri upgrade aplikuj aj nové [RBAC](rbac.yaml).

## 3. Inštalácia a nastavenie

```bash
kubectl apply -f tekton/workspace-pvc.yaml
kubectl apply -f tekton/rbac.yaml
kubectl apply -f tekton/tasks/
kubectl apply -f tekton/pipeline.yaml
kubectl -n tasklist get pvc tasklist-source-pvc
tkn pipeline describe tasklist-ci-cd -n tasklist
```

PVC má mať stav `Bound` v Minikube so štandardným provisionerom.
V [pipelinerun.yaml](pipelinerun.yaml) uprav nasledujúce parametre.

| Parameter | Hodnota |
|---|---|
| `git-url` | Verejná HTTPS URL repozitára s Dockerfiles a chartmi |
| `revision` | Publikovaná vetva alebo tag, predvolene `main` |
| `image-tag` | Nový, ešte nepoužitý tag v tvare `X.Y.Z` pre oba obrazy, napríklad `1.0.5` |
| `backend-image-repository` | Tvoj Docker Hub účet a názov backend repozitára bez tagu |
| `frontend-image-repository` | Tvoj Docker Hub účet a názov frontend repozitára bez tagu |

Uisti sa, že zmeny chartov sú dostupné na vzdialenej vetve. Task klonuje
Git a nevidí rozpracované súbory na hostiteľovi. Pri prechode zo starších
chartov skontroluj [riziko straty dát MongoDB](../README.md#aktualizácia-a-dáta).

## 4. Spustenie a overenie

Pred spustením si poznač verziu v pätičke webu. Spúšťaj vždy len jeden
PipelineRun, lebo krok clone vyčistí adresár repozitára na spoločnom PVC.
V rámci jedného behu sa oba buildy vykonajú paralelne.

```bash
kubectl create --dry-run=server -f tekton/pipelinerun.yaml
kubectl create -f tekton/pipelinerun.yaml
tkn pipelinerun logs --last --follow -n tasklist
tkn pipelinerun describe --last -n tasklist
kubectl -n tasklist get deployments -o custom-columns='NAME:.metadata.name,IMAGE:.spec.template.spec.containers[0].image,READY:.status.readyReplicas'
curl -fsS http://127.0.0.1:30080/version
curl -fsS http://127.0.0.1:30080/api/info
```

Kubernetes doplní k prefixu `generateName` jedinečnú príponu. Tekton vytvorí
pre každý spustený Task vlastný TaskRun. Pri chybe buildu si v jeho logu
pozri, či zlyhal krok `build` alebo `push`.

Všetkých päť TaskRunov musí byť `Succeeded`. V Results skontroluj commit,
oba digesty a `deployed-tag`. Porovnaj digesty s výstupom
`docker buildx imagetools inspect <repozitár>:<tag>` pre každý obraz.
Obnov stránku. Verzie webu aj API v pätičke majú zodpovedať novému tagu.
Smoke test overuje `/healthz`, `/version`, `/api/info` a čítanie cez
`/api/todos`. Pri zlyhaní pozri `tkn taskrun list -n tasklist` a
`tkn taskrun describe <názov> -n tasklist`.

## Overený beh 1.0.4

PipelineRun `tasklist-ci-cd-qsldv` dokončil všetkých päť TaskRunov.
Na tento test sa zmenil parameter `git-url` na dočasnú lokálnu Git kópiu
commitu `190c21a`. Pre bežné nasadenie používaj verejnú URL v manifeste.
Oba buildy dokončili kroky `build` a `push`, digesty zhodne potvrdil
Docker Hub a cez webové API prešlo vytvorenie, dokončenie a vymazanie úlohy.
Overený tag `1.0.4` už je publikovaný. Pred každým ďalším behom zvoľ nový tag.
