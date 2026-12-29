variable "app" {
  description = "The app's slug, as its repo is named (vtdb-editor, say). The client is named after it."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.app))
    error_message = "app is a slug: lowercase letters, digits and single hyphens."
  }
}

variable "doppler_project" {
  description = "Doppler project the AUTH0_TEST_* values are written to."
  type        = string
}

variable "doppler_config" {
  description = "Doppler config the AUTH0_TEST_* values are written to: one that holds only test values, since the test job reads all of it. The doppler provider passed to the module must be able to write to it."
  type        = string
  default     = "ci"

  validation {
    condition     = !contains(["base", "release", "prd"], var.doppler_config)
    error_message = "doppler_config is a config for test values only. base, release and prd hold live secrets, and whatever runs the tests reads the whole config."
  }
}
