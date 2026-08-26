class SubscriptionPayment < ApplicationRecord
  
  self.primary_key = :id
  serialize :meta_info
  
  include HTTParty
  NON_RECURRING_PAYMENTS = {
    day_pass: "Day Pass"
  }
  
  belongs_to :subscription
  belongs_to :account

  scope :non_misc_payments, -> { where(misc: false) }

  before_create :set_info_from_subscription

  def self.stats
    {
      last_month: where(created_at: ((Time.zone.now.ago 1.month).beginning_of_month..(Time.zone.now.ago 1.month).end_of_month)).sum(:amount),
      this_month: where(created_at: (Time.zone.now.beginning_of_month..Time.zone.now.end_of_month) ).sum(:amount),
      last_30: where(created_at: ((Time.zone.now.ago 1.month)..Time.zone.now) ).sum(:amount)
    }
  end

  def self.day_pass_stats
    {
      this_month: joins("INNER JOIN  day_pass_purchases on day_pass_purchases.payment_id = subscription_payments.id")
        .where(created_at: (Time.zone.now.beginning_of_month..Time.zone.now.end_of_month)).sum(:amount)
    }
  end

  def agents
    meta_info[:agents]
  end

  def free_agents
    meta_info[:free_agents]
  end

  def assets
    meta_info[:assets]
  end

  def plan_name
    plan_id = meta_info[:plan] 
    SubscriptionPlan.find(plan_id).name
  end

  def renewal_period
    meta_info[:renewal_period]
  end

  def renewal_type
    subscription.renewal_period == 1 ? "Monthly" : "Annual"
  end

  def to_s
    return meta_info[:description] if misc
    "#{Freshservice::Support.support_name} #{plan_name} #{renewal_type} subscription for #{agents} Agents (with #{assets} assets)"
  end

  def usd_equivalent
    subscription.usd_equivalent
  end

  #One time payments
  def self.day_pass_purchases
    day_passes = 0
    non_recurring_payments.each do |payment|
      day_passes += payment.amount if payment.to_s.include?(NON_RECURRING_PAYMENTS[:day_pass])
    end
    day_passes
  end

  def self.non_recurring_payments(start_date = 1.month.ago.beginning_of_month, 
    end_date = 1.month.ago.end_of_month.end_of_day)
    joins("INNER JOIN subscriptions ON subscription_payments.account_id = subscriptions.account_id and subscriptions.state = 'active'")
      .where([ "subscription_payments.created_at > ? AND subscription_payments.created_at < ? AND subscription_payments.misc = 1", 
        start_date, end_date ])
  end

  def set_info_from_subscription
    self.account = subscription.account
  end

  def send_receipt
    return unless amount > 0
    if setup?
      SubscriptionNotifier.setup_receipt(self).deliver_custom
    elsif misc?
      # SubscriptionNotifier.misc_receipt(payment).deliver_custom #Has been moved to subscription itself.
    else
      SubscriptionNotifier.charge_receipt(self).deliver_custom
    end
    true
  end
end
