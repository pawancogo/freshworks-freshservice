# frozen_string_literal: true
module Billing
  class Subscription

  include Marketplace::ApiMethods

  CUSTOMER_INFO   = { first_name: :admin_first_name, last_name: :admin_last_name,
                       company: :name }

  CREDITCARD_INFO = { number: :number, expiry_month: :month, expiry_year: :year,
                      cvv: :verification_value }

  ADDRESS_INFO = { first_name: :first_name, last_name: :last_name, billing_addr1: :address1,
                      billing_addr2: :address2, billing_city: :city, billing_state: :state,
                      billing_country: :country, billing_zip: :zip }

  TRIAL_PLAN_QUANTITY = "1"

  TRIAL_END = "0"

  PRODUCT_NAME = %w(businessteam)

  PLANS = [ :sprout, :starter, :growth, :pro, :enterprise, :core, :businessteampro]

  CB_PLANS = [:pro]

  BILLING_PERIOD_INFO = [
    [ 1,  'monthly',      'Monthly' ],
    [ 3,  'quarterly',    'Quarterly' ],
    [ 6,  'half_yearly',  'Half Yearly' ],
    [ 12, 'annual',       'Annual' ]
  ]

  HALFYEARLY_PERIOD_INFO = [
    [ 6,  'halfyearly',  'Half Yearly'],
  ]

  CURRENCY_INFO = %w(USD EUR INR AUD GBP)

  BILLING_PERIOD = Hash[BILLING_PERIOD_INFO.map { |i| [i[0], i[1]] }]
  BILLING_PERIOD_TEXT = Hash[BILLING_PERIOD_INFO.map { |i| [i[0], i[2]] }]

  MAPPED_PLANS = Array.new

  NON_RECURRING_PLANS = {
    orchestration: "fs_orch_pack"
  }

  PRODUCT_NAME.each do |product_name|
    CB_PLANS.each do |plan|
      CURRENCY_INFO.each do |currency|
        BILLING_PERIOD.each do |months, cycle_name|
          MAPPED_PLANS << [ %{#{product_name}_#{plan}_#{currency.downcase}_#{cycle_name}}, "#{product_name}#{plan.to_s}", months ]
        end
      end
    end
  end # [ [ "businessteam_pro_usd_annual", "pro", 6 ], ... ]

  PRODUCT_NAME.each do |product_name|
    CB_PLANS.each do |plan|
      CURRENCY_INFO.each do |currency|
        HALFYEARLY_PERIOD_INFO.each do |months, cycle_name|
          MAPPED_PLANS << [ %{#{product_name}_#{plan}_#{currency.downcase}_#{cycle_name}}, "#{product_name}#{plan.to_s}", months ]
        end
      end
    end
  end # [ [ "businessteam_pro_usd_halfyearly", "pro", 6 ], ... ]

  PLANS.map { |plan|
    BILLING_PERIOD.each do |months, cycle_name|
      MAPPED_PLANS << [ %{#{plan}_#{cycle_name}}, plan.to_s, months ]
    end
  }  # [ [ "sprout_annual", "sprout", 12 ], ... ]

  #class methods
  def self.helpkit_plan
    Hash[*MAPPED_PLANS.map { |i| [i[0], i[1]] }.flatten]
  end

  def self.billing_cycle
    Hash[*MAPPED_PLANS.map { |i| [i[0], i[2]] }.flatten]
  end
  
  private
    def account_info(account)
      {
        :id => account.id,
        :customer => customer_data(account)
      }
    end
    
    def customer_data(account)
      data = CUSTOMER_INFO.inject({}) { |h, (k, v)| h[k] = account.send(v); h }
      data.merge(:email => account.invoice_emails.first)
    end
    
    def subscription_data(subscription)
      { 
        :plan_id => plan_code(subscription), 
        :plan_quantity => subscription.agent_limit.blank? ? TRIAL_PLAN_QUANTITY : subscription.agent_limit
      }
    end
  end
end
