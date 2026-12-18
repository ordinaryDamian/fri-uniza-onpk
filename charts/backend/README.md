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
| `image.tag` | `"1.0.3"` | Verzia Docker obrazu |
| `image.pullPolicy` | `IfNotPresent` | Politika sťahovania obrazu |
| `service.port` | `8080` | Interný port backend služby |
| `mongodb.secretName` | `tasklist-mongodb-auth` | Secret obsahujúci kľúč `mongo-url` |
| `mongodb.database` | `todos` | Názov MongoDB databázy |
| `appVersion` | `"1.0.3"` | Hodnota pre premennú `APP_VERSION` |
| `resources.requests.cpu` | `50m` | Požadované CPU |
| `resources.requests.memory` | `64Mi` | Požadovaná pamäť |
| `resources.limits.cpu` | `250m` | Maximálne CPU |
| `resources.limits.memory` | `256Mi` | Maximálna pamäť |

## Konfigurácia aplikácie

Chart nastavuje premenné prostredia:

- `MONGO_URL` zo Secretu,
- `MONGO_DB` z `mongodb.database`,
- `APP_VERSION` z `appVersion`,
- `PORT` zo `service.port`,
- `INSTANCE_NAME` z názvu aktuálneho Podu pomocou downward API.

Backend Service je typu `ClusterIP` a nie je priamo dostupná mimo klastra.

## Overenie

Spusti `kubectl -n tasklist port-forward svc/tasklist-backend 8080:8080`.
V druhom termináli skontroluj verziu cez
`curl -fsS http://127.0.0.1:8080/api/info`. Endpoint `/healthz` kontroluje
proces. Funkčné čítanie z MongoDB overí až požiadavka na `/api/todos`.

Ak sa zmení adresa MongoDB v Secrete, reštartuj backend cez
`kubectl -n tasklist rollout restart deployment/tasklist-backend`, aby Pody
načítali nové premenné prostredia.
