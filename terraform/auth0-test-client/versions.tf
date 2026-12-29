terraform {
  # 1.7 for the mock providers in tests/.
  required_version = ">= 1.7"

  required_providers {
    auth0 = {
      source = "auth0/auth0"
      # 1.56 for auth0_connection_client, which before it could keep a link in
      # state that was no longer enabled.
      version = ">= 1.56"
    }
    doppler = {
      source  = "DopplerHQ/doppler"
      version = ">= 1.14"
    }
  }
}
