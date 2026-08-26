# frozen_string_literal: true

class VirtualAgent::App::Msteams
  def initialize(installed_app:)
    @account = Account.current
    @installed_app = installed_app
  end

  def setup_completed?
    @installed_app.configs[:inputs]['msteams_setup_completed']
  end

  def authenticated?
    @installed_app && Redis::KeyValueStore.new(authenticated_key_spec, nil, {group: :integration}).get_key
  end

  def mandate_business_rules?
    @installed_app && @installed_app.configs[:inputs]['mandate_business_rules']
  end

  def channel_id
    @installed_app.configs[:inputs][:channel_id]
  end

  def version
    @installed_app.configs[:inputs]['version']
  end

  def configs
    (@installed_app.configs || {}).with_indifferent_access
  end

  private

  def authenticated_key_spec
    Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, authenticated_key_options)
  end

  def authenticated_key_options
    { account_id: @account.id, provider: @installed_app.name }
  end
end
