# frozen_string_literal: true
class TrialSubscriptionsValidation < ApiValidation
  attr_accessor :trial_plan
  validates :trial_plan, required: true, data_type: { rules: Integer }, custom_inclusion: {in: SubscriptionPlan::SUBSCRIPTION_PLAN_IDS.keys[10..-1]}, on: :create
end
