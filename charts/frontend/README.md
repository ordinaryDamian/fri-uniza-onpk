# Frontend Helm chart

Helm chart nasadí frontend aplikácie TaskList a nastaví proxy komunikáciu s backendom.

Vytvorí Deployment, Service a pri zapnutí aj Ingress. Predvolene spustí dve
repliky a zverejní web cez NodePort. Všetky cesty vrátane `/api` obslúži
najprv frontend.

## Predpoklady

Backend musí byť dostupný na adrese nastavenej v `backendUrl`.
Predvolená adresa je `http://tasklist-backend:8080`.

## Inštalácia

Príkazy spúšťaj z koreňa repozitára.

```bash
helm upgrade --install tasklist-frontend ./charts/frontend \
  --namespace tasklist --wait --timeout 5m
```

## Parametre

| Parameter | Predvolená hodnota | Popis |
|---|---:|---|
| `environment` | `local` | Label prostredia na objektoch a Podoch, hodnoty `local` a `aws` |
| `replicaCount` | `2` | Počet frontend replík |
| `image.repository` | `nadzady1/tasklist-frontend` | Repozitár Docker obrazu |
| `image.tag` | `"1.0.3"` | Verzia obrazu v tvare `X.Y.Z` |
| `image.pullPolicy` | `IfNotPresent` | Politika sťahovania obrazu |
| `service.type` | `NodePort` | Typ Kubernetes Service |
| `service.port` | `3000` | Interný port frontendu |
| `service.nodePort` | `30080` | Externý NodePort pri type `NodePort` |
| `ingress.enabled` | `false` | Vytvorí pravidlo pre cestu `/` typu Prefix bez obmedzenia na doménu |
| `ingress.className` | `traefik` | Trieda nainštalovaného Ingress controllera |
| `backendUrl` | `http://tasklist-backend:8080` | Interná adresa backend služby |
| `appVersion` | `""` | Preberie `image.tag`. Explicitná verzia sa s ním musí zhodovať. |
| `resources.requests.cpu` | `25m` | Požadované CPU |
| `resources.requests.memory` | `32Mi` | Požadovaná pamäť |
| `resources.limits.cpu` | `100m` | Maximálne CPU |
| `resources.limits.memory` | `128Mi` | Maximálna pamäť |

CPU zadávaj ako kladný reťazec v millicores (napr. `250m`) alebo v jadrách
s najviac tromi desatinnými miestami (napr. `"0.5"`). Pamäť zadaj ako kladný
reťazec v bajtoch alebo s jednotkou, napr. `128Mi`, `1Gi` alebo `500M`.

## Prístup

Na hostiteľovi s publikovaným portom Minikube otvor `http://127.0.0.1:30080`.
Zo vzdialeného počítača použi `http://<IP-servera>:30080`. Pri zmene NodePortu
uprav aj mapovanie portov Minikube. Pri type `ClusterIP` bez Ingressu použi
`kubectl -n tasklist port-forward svc/tasklist-frontend 3000:3000` a otvor
`http://127.0.0.1:3000`.

### AWS

Súbor [values-aws.yaml](values-aws.yaml) nastaví `environment=aws`,
`service.type=ClusterIP` a `ingress.enabled=true`. Samotná hodnota
`environment` mení iba label. NodePort na EC2 používa Traefik.
[Terraform](../../terraform/README.md) nainštaluje controller aj chart automaticky.

Konfiguráciu AWS môžeš skontrolovať bez prístupu do AWS.

```bash
helm template tasklist-frontend ./charts/frontend -n tasklist \
  -f ./charts/frontend/values-aws.yaml
```

Skontroluj, že Ingress odkazuje na Service `tasklist-frontend` na porte
`3000` a Service nemá pridelený NodePort.
