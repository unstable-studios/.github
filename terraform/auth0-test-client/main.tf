# The client an app's signed-in tests use on the Auth0 test tenant: it creates
# throwaway users, signs them in without a login page and deletes them
# (@unstable-studios/auth0/testing). One per app, so a leaked secret is one
# app's to rotate.
#
# Pass the auth0 provider that is set to the test tenant, and a doppler
# provider that can write to the config for test values:
#
#   module "auth0_test_client" {
#     source = "git::https://github.com/unstable-studios/.github.git//terraform/auth0-test-client?ref=main"
#     providers = {
#       auth0   = auth0.test
#       doppler = doppler.ci
#     }
#     ...
#   }

locals {
  # The tenants this client may exist on, by their own auth0.com domain. Here
  # and not a variable, so a provider set to a live tenant fails the plan
  # instead of giving a client the right to delete that tenant's users.
  test_tenants = ["unstablestudios-dev.us.auth0.com"]

  # The connection that holds the throwaway users. echo-core's
  # auth0-test-core stack owns it.
  connection_name = "test-users"

  # The host the provider sends its Management API calls to (its `domain`),
  # never a value from the caller. A listed auth0.com name can only be that
  # tenant, so everything the provider does lands there or the plan fails.
  tenant_domain = data.auth0_tenant.current.domain
}

data "auth0_tenant" "current" {}

data "auth0_connection" "test_users" {
  name = local.connection_name
}

resource "auth0_client" "ci" {
  name        = "${var.app} test CI"
  description = "Signed-in tests of ${var.app}: creates, signs in and deletes throwaway users"
  # Confidential, with no login page of its own: it has no callbacks.
  app_type        = "regular_web"
  is_first_party  = true
  oidc_conformant = true

  # password-realm signs a test user in on one named connection, so the tenant
  # needs no default directory. client_credentials is for the Management API.
  # No refresh_token: the tests ask for none, since the app couldn't use this
  # client's.
  grant_types = [
    "http://auth0.com/oauth/grant-type/password-realm",
    "client_credentials",
  ]

  jwt_configuration {
    alg = "RS256"
  }

  lifecycle {
    precondition {
      condition     = contains(local.test_tenants, local.tenant_domain)
      error_message = "The auth0 provider is set to ${local.tenant_domain}, which is not a test tenant. Pass the test tenant's provider to this module (providers = { auth0 = auth0.test })."
    }
  }
}

resource "auth0_client_credentials" "ci" {
  client_id             = auth0_client.ci.client_id
  authentication_method = "client_secret_post"
}

# One client on one connection. Never auth0_connection_clients: it owns the
# connection's whole list and drops every other app's client.
# The test tenant also enables a new client on every connection that exists
# when it is made (its enable_client_connections setting; echo-core's
# auth0-test-core README), so this link is the declared one, not the only one.
resource "auth0_connection_client" "ci_test_users" {
  connection_id = data.auth0_connection.test_users.id
  client_id     = auth0_client.ci.client_id
}

# The scopes are tenant-wide, not held to one connection. The testing package
# deletes only users it marked.
resource "auth0_client_grant" "ci_management" {
  client_id = auth0_client.ci.client_id
  audience  = data.auth0_tenant.current.management_api_identifier
  scopes    = ["create:users", "read:users", "delete:users"]
}

# ---------- Doppler ----------
# What the tests read, in a config that holds only test values. The prefix
# means a value written to the wrong config can't replace a live AUTH0_* one.
# Each waits for the client, so none is written for a tenant the client's
# precondition refused.

resource "doppler_secret" "tenant_domain" {
  project    = var.doppler_project
  config     = var.doppler_config
  name       = "AUTH0_TEST_TENANT_DOMAIN"
  value      = local.tenant_domain
  visibility = "unmasked"

  depends_on = [auth0_client.ci]
}

resource "doppler_secret" "ci_client_id" {
  project    = var.doppler_project
  config     = var.doppler_config
  name       = "AUTH0_TEST_CI_CLIENT_ID"
  value      = auth0_client.ci.client_id
  visibility = "unmasked"
}

resource "doppler_secret" "ci_client_secret" {
  project    = var.doppler_project
  config     = var.doppler_config
  name       = "AUTH0_TEST_CI_CLIENT_SECRET"
  value      = auth0_client_credentials.ci.client_secret
  visibility = "masked"

  lifecycle {
    # The provider reads the secret back as an empty string, with no error,
    # when its own client lacks the scope.
    precondition {
      condition     = auth0_client_credentials.ci.client_secret != ""
      error_message = "Auth0 returned no secret for the CI client. The client the auth0 provider signs in with needs the Management API scope read:client_keys (or read:client_credentials)."
    }
  }
}

resource "doppler_secret" "ci_connection" {
  project    = var.doppler_project
  config     = var.doppler_config
  name       = "AUTH0_TEST_CI_CONNECTION"
  value      = data.auth0_connection.test_users.name
  visibility = "unmasked"

  depends_on = [auth0_client.ci]
}
