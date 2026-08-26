# frozen_string_literal: true
class Billing::Service::CustomerService
  PRODUCT_NAME = 'fservice'.freeze

  def retrieve_customer(customer_id)
    response = Billing::UbxWrapper.new(nil, Ubx::Constants::ENDPOINTS[:customer_data] % { customer_id: customer_id }, :GET).perform
    JSON.parse(response.body).deep_symbolize_keys[:customer]
  end

  def update_customer(account_id, data)
    # added for Growsumo consumption
    product_meta = {customer_key: "#{PRODUCT_NAME}.#{account_id}"}
    data[:meta_data] = (data[:meta_data] ||= {}).merge!(product_meta)
    # pmt_banner_key missing indicates either its a payment correct account or banner skipped from Chargebee
    unless current_account.account_additional_settings_from_cache.additional_settings.dig(:pmt_banner_enabled)
      customer = retrieve_customer(current_account.subscription.customer_id) if current_account.subscription.customer_id
      data[:meta_data].merge!(customer[:meta_data] || {}) if customer
    end
    data[:meta_data] = data[:meta_data].to_json
    Billing::UbxWrapper.new(data, Ubx::Constants::ENDPOINTS[:customer_data] % { customer_id: current_account.subscription.customer_id }, :POST).perform if current_account.subscription.customer_id
  end

  def update_customer_details
    data = { first_name: current_account.admin_first_name, last_name: current_account.admin_last_name,
      company: current_account.name, email: current_account.invoice_emails.first }
    update_customer(current_account.id, data)
  end

  private

  def current_account
    @current_account = Account.current
  end
end
