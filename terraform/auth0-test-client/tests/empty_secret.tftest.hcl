# Its own file, so the credentials are made in this run: a run in a file that
# already applied them keeps the secret it has.

mock_provider "auth0" {
  source = "./tests/mocks"
}

mock_provider "doppler" {}

variables {
  app             = "my-app"
  doppler_project = "my-app"
}

# An apply: the secret is known only once the credentials exist.
run "refuses_an_empty_client_secret" {
  override_resource {
    target = auth0_client_credentials.ci
    values = {
      client_secret = ""
    }
  }

  expect_failures = [doppler_secret.ci_client_secret]
}
