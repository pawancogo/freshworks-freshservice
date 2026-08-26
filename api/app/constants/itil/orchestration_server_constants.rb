# frozen_string_literal: true
module Itil::OrchestrationServerConstants
  config = Psych::load_file(File.join(Rails.root, 'config', 'wf_osr_config.yml'))[Rails.env].deep_symbolize_keys!
  PERMITTED_VALUES = %w(name description flintUid)
  SANITIZED_ATTR = %w(name description)
  MODIFY_ACTIONS = %I(create update regenerate_token)
  OSR_PAGINATION_COUNT = 15
  OSR_INDEX_URL = "#{config[:tenant_url]}/%{account_id}/osr?count=%{per_page}&start=%{start}"
  OSR_CREATE_URL = "#{config[:tenant_url]}/%{account_id}/osr?account_name=%{account_name}"
  OSR_URL = "#{config[:tenant_url]}/%{account_id}/osr/%{id}"
  OSR_UPDATE_URL = "#{config[:tenant_url]}/%{account_id}/osr"
  OSR_SEARCH_URL = "#{config[:tenant_url]}/%{account_id}/osr?%{search_string}"
  OSR_REGENERATE_URL = "#{config[:tenant_url]}/%{account_id}/osr/regenerate/%{id}"
  OSR_AUTH_KEY = { 'Authorization' => 'Basic ' + Base64.strict_encode64("#{config[:header_key]}:#{config[:header_auth]}") }
  WINDOWS_INSTALLER = config[:windows_installer]
  FLINT_WEB_REQ = "#{config[:webrequest_url]}/%{account_id}/services/run/f6bbf4883f8b568eaf29a6b8d8869e94"
  FLINT_ORCH_REQ = "#{config[:tenant_url]}/%{account_id}/trigger/orchestration/%{app_name}/%{action_name}"
  HAGRID_ORCH_URL = "#{config[:hagrid_url]}/%{app_name}/%{action_name}"
end
