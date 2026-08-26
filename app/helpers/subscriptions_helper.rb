module SubscriptionsHelper 

  include Subscription::Currencies::Constants
  include AccountConstants
  include AccountCancelMethods

  def create_deleted_customers_info
    begin
      deleted_customer = DeletedCustomers.new(customer_details)
      deleted_customer.account_id = account.id
      deleted_customer.save
    rescue => exception
      Rails.logger.error('Exception occurred while deleting the customer ' + exception.message)
      nil
    end
  end

  def fetch_currency_unit
    CURRENCY_UNITS[current_account.currency_name]
  end

  def format_amount(amount, currency, precision = 0)
    if currency == "EUR"
      custom_number_to_currency(amount, currency, precision, ",", " ")
    else
      custom_number_to_currency(amount, currency, precision)
    end
  end

  def custom_number_to_currency(amount, currency, precision, separator = ".", delimiter = ",")
    number_to_currency(amount, unit: CURRENCY_UNITS[currency], separator: separator,
                       delimiter: delimiter, format: "%u%n", precision: precision)
  end

  def create_churn_ticket
    return unless applicable_env?
    body = {request_type: 'Manual Cancellation', reason_name: 'Manual Cancellation via Chargebee',
            name: account.contact_info['first_name'], email: account.contact_info['email'],
            phone_number: account.contact_info['phone'], reason_text: 'Manual'}
    create_fd_churn_ticket(body)
  end

  def applicable_env?
    Rails.env.production? || Rails.env.staging?
  end
end
