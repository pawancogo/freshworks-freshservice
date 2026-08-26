# frozen_string_literal: true
class PopulateNewMspPlan < ActiveRecord::Migration[6.1]
  shard :none

  PLAN_PRICE = { "USD" => 69, "AUD" => 111, "EUR" => 69, "GBP" => 56, "INR" => 5999 }
  MSP = {id: 16, name: "Core", amount: PLAN_PRICE["USD"], free_agents: 0, day_pass_amount: 5.00,
                 price: PLAN_PRICE, classic: 1, display_name: "Core" }

  def self.up
    begin
      SubscriptionPlan.find_by(id: 16)&.destroy
      plan = SubscriptionPlan.new
      MSP.each { |attr, value| plan.send("#{attr}=", value) }
      plan.save!
    rescue => e
      Rails.logger.error "Exception Occurred when creating core plan: #{e.message}\n#{e.backtrace}"
    end
  end

  def self.down
    begin
      SubscriptionPlan.find_by(name: 'Core').destroy
    rescue => e
      Rails.logger.error "Exception Occurred when destroying core plan: #{e.message}\n#{e.backtrace}"
    end
  end
end
