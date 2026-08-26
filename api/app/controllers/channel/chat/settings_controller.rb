# frozen_string_literal: true
class Channel::Chat::SettingsController < ApiApplicationController
  before_action :load_item, only: [:destroy, :config_data]
  skip_before_action :load_object, :build_object, :validate_params
  after_action :clear_portal_cache, except: [:config_data]

  def create
    if freshchat_integration.create
      @response_data = { domain: freshchat_integration.domain }
      render '/response', status: :created
    else
      render_base_error(freshchat_integration.errors, :unprocessable_entity)
    end
  end

  def signup
    set_signup_key
    response = signup_freshchat_account
    if response.success?
      bundle_id = response.body.dig('product_signup_response', 'misc', 'bundle_id')
      set_signup_callback(bundle_id)
    else
      Rails.logger.info("Freshchat signup failed with response: #{response.inspect}")
      @response_data = { status: 400 }
    end
    render '/response', status: response.status
  end

  def update
    freshchat_integration.update
    @response_data = {portals: current_account.portals, msp_enabled: current_account.features_included?(:msp_plugin)}
    render '/response'
  end

  def destroy
    @item.destroy!
    @response_data = {success: true}
    render '/response'
  end

  def config_data
    @response_data = params_hash(@item.configs[:inputs]).deep_merge(portals: current_account.portals, msp_enabled: current_account.features_included?(:msp_plugin), api_key: User.current.single_access_token)
    render '/response'
  end

  def signup_status
    redis_key = Itil::RedisKeys::FRESHCHAT_SIGNUP % {account_id: Account.current.id}
    render_data({ signup_completed: !BaseRedis.get_key(redis_key) })
  end

  private

  def freshchat_integration
    @_freshchat_integration ||= Freshchat::Integration.new(params: params)
  end

  def load_item
    @item = current_account.freshchat_account
  end

  def payload
    preferred_domain = "#{Account.current.domain}-fsfc-#{Time.now.to_i}"
    {
      'user' => {
        'first_name' => User.current.name,
        'email' => User.current.email
      },
      'currency' => Account.current.currency_name,
      'misc' => {
        'account_name' => Account.current.domain,
        'account_domain' => preferred_domain,
        'preferred_domain' => preferred_domain,
        'plan_id' => FreshchatConfig['plan_id'],
      },
      'cloud_type' => FreshchatConfig['cloud_type']
    }
  end

  def signup_freshchat_account
    FreshchatProxy.new(
      headers: {'Content-Type' => 'application/json'},
      body: payload,
      request_method: :post,
      url: FreshchatConfig['signupUrl'],
      handler_type: :freshchat
    ).call
  end

  def set_signup_callback(bundle_id)
    redis_key = Itil::RedisKeys::FRESHCHAT_SIGNUP_CALLBACK % { bundle_id: "fid_#{bundle_id}" }
    BaseRedis.set_key_and_expiry(redis_key, Account.current.id, 30.minutes.to_i)
  end

  def set_signup_key
    redis_key = Itil::RedisKeys::FRESHCHAT_SIGNUP % {account_id: Account.current.id}
    BaseRedis.set_key_and_expiry(redis_key, true, 30.minutes.to_i)
  end

  def clear_portal_cache
    Account.current.portals.each do |portal|
      [Rails.application.routes.url_helpers.support_home_path, Rails.application.routes.url_helpers.support_signup_path,
        Rails.application.routes.url_helpers.support_login_path,
        Rails.application.routes.url_helpers.support_solutions_path].each do |uri|
        # similar to cache_path generated in support_controller.
        key = Digest::SHA2.hexdigest("#{portal.cache_prefix}#{uri}")
        MemcacheKeys.delete_from_cache("views/#{key}")
        end
      end
  end

  def force_jwt_auth_except_actions
    %w[create update destroy config_data signup signup_status]
  end
end
