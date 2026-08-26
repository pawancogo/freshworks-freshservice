# frozen_string_literal: true

class IrisRtsMapping
  def self.enqueue
    SidekiqWorker.enqueue(RegisterIrisRts, {})
  end

  def initialize(options)
    @current_account = Account.current
    @rts_account_id = options[:rts_account_id]
  end

  def identify_rts
    headers = { 'Content-Type': 'application/json', 'service': IrisNotificationsConfig['service_token'] }
    payload = { 'account_id': @current_account.id.to_s, 'rts_account_id': @rts_account_id, enabled: true }
    response = http_call(headers, payload.to_json, :post, IrisNotificationsConfig['rts_mapping_url'])
    Rails.logger.info "IrisRtsMapping Response: #{response.body}" if response.code == 201
  end

  private

  def http_call(headers, payload, method, url)
    client = ServiceHelpers::ServiceClient.new(headers, payload, method, url, :iris)
    client.make_request
  end
end
