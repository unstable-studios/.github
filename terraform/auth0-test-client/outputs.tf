output "tenant_domain" {
  description = "The test tenant's auth0.com domain (AUTH0_TEST_TENANT_DOMAIN)"
  value       = local.tenant_domain
}

output "client_id" {
  description = "The CI client's ID (AUTH0_TEST_CI_CLIENT_ID)"
  value       = auth0_client.ci.client_id
}

output "connection_id" {
  description = "ID of the connection that holds the test users, for the app's own auth0_connection_client resources"
  value       = data.auth0_connection.test_users.id
}

output "connection_name" {
  description = "Name of the connection that holds the test users (AUTH0_TEST_CI_CONNECTION)"
  value       = data.auth0_connection.test_users.name
}
