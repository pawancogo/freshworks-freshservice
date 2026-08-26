# frozen_string_literal: true
class PopulateEssentialsPlan < ActiveRecord::Migration[5.2]
  shard :none

  PLAN_PRICE = { "USD" => 39, "AUD" => 59, "EUR" => 39, "GBP" => 35, "INR" => 3099 }
  ESSENTIALS = { name: "Essentials", amount: PLAN_PRICE["USD"], free_agents: 0, day_pass_amount: 5.00,
                 price: PLAN_PRICE, classic: 1, display_name: "Essentials" }

  def self.up
    begin
      plan = SubscriptionPlan.new
      ESSENTIALS.each { |attr, value| plan.send("#{attr}=", value) }
      plan.save!
    rescue => e
      Rails.logger.error "Exception Occurred when adding Essentials Plan: #{e.message}\n#{e.backtrace}"
    end
  end

  def self.down
    begin
      SubscriptionPlan.find_by(name: 'Essentials').destroy
    rescue => e
      Rails.logger.error "Exception Occurred when destroying Essentials Plan: #{e.message}\n#{e.backtrace}"
    end
  end
end
