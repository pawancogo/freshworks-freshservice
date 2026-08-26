# frozen_string_literal: true
module UbxEventsHelper
  include Trial::Helper::SubscriptionsHelper
  # update this function as per your spec requirements, include your key in options hash.
  class Response
    attr_accessor :code, :body

    def initialize(code = 200, body = {})
      @code = code
      @body = body
    end
  end

  def stub_ubx_call(code = 200, body = { 'subscription_id': 1 })
    resp = Response.new(code, JSON.generate(body))
    allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_return(resp)
  end

  def process_event_response(options = {})
    {}.with_indifferent_access.tap do |params|
      params[:organisation_id] =  options.fetch(:organisation_id, Faker::Number.number(digits: 20))
      params[:type] =  options.fetch(:type, 'SUBSCRIPTION_CHANGED')
      params[:account_id] =  options.fetch(:account_id, Account.current.id)
      params[:version] = 'private'
      params[:subdomain] = 'billing'
      construct_payload(params, options)
    end
  end

  def construct_payload(params, options)
    params[:payload] = {}
    params[:payload][:vendor_name] =  options.fetch(:vendor_name, 'CHARGEBEE')
    params[:payload][:transaction_id] =  options.fetch(:transaction_id, Faker::Number.number(digits: 20))
    params[:payload][:tenant_key] =  options.fetch(:tenant_key, 'freshservice-poc-test')
    params[:payload][:event_payload] = {}
    params[:payload][:event_payload][:content] = {}.merge!(ubx_subscription_object(options))
  end

  def construct_contract_payload(options = {})
    {
      contract_term: {
        contract_end: options.fetch(:contract_end, Time.now.to_i)
      }
    }
  end

  def ubx_subscription_object(options = {})
    {
      subscription: {
        id: options.fetch(:id, 1),
        plan_id: options.fetch(:plan_id, 'enterprise_monthly'),
        plan_quantity: options.fetch(:plan_quantity, 1) ,
        plan_unit_price: options.fetch(:plan_unit_price, 12900),
        plan_amount: options.fetch(:plan_amount, 12900),
        plan_free_quantity: options.fetch(:plan_free_quantity, 0),
        billing_period: options.fetch(:billing_period, 1),
        trial_end: options.fetch(:trial_end,  Time.now.to_i),
        customer_id: options.fetch(:customer_id, 1),
        status: options.fetch(:status, 'active'),
        has_scheduled_changes: options.fetch(:has_scheduled_changes, false),
        object: options.fetch(:object, 'subscription'),
        currency_code: options.fetch(:currency_code, 'USD'),
        mrr: options.fetch(:mrr, 0),
        exchange_rate: options.fetch(:exchange_rate, 1),
        base_currency_code: options.fetch(:base_currency_code, 'USD'),
        channel: options.fetch(:channel, 'web'),
        cf_reseller: options.fetch(:cf_reseller, 'No'),
        addons: options.fetch(:addons, nil)
      }.merge(construct_time_payload(options))
       .merge(construct_contract_payload(options))
    }.merge(customer_params(options))
  end

  # rubocop:disable Metrics/AbcSize, MCop/CopDisableFinder
  def feature_sync_object(options = {})
    subscription_obj = {
      subscription: {
        id: options.fetch(:id, 1),
        plan_id: options.fetch(:plan_id, 'enterprise_monthly'),
        plan_quantity: options.fetch(:plan_quantity, 1) ,
        plan_unit_price: options.fetch(:plan_unit_price, 12900),
        plan_amount: options.fetch(:plan_amount, 12900),
        plan_free_quantity: options.fetch(:plan_free_quantity, 0),
        billing_period: options.fetch(:billing_period, 1),
        trial_end: options.fetch(:trial_end,  Time.now.to_i),
        customer_id: options.fetch(:customer_id, 1),
        status: options.fetch(:status, 'active'),
        has_scheduled_changes: options.fetch(:has_scheduled_changes, false),
        object: options.fetch(:object, 'subscription'),
        currency_code: options.fetch(:currency_code, 'USD'),
        mrr: options.fetch(:mrr, 0),
        exchange_rate: options.fetch(:exchange_rate, 1),
        base_currency_code: options.fetch(:base_currency_code, 'USD'),
        channel: options.fetch(:channel, 'web'),
        cf_reseller: options.fetch(:cf_reseller, 'No'),
        addons: addons_by_billing_ids(options.fetch(:addons, nil))
      }.merge(construct_time_payload(options))
    }
    subscription_obj.merge(customer_params(options))
  end
  # rubocop:enable Metrics/AbcSize, MCop/CopDisableFinder
  def construct_time_payload(options)
    {
      current_term_start: options.fetch(:current_term_start, Time.now.to_i),
      current_term_end: options.fetch(:current_term_end, Time.now.to_i),
      next_billing_at: options.fetch(:next_billing_at, 30.days.ago.to_i),
      created_at: options.fetch(:created_at, Time.now.to_i + 30.days.ago.to_i),
      activated_at: options.fetch(:activated_at, Time.now.to_i),
      updated_at: options.fetch(:updated_at, Time.now.to_i)
    }
  end

  def asset_entity_response(options = {})
    {
      result: options.fetch(:result, []),
      resync: options.fetch(:resync, false),
      asset_size: options.fetch(:asset_size, 0)
    }
  end

  def fr_entity_response(options = {})
    {
      result: options.fetch(:result, []),
      resync: options.fetch(:resync, false)
    }
  end

  def copilot_entity_response(options = {})
    {
      result: options.fetch(:result, []),
      resync: options.fetch(:resync, false)
    }
  end

  def agent_entity_response(options = {})
    {
      result: options.fetch(:result, {}),
      resync: options.fetch(:resync, false)
    }
  end

  def sandbox_entity_response(options = {})
    {
      result: options.fetch(:result, []),
      resync: options.fetch(:resync, false)
    }
  end

  def esm_addon_entity_response(options = {})
    {
      result: options.fetch(:result, []),
      resync: options.fetch(:resync, false)
    }
  end

  def construct_addon(addon, result)
    result["addons[id][#{@counter}]"] = addon[:id]
    result["addons[quantity][#{@counter}]"] = addon[:quantity]
    result["addons[unit_price][#{@counter}]"] = addon[:unit_price] if addon[:unit_price]
  end

  def customer_params(options = {})
    current_time = Time.current
    {
      "customer": {
        "id": Faker::Number.number(digits: 18),
        "first_name": Faker::Name.first_name,
        "email": options.dig(:customer, :email) || Faker::Internet.email,
        "company": 'Test Account',
        "auto_collection": options.dig(:customer, :auto_collection) || 'on',
        "created_at": current_time.to_i,
        "taxability": 'taxable',
        "updated_at":  current_time.to_i,
        "object":  'customer',
        "card_status":  'valid',
        "preferred_currency_code": 'USD',
        "payment_method":  {
          "object": 'payment_method',
          "type": 'card',
          "reference_id": 'cus_LXc5zQLGH4yJ4k/card_1KqWqrDpV8BlumrQvvXlLGLA',
          "gateway": 'stripe',
          "gateway_account_id": 'gw_Azqe4mSqVN1ImMER',
          "status": 'valid'
        },
        "channel": 'web',
        "meta_data": {
          "customer_key": 'fservice.1650435394'
        }
      }
    }
  end

  def transaction_params(params = {})
    {
      transaction: {
         amount: params.fetch(:amount, 12545),
         amount_unused: params.fetch(:amount, 0),
         base_currency_code: params.fetch(:base_currency_code, 'USD'),
         currency_code: params.fetch(:currency_code, 'USD'),
         customer_id: params.fetch(:customer_id, '1'),
         date: Time.current.to_i,
         deleted: params.fetch(:deleted, false),
         exchange_rate: params.fetch(:exchange_rate, 1),
         gateway: 'chargebee',
         gateway_account_id: 'gw_AzZhbQSUOS6hQtkU',
         id: 'txn_16BY5yTA20rU84O5',
         id_at_gateway: 'cb_16BY5yTA20rUC4O7',
         linked_refunds: params.fetch(:linked_refunds, nil),
         masked_card_number: '[FILTERED]',
         object: 'transaction',
         payment_method: 'card',
         payment_method_details: '{"card":{"first_name":"Yoga","last_name":"S","iin":"510510","last4":"5100","funding_type":"prepaid","expiry_month":12,"expiry_year":2023,"billing_addr1":"123","billing_addr2":"ABC","billing_city":"ABCD","billing_state":"Tamil Nadu","billing_country":"IN","billing_zip":"600001","masked_number":"************5100","object":"card","brand":"mastercard"}}',
         payment_source_id: 'pm_169liaT9Tc49FeNU',
         resource_version: 1656397918604,
         status: 'success',
         subscription_id: params.fetch(:subscription_id, 1),
         type: 'payment',
         updated_at: Time.current.to_i
      }
    }
  end

  def invoice_params(options = {})
    current_time = Time.current
    invoice = options.fetch(:invoice, {})
    {
      "invoice": {
          "id": invoice.fetch(:id, 1),
          "customer_id": @account.freshid_account_id.to_s,
          "subscription_id": invoice.fetch(:subscription_id, 1),
          "recurring": (invoice.dig(:recurring).nil? ? true : false),
          "status": invoice.fetch(:status, 'payment_due'),
          "date": current_time.to_i,
          "due_date": invoice.fetch(:due_date, current_time.to_i),
          "total": invoice.fetch(:total, 12900),
          "amount_paid": invoice.fetch(:amount_paid, 12900),
          "amount_due": invoice.fetch(:amount_due, 0),
          "paid_at": current_time.to_i,
          "updated_at": current_time.to_i,
          "deleted": invoice.fetch(:deleted, false),
          "object": invoice.fetch(:object, 'invoice'),
          "currency_code": invoice.fetch(:currency_code, 'USD'),
          "base_currency_code": invoice.fetch(:base_currency_code, 'USD'),
          "generated_at": current_time.to_i,
          "channel": invoice.fetch(:channel, 'web'),
          "line_items": invoice.fetch(:line_items, [])
      }
    }
  end

  def addon_list(options = {})
    list = options['list']
    first_addon = {}
    first_addon = list[0]['addon'] if list
    {
      "list": [
        {
          "addon": {
            "show_description_in_invoices": false,
            "charge_type": 'non_recurring',
            "channel": 'web',
            "type": 'quantity',
            "currency_code": 'USD',
            "invoice_name": 'Freshservice - Enterprise Day Pass',
            "updated_at": Time.current.to_i,
            "gateway_config_id": '455317918410276880',
            "price": first_addon.fetch('price', 1800),
            "id": 'enterprise',
            "sku": 'Enterprise Day Pass',
            "taxable": true,
            "enabled_in_portal": true,
            "accounting_category1": 'Freshservice',
            "accounting_category3": 'Finance & Accounting : Accounting : 13004: Billings & Collections',
            "name": 'Enterprise Day Pass',
            "object": 'addon',
            "status": 'active'
          }
        }
      ]
    }
  end
end
