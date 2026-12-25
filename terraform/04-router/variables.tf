# Chapter 3: false -> only KVS + function (cells don't exist yet).
# Chapter 8: true  -> distribution with one origin per cell in var.cells.
variable "create_distribution" {
  type    = bool
  default = false
}

# Cells that get an origin. Each needs an applied cell root whose
# alb_dns_name output is not null. Order = default origin first.
variable "cells" {
  type    = list(string)
  default = ["prd-cell-2", "prd-cell-1", "dev-cell-1"]
}
