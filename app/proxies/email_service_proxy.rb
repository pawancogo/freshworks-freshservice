# frozen_string_literal: true

class EmailServiceProxy < HttpBaseProxy
  attr_reader :body, :config_keys, :params, :request_method

  def initialize(request_method:, config_keys:, body: nil, params: nil)
    @request_method = request_method
    @body = body
    @config_keys = config_keys
    @params = params
  end

  def url
    "#{EMAIL_SERVICE_CONFIG[:host]}#{EMAIL_SERVICE_CONFIG.dig(*config_keys)}"
  end

  def headers
    { 'Authorization' => EMAIL_SERVICE_CONFIG[:token], 'Content-Type' => 'application/json' }
  end

  def handler_type
    :custom_mailbox
  end
end
