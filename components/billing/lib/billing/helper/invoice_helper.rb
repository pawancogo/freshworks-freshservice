# frozen_string_literal: true
module Billing::Helper::InvoiceHelper
  include Billing::Constants

  def pre_process
    # temporary code need to be removed
    @customer_data = fetch_billing_data[:customer]
    @invoice_data = content.dig(:invoice)
    @event_type = options[:type]
  end

  def execute
    handle_payment_banner unless skip_payment_banner?
  end

  private

  def handle_payment_banner
    return unless @invoice_data[:recurring] # Handle events only for non recurring invoices
    if enable_payment_banner?
      enable_payment_banner
    elsif disable_payment_banner? && payment_banner_enabled?
      disable_payment_banner
    end
  end

  def invoice_invalidated?
    %w(subscription_cancelled invoice_deleted).include?(@event_type)
  end

  def enable_payment_banner?
    !invoice_invalidated? && @invoice_data[:status] == PAYMENT_DUE
  end

  def invoice_satisfied?
    [PAID, VOIDED].include?(@invoice_data[:status])
  end

  def disable_payment_banner?
    (invoice_invalidated? || invoice_satisfied?)
  end

  def skip_payment_banner?
    @customer_data[:meta_data][:skip_payment_banner] if @customer_data && @customer_data[:meta_data]
  end

  def account_additional_settings
    current_account.account_additional_settings_from_cache.additional_settings
  end

  def payment_banner_enabled?
    additional_settings = account_additional_settings
    additional_settings[:pmt_banner_enabled] if additional_settings
  end

  def enable_payment_banner
    current_account.account_additional_settings.update_additional_settings({pmt_banner_enabled: true, invoice_due_date: @invoice_data[:due_date], auto_collection: @customer_data[:auto_collection] })
  end

  def disable_payment_banner
    additional_settings = account_additional_settings.except(:pmt_banner_enabled, :invoice_due_date)
    current_account.account_additional_settings.update_additional_settings(additional_settings, false)
  end

  def fetch_billing_data
    # get subscription details from UBX
    @fetch_billing_data ||= Billing::Service::SubscriptionService.retrieve_subscription.deep_symbolize_keys
  end
end
