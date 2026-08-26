# frozen_string_literal: true
class Billing::Ubx::SubscriptionValidation < ApiValidation
  attr_reader :params, :error_attr

  def initialize(params, item = nil, allow_string_param = false)
    @params = params
    @subscription = Account.current.subscription_from_cache
    @error_attr = {}
    super(params)
  end

  # returns true only if fs validation is ignored and skip_offline_validation param is present and the customer is offline.
  def skip_offline_validation
    ignore_fs_validation? && skip_offline_validation? && offline_customer?
  end

  private

  def restrict_msp
    add_errors(:base, I18n.t('activerecord.errors.ubx.msp_online_validation')) if ma_msp_enabled? && !params[:backward_call]
  end

  def add_errors(attribute = :base, error_msg)
    errors.add(attribute, error_msg)
  end

  # returns true (don't validate in FS) if skip_validation is present and client_id is in skipped_clients list (skip_validation supports only works for freshId clients Id mentioned here -> SKIPPED_FS_SUBSCRIPTION_VALIDATION_CLIENTS )
  # Refer: https://confluence.freshworks.com/pages/viewpage.action?pageId=385447380
  def ignore_fs_validation?
    @ignore_fs_validation ||= skip_validation? && Ubx::Constants::SKIPPED_FS_SUBSCRIPTION_VALIDATION_CLIENTS.include?(params.dig(:client_id))
  end

  # override with respective params on child class
  def skip_offline_validation?
    false
  end

  # override with respective params on child class
  def skip_validation?
    false
  end

  # override with respective params on child class
  def offline_customer?
    false
  end

  def log_validator_response(entity, response)
    Rails.logger.tagged("Validation-Entities-response:#{current_account.id}") { Rails.logger.info("#{entity}: #{response}") }
  end

  def ma_msp_enabled?
    current_account.multi_account_msp_enabled?
  end

  def esm_enhancements_enabled?
    true
  end

  def current_account
    @account ||= Account.current
  end
end
