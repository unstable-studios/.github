variable "app" {
  description = "The app's slug, as its repo is named (vtdb-editor, say). Names the client and marks what belongs to the app."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.app))
    error_message = "app is a slug: lowercase letters, digits and single hyphens."
  }
}

variable "doppler_project" {
  description = "Doppler project the AUTH0_TEST_* values are written to. The caller's Doppler token must be able to write to it."
  type        = string
}

variable "doppler_config" {
  description = "Doppler config the AUTH0_TEST_* values are written to."
  type        = string
  default     = "base"
}
