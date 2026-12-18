# TaskList – nasadenie aplikácie

TaskList je webová aplikácia na evidenciu úloh. Na lokálne spustenie stačí
Minikube a tri Helm charty z tohto repozitára. Obrazy sú verejné, takže
nepotrebuješ vlastný účet Docker Hub ani AWS.

```mermaid
flowchart LR
    local["Lokálny port 30080"] --> web["Frontend :3000"]
    aws["EC2 :30080"] --> traefik["Traefik NodePort"]
    traefik -->|Ingress /| web
    web -->|/api| api["Backend :8080"]
    api --> mongo[("MongoDB :27017")]
```

Prehliadač komunikuje iba s frontendom. Backend a databáza sú prístupné cez
interné služby. Lokálne patrí NodePort frontendu, na AWS ho používa Traefik.

## 1. Rýchly štart v Minikube

Použi Linux na architektúre amd64, Bash, Git, curl a Docker s prístupom
k daemonu bez sudo. Použité verzie sú Docker 29.9.2, Minikube 1.39.0,
kubectl 1.37.2, Kubernetes 1.37.0 a Helm 4.3.1. Skript pridelí profilu
`minikube` 2 CPU a 2560 MiB RAM. Na hostiteľovi musí byť voľný port
`30080`. Publikuje sa na všetkých IPv4 rozhraniach, preto skontroluj
prístup zo siete. Aplikácia nemá prihlásenie.

```bash
git clone https://github.com/ordinaryDamian/fri-uniza-onpk.git
cd fri-uniza-onpk
docker info >/dev/null
bash scripts/start-minikube.sh
kubectl config current-context
kubectl --context=minikube get nodes
```

Očakávaj kontext `minikube` a uzol v stave `Ready`. Nasledujúci postup je
určený pre čisté prostredie. Ak už máš nasadenie, najprv prečítaj časť
[Aktualizácia a dáta](#aktualizácia-a-dáta).

```bash
bash scripts/check-charts.sh
bash scripts/deploy-local.sh
kubectl --context=minikube -n tasklist get deploy,svc,pods -l environment=local
```

[Skript nasadenia](scripts/deploy-local.sh) vytvorí namespace `tasklist`
a cez `helm upgrade --install` postupne nasadí MongoDB, backend a frontend.
Počká na pripravenosť každej vrstvy. Očakávaj jednu repliku databázy
a po dve repliky backendu a frontendu.

## 2. Kontrola aplikácie

Na hostiteľovi otvor [TaskList](http://127.0.0.1:30080).
Pri Remote SSH použi v prehliadači `http://<IP-servera>:30080` z povolenej
siete. Nasledujúce príkazy spúšťaj na hostiteľovi Minikube.

```bash
URL=http://127.0.0.1:30080
curl -fsS "$URL/healthz"
curl -fsS "$URL/version"
curl -fsS "$URL/api/info"
curl -fsS "$URL/api/todos" -o /dev/null -w 'Čítanie úloh HTTP %{http_code}\n'
```

Očakávaj `status=ok`, verziu `1.0.3` na oboch vrstvách,
`databaseConnected=true` a HTTP 200 pri čítaní úloh. V prehliadači
pridaj úlohu, označ ju ako splnenú, obnov stránku a úlohu vymaž.
Pri opakovanom načítaní sleduj názov backend Podu v pätičke.

Po aktualizácii cez Tekton porovnaj `/version` a `/api/info` s výsledkom
`deployed-tag` konkrétneho behu. V [overenom behu](tekton/README.md#overený-beh-105)
obe vrstvy vrátili `1.0.5`. Stĺpec `APP VERSION` v `helm list` zobrazuje
predvolenú verziu z `Chart.yaml`, ktorá pri týchto chartoch zostáva `1.0.3`.

## 3. Konfigurácia a ďalšie postupy

| Chart | Predvolený prístup | Úloha |
|---|---|---|
| [MongoDB](charts/mongodb/README.md) | ClusterIP 27017 | Vytvorí databázu, vlastný ServiceAccount a Secret s generovanými údajmi |
| [Backend](charts/backend/README.md) | ClusterIP 8080 | Číta `MONGO_URL` z kľúča `mongo-url` v Secrete `tasklist-mongodb-auth` |
| [Frontend](charts/frontend/README.md) | NodePort 30080 | Poskytuje web a preposiela požiadavky na API |

V každom charte nájdeš tabuľku hodnôt, schému a pokyny po inštalácii.
Charty verzie `1.2.0` používajú pre web aj API publikovaný tag v tvare
`X.Y.Z`. Pri ručnom nasadení stačí zadať `--set-string image.tag=1.0.4`.
Pätička preberie túto verziu cez `APP_VERSION`. Tekton aj Terraform
nastavujú aj `appVersion`, ktorú chart pri nezhode s tagom odmietne.
Label `environment` rozlišuje `local` a `aws`. Backend overuje pripravenosť
čítaním z databázy cez `/api/todos`.

- [Tekton CI/CD](tekton/README.md) obsahuje postup od inštalácie po overenie nového tagu.
- [AWS cez Terraform](terraform/README.md) pripraví EC2 v školou pridelenom regióne
  `eu-west-1`, Minikube a Traefik. Po teste prostredie odstráň podľa návodu.

### Aktualizácia a dáta

MongoDB ukladá údaje do `emptyDir`. Reštart kontajnera v rovnakom Pode
dáta zachová, nahradenie Podu ich vymaže. **Pred prechodom zo staršej verzie
chartov exportuj potrebné dáta.** Pridanie labelov do šablóny Podu spôsobí
jeho nahradenie. Pri upgrade chart cez `lookup` zachová existujúce
prihlasovacie údaje. Dve aplikačné repliky na jednom uzle nechránia pred
výpadkom celého hostiteľa.

Po reštarte hostiteľa spusti `bash scripts/start-minikube.sh` a skontroluj
Pody. Skript `deploy-local.sh` znovu nasadí predvolené hodnoty z repozitára.
Po nasadení novšieho tagu cez Tekton ho spúšťaj len vtedy, ak sa chceš
vrátiť k týmto hodnotám.

### Vlastný build obrazov

Pri vývoji môžeš z koreňa repozitára zostaviť obrazy aj samostatne.

```bash
docker build -t tasklist-frontend:dev ./frontend
docker build -t tasklist-backend:dev ./backend
```

Obidva Dockerfiles používajú `node:24-bookworm-slim`, produkčné závislosti a
používateľa `node`. Publikované obrazy sú na Docker Hub v repozitároch
[frontend](https://hub.docker.com/r/nadzady1/tasklist-frontend) a
[backend](https://hub.docker.com/r/nadzady1/tasklist-backend).

Pri meraní `docker image inspect --format '{{.Size}}'` pre verziu `1.0.0`
mal frontend pred aj po pridaní `.dockerignore` 339184070 bajtov a backend
350006776 bajtov. Explicitné `COPY` už kopírovalo iba potrebné súbory.

## 4. Riešenie problémov

| Príznak | Kontrola |
|---|---|
| Port 30080 neodpovedá | Over `docker port minikube` a `kubectl -n tasklist get svc`. Existujúci profil môže mať iné mapovanie. Na diagnostiku použi `kubectl -n tasklist port-forward svc/tasklist-frontend 3000:3000` a otvor port 3000 na hostiteľovi. |
| Uzol je NotReady alebo image sa nesťahuje | Pozri `kubectl -n kube-system get pods` a udalosti cez `kubectl describe pod` v príslušnom namespace. Pri probléme s DNS cez VPN môžeš spustiť `ONPK_DNS_OVERRIDE=1 bash scripts/start-minikube.sh`. Prepíše DNS iba v uzle Minikube na 1.1.1.1 a 1.0.0.1. |
| API nečíta dáta | Skontroluj `kubectl -n tasklist logs deployment/tasklist-backend` a `kubectl -n tasklist get svc,endpointslice`. Over `/api/todos`. Samotné `/healthz` kontroluje proces. |
| Chýba verzia po nasadení | Porovnaj `helm list -n tasklist`, `/version`, `/api/info` a výsledky Tektonu. |

## 5. Zastavenie a odstránenie

Na dočasné zastavenie lokálneho klastra použi `minikube stop -p minikube`.
Ak chceš odstrániť všetky tri aplikácie aj testovacie dáta, v bežiacom
lokálnom klastri spusti nasledujúci príkaz.

```bash
helm uninstall --kube-context minikube -n tasklist tasklist-frontend tasklist-backend tasklist-mongodb
```

Zdroje CI/CD zostanú v namespace. AWS prostredie zruš cez
[Terraform destroy](terraform/README.md#zrušenie-prostredia).
