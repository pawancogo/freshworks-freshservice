# frozen_string_literal: true
module ItilWebhook
  class SubscriptionWorker < BaseWorker
    sidekiq_options queue: :whaas, retry: 3

    attr_accessor :webhook, :current_action, :client_ip, :message_uuid

    def perform(args)
      Rails.logger.info "SubscriptionWorker call for account_id #{Account.current.id} -> #{args}"
      set_current_ws(args)
      @current_action = args[:action].to_sym
      @client_ip = args[:client_ip]
      @message_uuid = args[:message_uuid]
      @webhook = Workspace.current.webhooks.find_by(id: args[:item_id])

      perform_action
    end

    private

    def perform_action
      current_action.eql?(:create) ? create_subscription : delete_subscription
    end

    def create_subscription
      create_dispatacher_mapping_at_whaas
      webhook.save!
      clear_cache
    end

    def delete_subscription
      delete_dispatacher_mapping_at_whaas
      delete_subscription_at_whaas
      webhook.destroy!
    end

    def create_dispatacher_mapping_at_whaas
      return if webhook.dispatcher_rule_mapping_id.present?
      result = WebhookDispatcherRuleService.call(get_params)
      raise "Failed to create subscription aid-#{Account.current.id} , webhook_id-#{webhook.id} , st-#{result.code}" unless result.code.eql?(201)
      subs_output = JSON.parse(result.body)
      webhook.dispatcher_rule_mapping_id = subs_output.dig('data', 'id')
      webhook.active = true
    end

    def delete_dispatacher_mapping_at_whaas
      return if webhook.dispatcher_rule_mapping_id.blank?
      result = WebhookDispatcherRuleService.call(get_params)
      raise "Failed to delete dispatcher mapping aid-#{Account.current.id} , webhook_id-#{webhook.id} , st-#{result.code}" unless result.code.eql?(200)
      webhook.dispatcher_rule_mapping_id = nil
      webhook.save!
    end

    def delete_subscription_at_whaas
      return if webhook.webhook_id.blank?
      result = WebhookSubscriptionService.call(get_params)
      raise "Failed to delete subscription mapping aid-#{Account.current.id} , webhook_id-#{webhook.id} , st-#{result.code}" unless result.code.eql?(200)
      webhook.webhook_id = nil
      webhook.save!
    end

    def get_params
      {
        action: current_action,
        webhook: @webhook,
        client_ip: client_ip,
        message_uuid: message_uuid
      }
    end

    def clear_cache
      Workspace.current.clear_webhooks_from_cache
    end
  end
end
