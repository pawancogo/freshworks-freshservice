# frozen_string_literal: true
class Billing::Events::SubscriptionChangesScheduled < Billing::Events::Base
  include AccountCancelMethods

  def execute
    current_account.create_subscription_change_request(scheduled_changes_config)
  end

  def post_process
    return unless downgrade? && !current_account.skip_subscription_schedule_email?
    create_fd_churn_ticket(scheduled_changes_config.merge({request_type:  Ubx::Constants::DOWNGRADE}))
  end

  def adhoc_event_optional_args
    {sandbox: {operation: :subscription_changes_scheduled, changed_quantity: scheduled_changes_config[:sandbox], subscription_changed: false}}
  end

  private

  def downgrade?
    SUBSCRIPTION_CONFIG_ATTRS.invert.keys.any? { |class_name| Billing::Handler::Entities.const_get(class_name).downgrade?(scheduled_changes_config, @old_subscription) }
  end

  def retrieve_scheduled_changes
    return @scheduled_changes if defined? @scheduled_changes
    @scheduled_changes = Billing::Service::SubscriptionService.retrieve_scheduled_changes
    update_cb_plan_id
    @scheduled_changes
  end

  def scheduled_changes_config
    @scheduled_changes_config ||= {}.tap do |result|
      SUBSCRIPTION_CONFIG_ATTRS.each do |(key, class_name)|
        result[key] = Billing::Handler::Entities.const_get(class_name, false).send(key, retrieve_scheduled_changes)
      end
      result[:fsitim_plan_name] = asset_plan_name if asset_plan_name.present?
      result[:request_type] = SUBSCRIPTION_CHANGES
    end
  end

  def asset_plan_name
    cb_addons = retrieve_scheduled_changes.dig(:addons)
    fsitim_addon = Array(cb_addons).detect { |addon| addon[:id].include?("fsitim_") }
    fsitim_addon&.dig(:id)&.split('_')&.second
  end

  def update_cb_plan_id
    plan_id = @scheduled_changes.dig(:plan_id)
    plan_id_segments = plan_id.split('_')
    return unless Ubx::Constants::PRODUCT_NAME.include?(plan_id_segments[0])
    @scheduled_changes[:plan_id] = "#{plan_id_segments[0]}#{plan_id_segments[1]}_#{plan_id_segments[4]}"
  end
end
