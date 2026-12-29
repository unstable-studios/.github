# Offline: both providers are mocked. Run with `terraform init && terraform test`.

mock_provider "auth0" {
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
}

mock_provider "doppler" {}

variables {
  app             = "my-app"
  doppler_project = "my-app"
}

run "creates_the_client_on_the_test_tenant" {
  assert {
    condition     = auth0_client.ci.name == "my-app test CI"
    error_message = "The client is named after the app."
  }

  assert {
    condition = toset(auth0_client.ci.grant_types) == toset([
      "http://auth0.com/oauth/grant-type/password-realm",
      "client_credentials",
    ])
    error_message = "The client has the password-realm and client_credentials grants and no other."
  }

  assert {
    condition     = toset(auth0_client_grant.ci_management.scopes) == toset(["create:users", "read:users", "delete:users"])
    error_message = "The Management API grant is the three user scopes and no other."
  }

  assert {
    condition     = auth0_client_grant.ci_management.audience == "https://unstablestudios-dev.us.auth0.com/api/v2/"
    error_message = "The grant is for the tenant's own Management API."
  }

  assert {
    condition     = auth0_connection_client.ci_test_users.connection_id == "con_test"
    error_message = "The client is enabled on the test-users connection."
  }
}

run "writes_the_values_the_tests_read" {
  assert {
    condition     = doppler_secret.tenant_domain.name == "AUTH0_TEST_TENANT_DOMAIN" && doppler_secret.tenant_domain.value == "unstablestudios-dev.us.auth0.com"
    error_message = "AUTH0_TEST_TENANT_DOMAIN is the tenant the provider is signed in to."
  }

  assert {
    condition     = doppler_secret.ci_client_id.name == "AUTH0_TEST_CI_CLIENT_ID" && doppler_secret.ci_client_id.value == "ci-client-id"
    error_message = "AUTH0_TEST_CI_CLIENT_ID is the client's ID."
  }

  assert {
    condition     = doppler_secret.ci_client_secret.name == "AUTH0_TEST_CI_CLIENT_SECRET" && doppler_secret.ci_client_secret.visibility == "masked"
    error_message = "AUTH0_TEST_CI_CLIENT_SECRET is masked."
  }

  assert {
    condition     = doppler_secret.ci_connection.name == "AUTH0_TEST_CI_CONNECTION" && doppler_secret.ci_connection.value == "test-users"
    error_message = "AUTH0_TEST_CI_CONNECTION is the test-users connection."
  }

  assert {
    condition = alltrue([
      for secret in [doppler_secret.tenant_domain, doppler_secret.ci_client_id, doppler_secret.ci_client_secret, doppler_secret.ci_connection] :
      secret.project == "my-app" && secret.config == "base"
    ])
    error_message = "Every value goes to the caller's Doppler project, config base unless another is given."
  }
}

run "refuses_a_tenant_that_is_not_a_test_tenant" {
  command = plan

  override_data {
    target = data.auth0_tenant.current
    values = {
      domain                    = "live-tenant.us.auth0.com"
      management_api_identifier = "https://live-tenant.us.auth0.com/api/v2/"
    }
  }

  expect_failures = [auth0_client.ci]
}

run "refuses_an_app_name_that_is_not_a_slug" {
  command = plan

  variables {
    app = "My App"
  }

  expect_failures = [var.app]
}
