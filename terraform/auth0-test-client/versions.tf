terraform {
  # 1.7 for the mock providers in tests/.
  required_version = ">= 1.7"

  required_providers {
    auth0 = {
      source  = "auth0/auth0"
      version = ">= 1.33"
    }
    doppler = {
      source  = "DopplerHQ/doppler"
      version = ">= 1.14"
    }
  }
}
