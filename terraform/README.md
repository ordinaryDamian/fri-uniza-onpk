# AWS infraštruktúra pre TaskList

Terraform vytvorí VPC, verejný subnet, Internet Gateway, smerovanie,
Security Group, SSH key pair a jednu EC2 inštanciu s Minikube.

Región je `eu-west-1` (Írsko), ktorý bol pridelený školou namiesto
regiónu Frankfurt uvedeného v zadaní.

## Predpoklady

- Terraform `1.17.1`
- AWS CLI a nakonfigurovaný profil `onpk`
- existujúci lokálny SSH kľúč
- verejné Docker Hub images aplikácie vo verzii `1.0.2`

## Lokálna konfigurácia

V priečinku `terraform` vytvorte ignorovaný súbor `terraform.tfvars`:

```hcl
allowed_cidr   = "VASA_VEREJNA_IPV4/32"
ssh_public_key = "VAS_VEREJNY_SSH_KLUC"
```

SSH aj frontend sú dostupné iba z nastavenej IPv4 adresy.
Súkromný SSH kľúč sa do AWS ani do repozitára neukladá.

AWS provider používa profil `onpk`. Prihlasovacie údaje nie sú v Terraform
konfigurácii.

## Nasadenie

Príkazy sa spúšťajú z koreňa repozitára:

```bash
terraform -chdir=terraform init
terraform -chdir=terraform fmt -check
terraform -chdir=terraform validate
terraform -chdir=terraform plan -out=onpk.tfplan
terraform -chdir=terraform apply onpk.tfplan
```

Predvolene sa vytvorí EC2 `t3.medium` so šifrovaným 30 GiB gp3 diskom.
Ubuntu 24.04 image sa vyberá od vydavateľa Canonical.

Bootstrap cez `user_data` automaticky:

1. nainštaluje Docker, kubectl, Minikube a Helm,
2. spustí Minikube s publikovaným portom frontendu,
3. naklonuje repozitár a vyberie pripnutý commit,
4. nasadí tri Helm charty s aplikačnou verziou `1.0.2`.

Dokončenie `terraform apply` ešte neznamená dokončenie bootstrapu.

## Kontrola na EC2

SSH príkaz a URL aplikácie sú dostupné v Terraform outputs.

Po pripojení na EC2:

```bash
sudo cloud-init status
sudo tail -n 60 /var/log/onpk-bootstrap.log
test -f /var/lib/onpk-bootstrap-complete && echo "Bootstrap dokončený"
kubectl get nodes
kubectl get deployment,pods,service -n tasklist
```

Frontend je dostupný na `http://<verejna-IP-EC2>:30080`.
Backend a MongoDB používajú interné služby typu ClusterIP.

## Overený test

- Cloud-init úspešne dokončil automatickú prípravu inštancie.
- Kubernetes node bol Ready a všetkých päť Podov bežalo bez reštartov.
- Frontend aj backend zobrazovali verziu `1.0.2`.
- Verejný endpoint `/api/info` vrátil `databaseConnected: true`.
- Bolo overené pridanie úlohy, označenie ako dokončenej a prístup
  z ďalšieho zariadenia v povolenej sieti.

## Zrušenie prostredia

Po teste alebo prezentácii:

```bash
terraform -chdir=terraform destroy
terraform -chdir=terraform state list
```

Pri overenom teste bolo odstránených všetkých 12 zdrojov.
State zostal bez resources a EC2 mala stav `terminated`.

Terraform state je lokálny. State a jeho zálohy treba uchovať počas existencie
infraštruktúry; obsahujú údaje potrebné na jej správu a odstránenie.
State, uložené plány, tfvars a adresár `.terraform/` sa necommitujú.
Súbor `.terraform.lock.hcl` sa verzionuje.

MongoDB používa `emptyDir`; zrušením prostredia sa testovacie dáta stratia.
