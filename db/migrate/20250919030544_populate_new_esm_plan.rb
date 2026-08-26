# frozen_string_literal: true
class PopulateNewEsmPlan < ActiveRecord::Migration[6.1]
  shard :none

  PLAN_PRICE = { "USD" => 39, "AUD" => 59, "EUR" => 39, "GBP" => 35, "INR" => 3099 }
  ESM = {id: 17, name: "BusinessTeamPro", amount: PLAN_PRICE["USD"], free_agents: 0, day_pass_amount: 5.00, price: PLAN_PRICE, classic: 0, display_name: "Pro" }

  def self.up
    begin
      SubscriptionPlan.find_by(id: 17)&.destroy
      plan = SubscriptionPlan.new
      ESM.each { |attr, value| plan.send("#{attr}=", value) }
      plan.save!
    rescue => e
      Rails.logger.error "Exception Occurred when creating BusinessTeamPro plan: #{e.message}\n#{e.backtrace}"
    end
  end

  def self.down
    begin
      SubscriptionPlan.find_by(id: 17).destroy
    rescue => e
      Rails.logger.error "Exception Occurred when destroying BusinessTeamPro plan: #{e.message}\n#{e.backtrace}"
    end
  end
end
