variable "project_name" {
  description = "Prefix nazvov AWS zdrojov"
  type        = string
  default     = "onpk-tasklist"
}

variable "vpc_cidr" {
  description = "IPv4 rozsah VPC"
  type        = string
  default     = "10.20.0.0/16"
}

variable "public_subnet_cidr" {
  description = "IPv4 rozsah verejneho subnetu"
  type        = string
  default     = "10.20.1.0/24"
}

variable "instance_type" {
  description = "Typ EC2 instancie pre Minikube"
  type        = string
  default     = "t3.medium"
}

variable "allowed_cidr" {
  description = "Verejna IPv4 adresa klienta vo formate x.x.x.x/32"
  type        = string

  validation {
    condition = (
      can(cidrnetmask(var.allowed_cidr)) &&
      can(regex("/32$", var.allowed_cidr))
    )
    error_message = "Zadajte jednu platnu IPv4 adresu s maskou /32."
  }
}

variable "ssh_public_key" {
  description = "Verejny SSH kluc na pristup k EC2"
  type        = string
}

variable "app_node_port" {
  description = "NodePort frontendu"
  type        = number
  default     = 30080

  validation {
    condition = (
      var.app_node_port == floor(var.app_node_port) &&
      var.app_node_port >= 30000 &&
      var.app_node_port <= 32767
    )
    error_message = "NodePort musi byt cele cislo od 30000 do 32767."
  }
}