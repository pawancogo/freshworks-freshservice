# frozen_string_literal: true
module ItilWebhook
  class WebhookDispatcherRuleService < ApplicationService
    include Constants
    include ServiceConcern

    attr_accessor :webhook, :action

    def initialize(service_params)
      @service_params = service_params
      @action = @service_params[:action]
      @webhook = @service_params[:webhook]
      @account = Account.current
    end

    def call
      (action == :create) ?
        ItilWebhook::ProxyService.new(payload, endpoint, :POST, tracking_options).perform :
        ItilWebhook::ProxyService.new(nil, delete_endpoint, :DELETE, tracking_options).perform
    end

    private

    def endpoint
      DISPATCHER_RULE_ENDPOINT
    end

    def delete_endpoint
      "#{DISPATCHER_RULE_ENDPOINT}/#{webhook.dispatcher_rule_mapping_id}"
    end

    def payload
      {
        "name": SERVICE_NAME,
        "source": SOURCE_NAME,
        "webhook_id": webhook.webhook_id,
        "rule": {
          "composites": [
            {
              "operator": 'and',
              "rules": rules
            }
          ]
        },
        "account_id": "#{@account.id}",
        "is_active": true
      }
    end

    def rules
      composite_rules = get_basic_rules

      composite_rules << {
        "comparator": 'eq',
        "path": 'data.payload.payload_subtype',
        "value": webhook.payload_subtype
      } if webhook.payload_subtype.present?

      composite_rules
    end

    def get_basic_rules
      [
        {
          "comparator": 'eq',
          "path": 'data.payload_type',
          "value": "#{webhook.payload_type}_external"
        },
        {
          "comparator": 'eq',
          "path": 'data.account_id',
          "value": "#{@account.id}"
        },
        {
          "comparator": 'eq',
          "path": 'data.payload.webhook_unique_key',
          "value": "#{webhook.webhook_unique_key}"
        }
      ]
    end
  end
end
