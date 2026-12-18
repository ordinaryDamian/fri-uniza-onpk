# MongoDB Helm chart

Helm chart nasadí jednu MongoDB 7 inštanciu pre aplikáciu TaskList.

Vytvorí Deployment s jednou replikou a stratégiou Recreate, internú Service
typu ClusterIP, Secret a ServiceAccount. Backend musí byť v rovnakom namespace.

## Identita Podu

Pod používa ServiceAccount s názvom release (predvolene `tasklist-mongodb`).
MongoDB nepotrebuje prístup ku Kubernetes API. Účet nemá vlastný RoleBinding
a automatické pripájanie API tokenu je vypnuté na účte aj v šablóne Podu.
Kubelet poskytne prihlasovacie údaje cez `secretKeyRef`.

Pri aktualizácii staršieho nasadenia sa zmení identita Podu. Pred prechodom
si pozri [upozornenie o dátach](#úložisko).

## Inštalácia

Príkazy spúšťaj z koreňa repozitára.

```bash
helm upgrade --install tasklist-mongodb ./charts/mongodb \
  --namespace tasklist \
  --create-namespace --wait --timeout 5m
```

## Parametre

| Parameter | Predvolená hodnota | Popis |
|---|---:|---|
| `environment` | `local` | Label prostredia na objektoch a Podoch, hodnoty `local` a `aws` |
| `image.repository` | `mongo` | Repozitár Docker obrazu MongoDB |
| `image.tag` | `"7"` | Tag MongoDB 7, napr. `7`, `7.0` alebo `7.0.14` |
| `image.pullPolicy` | `IfNotPresent` | Politika sťahovania obrazu |
| `service.port` | `27017` | Interný port služby MongoDB |
| `resources.requests.cpu` | `100m` | Požadované CPU |
| `resources.requests.memory` | `256Mi` | Požadovaná pamäť |
| `resources.limits.cpu` | `500m` | Maximálne CPU |
| `resources.limits.memory` | `512Mi` | Maximálna pamäť |

CPU zadávaj ako kladný reťazec v millicores (napr. `250m`) alebo v jadrách
s najviac tromi desatinnými miestami (napr. `"0.5"`). Pamäť zadaj ako kladný
reťazec v bajtoch alebo s jednotkou, napr. `128Mi`, `1Gi` alebo `500M`.

## Prihlasovacie údaje

Chart vytvorí Secret `<release>-auth` s kľúčmi:

- `username`
- `password`
- `mongo-url`

Šablóna pri prvej inštalácii vygeneruje meno a heslo a zostaví `mongo-url`
s autentifikáciou voči databáze `admin`. Pri upgrade načíta existujúce
údaje cez `lookup`. Pri zmenenom názve release uprav `mongodb.secretName`
v backend charte. Na kontrolu používaj `kubectl -n tasklist get secret
tasklist-mongodb-auth` bez výpisu hodnôt. Pri skúšobnej inštalácii použi
`--dry-run=client --hide-secret`.

## Úložisko

MongoDB používa `emptyDir`. Dáta prežijú reštart kontajnera v rovnakom Pode,
ale po odstránení alebo nahradení Podu sa stratia.

Zmena labelov v šablóne Podu môže spôsobiť jeho nahradenie aj pri upgrade.
Pred aktualizáciou exportuj dáta, ktoré potrebuješ zachovať.
