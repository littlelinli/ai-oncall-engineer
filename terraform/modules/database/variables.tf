variable "tables" {
  description = "Tables to create: key = short name used in outputs, keys are strings (S)"
  type = map(object({
    name          = string
    hash_key      = string
    range_key     = optional(string)
    ttl_attribute = optional(string)
  }))
}
