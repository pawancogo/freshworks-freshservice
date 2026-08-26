# frozen_string_literal: true
class Freshchat::Validator
  def initialize(params:)
    @params = params.with_indifferent_access
  end

  def call
    validate_app_id_api.body['account_domain'] if validate_app_id_api.success?
  end

  private

  def payload
    {
      "appId" => @params[:freshchat_account][:app_id],
      "widgetToken" => @params[:freshchat_account][:token]
    }
  end

  def headers
    {
      "Content-Type" => "application/json",
      "Authorization" => auth_token
    }
  end

  def auth_token
    "Bearer #{FreshchatConfig['token'][@params[:region]]}"
  end

  def url
    "#{FreshchatConfig['domain_url'][@params[:region]]}/v2/domain"
  end

  def validate_app_id_api
    @_validate_app_id_api ||= FreshchatProxy.new(
      headers: headers,
      body: payload,
      request_method: :post,
      url: url,
      handler_type: :freshchat
      ).call
  end
end
