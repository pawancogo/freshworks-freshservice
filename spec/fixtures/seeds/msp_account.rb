# frozen_string_literal: true

# Clear thread data
Thread.current[:client_ip] = nil
Thread.current[:shard_name_payload] = nil
Thread.current[:account] = nil
Thread.current[:portal] = nil
Thread.current[:user] = nil
Thread.current[:message_uuid] = nil
Thread.current[:custom_labels] = nil
Thread.current[:custom_request_store] = nil
Thread.current[:original_user_rec] = nil
Thread.current[:email_config] = nil
Thread.current[:workspace] = nil
Thread.current[:api_v1_blk] = nil
PreBootstrapMigrations.run_all
msp_account_name = Faker::Internet.domain_word
signup = Signup.new(
  account_name: msp_account_name,
  account_domain: msp_account_name,
  account_mode: 'msp',
  locale: I18n.default_locale,
  user_name: Faker::Internet.username,
  user_email: Faker::Internet.email,
  user_helpdesk_agent: true,
  user_api_key_enabled: true,
  ws_signup_params: {}
)
signup.save
signup.account.make_current
