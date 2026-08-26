# frozen_string_literal: true
class IntegrationServices::Services::Freddy::Advice
  include IntegrationServices::Services::Freddy::ContactPropertiesBuilder

  SOLUTION_ARTICLES_SIZE = 10
  CALLBACK_PATH = '/service_bot/freddy/intent'

  def initialize(input = {})
    @params = input[:params]
    @params = @params.to_h.with_indifferent_access if @params.respond_to?(:to_h)
    @account = Account.current
    @current_user = User.current
    @portal = Portal.current || @account.main_portal
    @input_payload = input[:payload] || {}
  end

  def call
    return unless call_freddy?
    http_call
  end

  private

  def http_call
    Rails.logger.info "Request: payload: #{payload.to_json}, url: #{url}"
    VirtualAgent::FreddyProxy.new(
      request_method: :post,
      url: url,
      headers: headers,
      body: payload,
      handler_type: :freddy).call
  end

  def headers
    {
      'authorization' => "Bearer #{::Freddy.jwt_token}",
      'Content-Type' => 'application/json',
      'x-request-id' => Thread.current[:message_uuid],
      'account-id' => Account.current.id
    }
  end

  def url
    (Account.current.virtual_agent_v3? && Account.current.va_summarize_enabled? && Account.current.virtual_agent_with_esm?) ? "#{configs[:base_path]}#{configs[:advice_path_v2]}" : "#{configs[:base_path]}#{configs[:advice_path]}"
  end

  def payload
    @_payload ||= default_payload.deep_merge(@input_payload).to_json
  end

  def default_payload
    {
      advice_callback_url: callback_url,
      advice_callback_bearer_token: callback_token,
      account_domain: @account.full_domain,
      product: AppConfig[:app_name],
      account_id: @account.id,
      group_id: @portal.id,
      query_text: sanitized_query_text,
      query_text_locale: :en,
      user_locale: Helpdesk::Utils::LocaleMethods.set_locale,
      intent_preferences: {
        service_items_enabled: @account.service_catalog_enabled?,
        solution_articles_include_private: true,
        service_items_include_private: true,
        solution_articles_size: SOLUTION_ARTICLES_SIZE,
        federated_search_enabled: !disable_federated_search,
        gpt5_upgrade_enabled: @account.mee_gpt5_upgrade?
      },
      channel_type: :chat,
      channel_product: @params[:channel_type],
      channel_context: channel_context,
      contact_properties: build_contact_properties(@current_user),
      testing_mode: testing_mode
    }
  end

  def channel_context
    {
      user_email: @current_user.email,
      account_id: @account.id,
      request_id: @params[:request_id],
      portal_id: @portal.id,
      fs_request_id: Thread.current[:message_uuid],
      user_id: @current_user.id,
      timezone: user_timezone,
      channel_unique_id: @params.dig(:client, :channel_unique_id)
    }
  end

  def disable_federated_search
    Account.current.mee_channel_sa_intent_disabled? && scope == 'GROUP'
  end

  def scope
    @input_payload.dig(:channel_context, :scope)
  end

  def configs
    MlServiceConfig[:freddy_advice]
  end

  # 1. experience payload
  # 2. slack message received payload
  # 3. msteams message received payload
  def query_text
    @input_payload[:query_text] || @params.dig(:message, :content, :text) || @params.dig(:message, :content, :payLoad, :query_text)
  end

  def callback_host
    ngrok_url = "https://#{SERVICE_BOT_CONFIG[:ngrok_host]}"
    Rails.env.development? ? ngrok_url : "https://#{@account.full_domain}" # Example NGROK_HOST: 'https://61ca7a8f9846.ngrok.io
  end

  def callback_url
    "#{callback_host}#{CALLBACK_PATH}"
  end

  def callback_token
    JWT.encode({iss: :freshservice, exp: 20.minutes.from_now.to_i}, AuthHelper.get_service_secret(:ml))
  end

  def sanitized_query_text
    ServiceBot::sanitize(query_text)
  end

  def user_timezone
    Time.zone = @current_user.time_zone
    Time.zone.now.formatted_offset
  end

  def testing_mode
    testing_config_service = ServiceBot::Services::TestingConfigService.new(params: {channel_type: @params[:channel_type]})
    testing_config_service.testing_mode_enabled?
  end

  def contains_attachment?
    @input_payload[:intent_preferences][:contains_attachment]
  end

  def call_freddy?
    query_text.present? || contains_attachment?
  end
end
