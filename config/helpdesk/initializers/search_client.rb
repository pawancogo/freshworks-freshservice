# frozen_string_literal: true
SearchClient::Configuration.configure({
  host: ES_V2_CONFIG[:esv2_service_host],
  product_name: ES_V2_CONFIG[:product_name],
  auth_token: ES_V2_CONFIG[:auth_token]
})
