# frozen_string_literal: true
class Billing::Ubx::Events::BaseValidation < ApiValidation
  attr_reader :params, :event_type

  EVENT_TO_VALIDATE_ESSENTIALS = %w[SUBSCRIPTION_ACTIVATED SUBSCRIPTION_CHANGED SUBSCRIPTION_CHANGES_SCHEDULED SUBSCRIPTION_RENEWED SUBSCRIPTION_CREATED SUBSCRIPTION_REACTIVATED]

  validate :plan_change_validation, if: -> { EVENT_TO_VALIDATE_ESSENTIALS.include?(event_type) }

  def initialize(params, event_type)
    @params = params.dup
    @event_type = event_type
  end

  def plan_change_validation
    return add_error_and_notify unless subscription_changes_scheduled?
    populate_subscription
    add_error_and_notify
    remove_scheduled_changes if errors.any?
  end

  private

  def cloud_type_change
    @cloud_type_change ||= Billing::Helper::CloudTypeChangeHelper.new(current_account.subscription, params.dig(:subscription, :plan_id))
  end

  def add_error_and_notify
    if invalid_msps_plan_change?
      errors.add(:base, I18n.t('activerecord.errors.ubx.invalid_msps_plan_change'))
      return
    end
    return unless cloud_type_change&.itsm_to_esm? || cloud_type_change&.esm_to_itsm?
    errors.add(:base, I18n.t('activerecord.errors.ubx.invalid_essentials_plan_change'))
    SubscriptionNotifier.invalid_essentials_plan_change(current_account, { subscription: params.dig(:subscription), subscription_changes_scheduled: subscription_changes_scheduled? }).deliver_custom
    # is invalid_essentials_plan_change mail needed? if yes, update recipients
  end

  def invalid_msps_plan_change?
    cloud_type_change&.msp_cloud_type_changed? || cloud_type_change&.cloud_type_changed_to_msp?
  end

  def remove_scheduled_changes
    url = Ubx::Constants::ENDPOINTS[:remove_scheduled_changes] % { ubx_subscription_id: current_account.subscription_from_cache.ubx_subscription_id }
    Billing::UbxWrapper.new(nil, url, :post).perform
  end

  def populate_subscription
    params[:subscription] = Billing::Service::SubscriptionService.retrieve_scheduled_changes
  end

  def subscription_changes_scheduled?
    event_type == Ubx::Constants::SUBSCRIPTION_CHANGES_SCHEDULED
  end

  def current_account
    @current_account ||= Account.current
  end
end
