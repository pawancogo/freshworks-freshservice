# frozen_string_literal: true
module ItilWebhook
  class WebhookSubscriptionService < ApplicationService
    include Constants
    include ServiceConcern

    BODY_TEMPLATE = <<-JSON
      {
        "payload": {{payload.data_payload}},
        "payload_type": "{{payload_type}}",
        "account_id": "{{account_id}}",
        "payload_subtype": "{{payload.payload_subtype}}",
        "webhook_unique_key": "{{payload.webhook_unique_key}}"
      }
    JSON

    attr_accessor :webhook, :action

    def initialize(service_params)
      @service_params = service_params
      @action = @service_params[:action]
      @webhook = @service_params[:webhook]
      @account = Account.current
    end

    def call
      (@service_params[:action] == :create) ?
        ItilWebhook::ProxyService.new(payload, endpoint, :POST, tracking_options).perform :
        ItilWebhook::ProxyService.new(nil, delete_endpoint, :DELETE, tracking_options).perform
    end

    private

    def endpoint
      SUBSCRIPTION_ENDPOINT
    end

    def delete_endpoint
      "#{SUBSCRIPTION_ENDPOINT}/#{webhook.webhook_id}"
    end

    def payload
      data = {
        url: webhook.subscription_url,
        "method": 'POST',
        "max_retry_count": ITIL_WEBHOOK_CONFIG[:whaas][:max_retry_count],
        "notification_email": ITIL_WEBHOOK_CONFIG[:whaas][:notification_email],
        "account_id": "#{@account.id}",
        "organisation_id": ITIL_WEBHOOK_CONFIG[:whaas][:organisation_id],
        "is_rendering_enabled": true,
        "is_internal": false,
        "is_active": true,
        "body": BODY_TEMPLATE
      }

      data[:headers] = {
        "content-type": 'application/json',
        "checksum256": '{{payload.checksum}}'
      } if webhook.secret.present?

      data
    end
  end
end
