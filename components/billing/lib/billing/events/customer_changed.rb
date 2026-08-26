# frozen_string_literal: true
class Billing::Events::CustomerChanged < Billing::Events::Base
  def post_process
    update_invoice_email
    additional_settings = current_account.account_additional_settings.additional_settings
    current_account.account_additional_settings.update_additional_settings({auto_collection: cb_auto_collection}) if additional_settings[:auto_collection] != cb_auto_collection
    update_auto_recharge if cb_auto_collection == Billing::Constants::OFFLINE && current_account.day_pass_config.auto_recharge
  end

  private

  def update_auto_recharge
    current_account.day_pass_config.auto_recharge = false
    current_account.day_pass_config.save!
  end

  def update_invoice_email
    current_account.account_configuration.update_column(:billing_emails, { invoice_emails: [content.dig(:customer, :email)] })
  end

  def cb_auto_collection
    @auto_collection ||= content.dig(:customer, :auto_collection)
  end
end
