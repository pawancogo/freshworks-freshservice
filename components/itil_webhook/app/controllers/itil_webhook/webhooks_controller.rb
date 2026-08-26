# frozen_string_literal: true
module ItilWebhook
  class WebhooksController < ItilWebhook::ApplicationController
    before_action :validate_erm
    before_action :delegator_validation, only: [:create]

    def create
      if create_webhook_at_whaas && @item.save
        perform_further_steps_in_bg
        render_webhook_item(@item)
      else
        render_custom_errors(@item)
      end
    end

    def show
      load_object
      render_webhook_item(@item)
    end

    def index
      @items = load_objects
      render_webhook_item(@items)
    end

    def destroy
      if @item.soft_delete
        Workspace.current.clear_webhooks_from_cache
        perform_further_steps_in_bg
        render_view(WebhookBlueprint, @item, get_status)
      else
        render_errors(@item.errors, { code: :unprocessible_entity })
      end
    end

    private

    def delegator_validation
      webhook_delegator = WebhookDelegator.new(@item)
      render_errors(webhook_delegator.errors, webhook_delegator.error_options) unless webhook_delegator.valid?
    end

    def scoper
      current_workspace.webhooks.visible
    end

    def resource
      :webhook
    end

    def admin_module
      true
    end

    def accessible_permit_keys
      ItilWebhook::Constants::ALLOWED_KEYS
    end

    def validate_params
      webhook_params_validator = WebhookValidation.new(params, action)
      render_errors(webhook_params_validator.errors, webhook_params_validator.error_options) unless webhook_params_validator.valid?
    end

    def validate_filter_params
      super(ApiConstants::WORKSPACE_FIELD)
    end

    def sanitize_params
      params[cname][:created_by] = current_user.id
    end

    def render_webhook_item(item, view = :public_view)
      status = get_status
      root = item.is_a?(Array) ? :webhooks : :webhook
      view_option = { view: view, root: root }
      render_view(WebhookBlueprint, item, status, view_option)
    end

    def get_status
      case action
      when :create
        201
      when :destroy
        204
      else
        200
      end
    end

    def validate_erm
    end

    def worker_params
      {
        action: action,
        account_id: Account.current.id,
        workspace_id: Workspace.current.display_id,
        item_id: @item.id,
        message_uuid: Thread.current[:message_uuid],
        client_ip: Thread.current[:client_ip]
      }
    end

    def perform_further_steps_in_bg
      SidekiqWorker.enqueue(ItilWebhook::SubscriptionWorker, worker_params)
    end

    def create_webhook_at_whaas
      result = WebhookSubscriptionService.call(get_whaas_subscription_params)
      if result.code.eql?(201)
        Rails.logger.info "Subscription #{action} for account_id #{Account.current.id}"
        subs_output = JSON.parse(result.body)
        @item.webhook_id = subs_output.dig('data', 'id')
      else
        @item.errors.add(:webhook, :webhook_subscription_failed_at_whaas)
      end
      @item.webhook_id
    end

    def get_whaas_subscription_params
      {
        action: action,
        webhook: @item,
        message_uuid: Thread.current[:message_uuid],
        client_ip: Thread.current[:client_ip]
      }
    end
  end
end
