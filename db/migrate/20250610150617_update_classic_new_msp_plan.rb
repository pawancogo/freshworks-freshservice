# frozen_string_literal: true
class UpdateClassicNewMspPlan < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    begin
      subscription_plan = SubscriptionPlan.find_by(id: 16)
      if subscription_plan
        subscription_plan.update_attribute(:classic, 0)
        puts "Updated Classic to false for subscription plan Core"
      else
        puts "Subscription plan with name 'Core' not found"
      end
    rescue => e
      Rails.logger.error "Exception Occurred when updating core plan: #{e.message}\n#{e.backtrace}"
    end
  end

  def self.down
    begin
      subscription_plan = SubscriptionPlan.find_by(id: 16)
      if subscription_plan
        subscription_plan.update_attribute(:classic, 1)
        puts "Updated Classic to true for subscription plan Core"
      else
        puts "Subscription plan with name 'Core' not found"
      end
    rescue => e
      Rails.logger.error "Exception Occurred when updating core plan: #{e.message}\n#{e.backtrace}"
    end
  end
end
