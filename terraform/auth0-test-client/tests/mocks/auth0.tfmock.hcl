# What the mocked auth0 provider answers in every test file.

mock_data "auth0_tenant" {
  defaults = {
    domain                    = "unstablestudios-dev.us.auth0.com"
    management_api_identifier = "https://unstablestudios-dev.us.auth0.com/api/v2/"
  }
}

mock_data "auth0_connection" {
  defaults = {
    id   = "con_test"
    name = "test-users"
  }
}

mock_resource "auth0_client" {
  defaults = {
    client_id = "ci-client-id"
  }
}

mock_resource "auth0_client_credentials" {
  defaults = {
    client_secret = "ci-client-secret"
  }
}
