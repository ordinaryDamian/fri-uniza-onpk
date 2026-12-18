# Backend Helm chart

Helm chart nasadí backend aplikácie TaskList a pripojí ho k MongoDB.

Vytvorí Deployment s dvoma replikami a internú Service na porte 8080.

## Predpoklady

V rovnakom Kubernetes namespace musí existovať Secret vytvorený MongoDB chartom.
Predvolený názov Secretu je `tasklist-mongodb-auth`.

## Inštalácia

Príkazy spúšťaj z koreňa repozitára.

```bash
helm upgrade --install tasklist-backend ./charts/backend \
  --namespace tasklist --wait --timeout 5m
```

## Parametre

| Parameter | Predvolená hodnota | Popis |
|---|---:|---|
| `environment` | `local` | Label prostredia na objektoch a Podoch, hodnoty `local` a `aws` |
| `replicaCount` | `2` | Počet backend replík |
| `image.repository` | `nadzady1/tasklist-backend` | Repozitár Docker obrazu |
| `image.tag` | `"1.0.3"` | Verzia obrazu v tvare `X.Y.Z` |
| `image.pullPolicy` | `IfNotPresent` | Politika sťahovania obrazu |
| `service.port` | `8080` | Interný port backend služby |
| `mongodb.secretName` | `tasklist-mongodb-auth` | Secret obsahujúci kľúč `mongo-url` |
| `mongodb.database` | `todos` | Názov MongoDB databázy |
| `appVersion` | `""` | Preberie `image.tag`. Explicitná verzia sa s ním musí zhodovať. |
| `resources.requests.cpu` | `50m` | Požadované CPU |
| `resources.requests.memory` | `64Mi` | Požadovaná pamäť |
| `resources.limits.cpu` | `250m` | Maximálne CPU |
| `resources.limits.memory` | `256Mi` | Maximálna pamäť |

CPU zadávaj ako kladný reťazec v millicores (napr. `250m`) alebo v jadrách
s najviac tromi desatinnými miestami (napr. `"0.5"`). Pamäť zadaj ako kladný
reťazec v bajtoch alebo s jednotkou, napr. `128Mi`, `1Gi` alebo `500M`.

## Konfigurácia aplikácie

Chart nastavuje premenné prostredia:

- `MONGO_URL` zo Secretu,
- `MONGO_DB` z `mongodb.database`,
- `APP_VERSION` podľa `image.tag`,
- `PORT` zo `service.port`,
- `INSTANCE_NAME` z názvu aktuálneho Podu pomocou downward API.

Backend Service je typu `ClusterIP` a nie je priamo dostupná mimo klastra.

## Overenie

Spusti `kubectl -n tasklist port-forward svc/tasklist-backend 8080:8080`.
V druhom termináli skontroluj verziu cez
`curl -fsS http://127.0.0.1:8080/api/info`. Endpoint `/healthz` kontroluje
proces pri štarte aj počas behu. Readiness každých 10 sekúnd kontroluje
čítanie cez `/api/todos` s timeoutom 3 sekundy. Po troch neúspechoch Pod
prestane prijímať požiadavky cez Service. Samotný výpadok MongoDB nespustí
reštart procesu backendu.

Ak sa zmení adresa MongoDB v Secrete, reštartuj backend cez
`kubectl -n tasklist rollout restart deployment/tasklist-backend`, aby Pody
načítali nové premenné prostredia.
