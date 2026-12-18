# TaskList na AWS cez Terraform

Príkazy spúšťaj z koreňa verejného repozitára. Terraform vytvorí vlastnú VPC,
verejnú podsieť, Internet Gateway, smerovanie, Security Group, SSH key pair
a jednu Ubuntu 24.04 EC2 `t3.medium` s 30 GiB šifrovaným gp3 diskom.
Použi školou pridelený región Írsko (`eu-west-1`). EC2 je spoplatnená.
Po každom teste vrátane neúspešného bootstrapu prostredie odstráň.

## Predpoklady

- Git, Terraform 1.17.1 alebo kompatibilná oprava série 1.17, AWS CLI v2,
  SSH klient, curl a profil AWS `onpk`.
- Verejný commit s aktuálnymi chartmi a súborom [traefik-values.yaml](traefik-values.yaml)
  v repozitári `ordinaryDamian/fri-uniza-onpk`. Pri práci s vlastným forkom
  uprav aj URL v [user-data.sh.tftpl](user-data.sh.tftpl).
- SSH kľúč a jedna verejná IPv4 zariadenia, z ktorého sa pripájaš.
  Pre SSH aj web sa použije rovnaká adresa s maskou `/32`.

Ak profil ešte nemáš, vytvor ho príkazom `aws configure --profile onpk`.
Over konto, verejnú adresu a aktuálny commit.

```bash
aws sts get-caller-identity --profile onpk
curl -4 -fsS https://checkip.amazonaws.com
git status -sb
git rev-parse HEAD
git ls-remote origin refs/heads/main
```

Pri nasadení aktuálnej vetvy main musia byť oba odtlačky rovnaké.
Zmeny existujúce iba na disku sa na EC2 nedostanú.

## Lokálna konfigurácia

Ak ešte nemáš SSH kľúč, vytvor ho cez `ssh-keygen -t ed25519 -f ~/.ssh/onpk-aws`.
Existujúci kľúč neprepisuj. Nasledujúci príklad používa túto cestu.

Vytvor lokálny súbor `terraform/terraform.tfvars` podľa príkladu a nahraď
obidve ukážkové hodnoty. Do `ssh_public_key` patrí obsah súboru s príponou
`.pub`. Súkromný kľúč zostáva na tvojom počítači.

```hcl
allowed_cidr   = "203.0.113.10/32"
ssh_public_key = "ssh-ed25519 NAHRAD_VEREJNYM_KLUCOM"
```

Premenná `git_revision` je povinná. Nastav ju na celý verejný commit SHA
v shelli, v ktorom budeš používať Terraform. Po otvorení nového terminálu
obnov tú istú hodnotu. Môžeš ju uložiť aj priamo do `terraform.tfvars`.
Voliteľné hodnoty `app_node_port` a `app_version` majú predvolené hodnoty
`30080` a `1.0.3`. Príkazy nižšie vyberú overenú verziu `1.0.5`.
Zvolený tag musí existovať pre oba obrazy na Docker Hube.

```bash
export TF_VAR_git_revision="$(git rev-parse HEAD)"
export TF_VAR_app_version=1.0.5
terraform -chdir=terraform init
terraform -chdir=terraform fmt -check
terraform -chdir=terraform validate
terraform -chdir=terraform plan -out=onpk.tfplan
```

Skontroluj región, povolenú IP, porty, počet zdrojov a zmeny EC2.
Zmena `user_data` vrátane novej revízie môže nahradiť inštanciu aj jej dáta.
Až po kontrole aplikuj čerstvý plán.

```bash
terraform -chdir=terraform apply onpk.tfplan
URL="$(terraform -chdir=terraform output -raw application_url)"
IP="$(terraform -chdir=terraform output -raw public_ip)"
ssh -i ~/.ssh/onpk-aws "ubuntu@$IP"
```

Výstup `ssh_command` sa hodí pri použití SSH agenta. Ak SSH ešte neodpovedá,
počkaj na štart Ubuntu. Dokončenie Terraformu nezaručuje dokončený cloud-init.

## Ako funguje bootstrap

Cloud-init nainštaluje Docker, kubectl 1.37.2, Minikube 1.39.0 a Helm 4.3.1.
Spustí Kubernetes 1.37.0 a načíta zvolený commit. Nasadí MongoDB, Traefik
(chart 43.3.1 s overením SHA-256), backend a frontend s
[hodnotami AWS](../charts/frontend/values-aws.yaml). Všetky tri aplikačné
charty dostanú `environment=aws`.

HTTP port Traefiku používa rovnakú hodnotu ako Security Group, publikovaný
port Minikube a `application_url`. Ingress triedy `traefik` prijíma cestu
`/` na IP adrese bez povinnej domény. Smeruje aj `/api` na frontend, ktorý
požiadavku prepošle backendu. Všetky tri aplikačné služby sú ClusterIP.
Verejný prístup je cez HTTP a iba z povolenej adresy. Používaj testovacie dáta.

## Kontrola na EC2

```bash
sudo cloud-init status --wait
sudo tail -n 40 /var/log/onpk-bootstrap.log
test -f /var/lib/onpk-bootstrap-complete && echo "Bootstrap dokončený"
kubectl get nodes
kubectl -n ingress-system get deploy,svc
kubectl get ingressclass traefik
kubectl -n tasklist get deploy,pods,svc,ingress -l environment=aws
exit
```

Očakávaj `done`, pripravený uzol, Traefik s jedným HTTP NodePortom a
päť aplikačných Podov. Súbor o dokončení vznikne po kontrole oboch verzií,
pripojenia a čítania z databázy cez Ingress.

## Kontrola z povolenej siete

```bash
URL="$(terraform -chdir=terraform output -raw application_url)"
echo "$URL"
curl -fsS "$URL/version"
curl -fsS "$URL/api/info"
curl -fsS "$URL/api/todos" -o /dev/null -w 'HTTP %{http_code}\n'
```

Otvor URL v prehliadači, pridaj úlohu, označ ju ako hotovú, obnov stránku
a úlohu vymaž. Pri HTTP 404 over triedu a pravidlo cez
`kubectl -n tasklist describe ingress tasklist-frontend`. Pri HTTP 503
skontroluj `kubectl -n tasklist get endpointslice`. Pri timeoute porovnaj
aktuálnu verejnú IP s `allowed_cidr` a port s `docker port minikube` na EC2.

## Zrušenie prostredia

Vráť sa do pôvodného lokálneho terminálu. Uchovaj lokálny Terraform state
až do zrušenia všetkých zdrojov. Pred potvrdením skontroluj účet a plán
odstránenia. Ak bootstrap zlyhal, stále použi ten istý Terraform adresár.

```bash
INSTANCE_ID="$(terraform -chdir=terraform output -raw instance_id)"
terraform -chdir=terraform destroy
terraform -chdir=terraform state list
aws ec2 describe-instances --profile onpk --region eu-west-1 \
  --instance-ids "$INSTANCE_ID" --query 'Reservations[].Instances[].State.Name' \
  --output text --no-cli-pager
```

Po úspešnom odstránení má byť zoznam prázdny a EC2 v stave `terminated`.
Ak sa pri zlyhaní inštancia vôbec nevytvorila, preskoč príkazy s jej ID
a odstráň zvyšné vytvorené zdroje. V konzole over aj odstránenie disku
a sieťových zdrojov projektu. State, plány, prístupové údaje a tfvars
nepatria do Gitu. Súbor `.terraform.lock.hcl` sa verzionuje.

## Overenie verzie 1.0.5

V regióne `eu-west-1` vytvoril Terraform 12 zdrojov. Cloud-init načítal
[commit 8d9ad82](https://github.com/ordinaryDamian/fri-uniza-onpk/commit/8d9ad82027890bcebdf7c2c95b11212669630e18)
z verejného repozitára a overil kontrolný súčet chartu Traefiku.
Inštalácia prebehla cez `user_data` bez ručného zásahu do nasadenia.
Cloud-init skončil v stave `done`. Všetkých päť aplikačných Podov bolo
pripravených bez reštartov. Tri služby aplikácie mali typ `ClusterIP`
a NodePort `30080` patril Traefiku.

Z povolenej IPv4 prešlo cez Ingress načítanie webu, kontrola verzie
oboch vrstiev a vytvorenie, dokončenie, načítanie a vymazanie úlohy.
V tejto sérii požiadaviek odpovedala jedna z dvoch pripravených replík API.

Po teste Terraform odstránil všetkých 12 zdrojov. Zoznam v
`terraform state list` bol prázdny. AWS potvrdilo stav inštancie
`terminated` a pri kontrole podľa ID disku vrátilo nula EBS diskov.
