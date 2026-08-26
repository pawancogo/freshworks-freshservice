# frozen_string_literal: true
module Freshdesk::Constants
  config = Psych::load_file(File.join(Rails.root, 'config', 'freshdesk.yml'))[Rails.env].deep_symbolize_keys!
  SECRET_TOKEN = config[:auth_token]
  ACCOUNT_VALIDATION_DIGEST = config[:account_validation_digest]
  ISSUER = 'freshservice'
  CONN_TIMEOUT = 20
  CONN_CB = FreshRequest::RedisUrlCb.new(
    max_failures: 3,
    trip_off_interval: 20,
    auto_on_after: 20,
    redis_client: $redis_integrations,
    namespace: 'FRESHDESK_INTEGRATION'
  )
  FD_CHECK_DOMAIN_BASE_URL = config[:account_validation_endpoint]
  FD_CONNTECT_URL = '%{domain}/api/channel/v2/product-integrations/freshservice/link-account'
  FD_UNLINK_URL = '%{domain}/api/channel/v2/product-integrations/%{id}'
  FD_TICKET_URL = '%{domain}/api/channel/v2/tickets/%{id}?include=field_info,requester,responder,resolved_properties'
  FD_NOTES_URL = '%{domain}/api/channel/v2/tickets/%{id}/conversations?include=requester&per_page=%{per_page}&page=%{page}'
  FD_PUBLIC_NOTES_URL = '%{domain}/api/channel/v2/tickets/%{id}/conversations?include=requester&per_page=%{per_page}&page=%{page}&private=%{private_replies}'
  FD_FIELD_MAP_URL = '%{domain}/api/channel/v2/product-integrations/%{id}'
  OBJECT_REFERENCE = '%{domain}/api/channel/v2/product-integrations/%{id}/object-references'
  FD_TICKET_FIELDS = '%{domain}/api/channel/v2/ticket_fields'
  RECORDS_PER_PAGE = 30
  RECORDS_PAGE_LOAD = 3
  PAGE_START = 1
  LINK_ACCOUNT_PERMITTED_ATTR = [:api_token, :fd_domain]
  LINK_FD_ACCOUNT_PERMITTED_ATTR = [:fd_domain, :api_key, :domain]
  NOTE_PRELOAD_ASSOC = [:schema_less_note, :note_body, :attachments, :notable, :user]
  NOTE_FILTERABLE_FIELDS = %w(private incoming)
  USER_SESSION_ACTIONS = %w[ticket_freshdesk freshdesk_ticket_conversations link_fd_account unlink_fd_account field_mapping]
end
