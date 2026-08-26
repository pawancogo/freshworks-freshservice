load "#{Rails.root}/app/models/user.rb"
require Rails.root.join('lib/pre_bootstrap_migrations')

unless Account.current
  if Account.count == 0
    # Run pre-bootstrap migrations before account creation
    PreBootstrapMigrations.run_all
    signup = Signup.new(
      account_name: 'Test Account',
      account_domain: 'localhost',
      locale: I18n.default_locale,
      user_name: 'Support',
      user_password: 'test1234',
      user_password_confirmation: 'test1234',
      user_email: Helpdesk::EMAIL[:sample_email],
      user_helpdesk_agent: true,
      user_api_key_enabled: true,
      ws_signup_params: {}
    )
    signup.save
    signup.account.make_current
    unless Rails.env.eql?('test')
      protocol = Rails.env.eql?('staging') ? 'https://' : 'http://'
      port = Rails.env.eql?('staging') ? '' : ':3000'
      redirection_url = Account.current.main_portal_from_cache.fetch_full_url(protocol, port) + '/helpdesk/dashboard'
      ENV["ACTIVATION_URL"] = signup.user.send(:freshid_activation_url_for_user, Account.current.main_portal_from_cache, redirection_url)
    end
    # To stop Workspace display ID increment in Test Db.
    BaseRedis.remove_key(Redis::RedisKeys.key(:workspace_display_id, Account.current.id)) if Rails.env.eql?('test')
  else
    Account.first.make_current
  end
end
