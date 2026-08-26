# frozen_string_literal: true

class ServiceBot::Actions::PostMessage
  include IntegrationServices::Services::Freshconnect::Auth
  def initialize(payload:, send_as: nil)
    @account = Account.current
    @payload = payload
    @send_as = send_as
  end

  def call
    return if Current::PartnerMigration.partner_migration_enabled?
    http_call
  end

  private

  def http_call
    # https://confluence.freshworks.com/display/COL/API+Documentation#APIDocumentation-Sendexternalmessage
    VirtualAgent::FreshconnectProxy.new(
      request_method: :post,
      url: url,
      headers: headers,
      body: @payload,
      handler_type: :freshconnect).call
  end

  def url
    "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages"
  end

  def jwt_payload
    payload = {
      product: 'freshservice',
      product_account_id: @account.id,
      exp: 1.hour.from_now.to_i,
      is_server: true
    }
    payload[:user_email] = @send_as if @send_as
    payload
  end
end
