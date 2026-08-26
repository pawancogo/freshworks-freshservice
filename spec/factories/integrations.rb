# frozen_string_literal: true
FactoryBot.define do
  factory :application, class: Integrations::Application do |_t|
    name { "Test integration" }
    display_name { "app_name" }
    listing_order { 23 }
    options do HashWithIndifferentAccess.new(keys_order: [:api_key, :updates],
              api_key: { type: :text, required: true, label: "integrations_label", info: "integrations_info" },
              updates: { type: :checkbox, label: "integrations_updates" }) end
    application_type { "application" }
  end

  factory :installed_application, class: Integrations::InstalledApplication do
    # t.application_id 23
    configs { HashWithIndifferentAccess.new({ inputs: { api_key: 'dummytoken', updates: 1} }) }
  end

  factory :authorization, class: Authorization do |_t|
    provider { "facebook" }
    uid { "12345678" }
    user_id { 2 }
  end

  factory :integrated_resource, class: 'Integrations::IntegratedResource' do
    installed_application_id { 5 }
    remote_integratable_id { "FD-1" }
    local_integratable_id { 1 }
    local_integratable_type { "issue-tracking" }
  end

  factory :widget, class: Integrations::Widget do |_t|
    name { "Test Application" }
    description { "Test description" }
    script { "script" }
    application_id { 1 }
    options { HashWithIndifferentAccess.new({display_in_pages: [:helpdesk_tickets_show_page_side_bar]}) }
  end

  factory :integration_user_credential, class: Integrations::UserCredential do |_t|
    installed_application_id { 1 }
    user_id { 1 }
    auth_info do HashWithIndifferentAccess.new({ refresh_token: "dummytoken",
                      oauth_token: 'dummytoken',
                      email: "sathish@freshdesk.com"}) end
  end

  factory :create_webhooks, class: ApiWebhooksController do |_t|
    name { "Test_Webhook" }
    description { "Test_description" }
    match_type { "any" }
    filter_data { "Test data" }
    action_data { "Test action data" }
    rule_type { 13 }
    active { 1 }
  end

  factory :okta_account, class: Integrations::OktaAccount do |_t|
    name { "Config #{Time.now.to_f}" }
    type { 'okta' }
    service_type { 3 }
    org_url { 'http://test_account.okta.com' }
    api_token { 'test_token_1' }
    last_audit_time { Time.zone.now }
  end

  factory :azure_ad_account, class: Integrations::AzureAdAccount do |_t|
    name { "Config #{Time.now.to_f}" }
    type { 'azure_ad' }
    service_type { 4 }
    active_directory_domain { 'http://test.onmicrosoft.com' }
    client_id { 'test1-clientid2-generated3-for4-azure5' }
    secret_key { 'test_secret_key' }
    last_audit_time { Time.zone.now }
  end

  factory :gsuite_account, class: Integrations::GsuiteAccount do |_t|
    name { "Config #{Time.now.to_f}" }
    type { 'gsuite' }
    service_type { 5 }
    private_key { "test_private_key" }
    private_key_identifier { "test1234private_key_idtest1234" }
    client_email { "test-gsuite@test-gsuite-275206.iam.gserviceaccount.com" }
    domain { "test_domain" }
    subject { "test_subject" }
    last_audit_time { Time.zone.now }
  end
end
