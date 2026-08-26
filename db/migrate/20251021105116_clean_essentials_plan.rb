class CleanEssentialsPlan < ActiveRecord::Migration[5.2]
  shard :none

  PLAN_PRICE = { "USD" => 39, "AUD" => 59, "EUR" => 39, "GBP" => 35, "INR" => 3099 }
  ESSENTIALS = { name: "Essentials", amount: PLAN_PRICE["USD"], free_agents: 0, day_pass_amount: 5.00,
                 price: PLAN_PRICE, classic: 1, display_name: "Essentials" }

  def self.up
    begin
      SubscriptionPlan.find_by(name: 'Essentials').destroy
      clean_essentials_addon
    rescue => e
      Rails.logger.error "Exception Occurred when destroying Essentials Plan: #{e.message}\n#{e.backtrace}"
    end
  end

  def clean_essentials_addon
    begin
      essentials_plan = SubscriptionPlan.find_by(name: "Essentials")
      essential_add_on_ids = Subscription::Addon.where(name: [Subscription::Addon::INTEGRATION_ADDON, 'Freddy Copilot']).pluck(:id)
      Subscription::PlanAddon.where(subscription_addon_id: essential_add_on_ids, subscription_plan_id: essentials_plan.id).destroy_all
    rescue => e
      Rails.logger.error "Exception Occurred when cleaning Essentials Plan Addons: #{e.message}\n#{e.backtrace}"
    end
  end

  def self.down
    begin
      plan = SubscriptionPlan.new
      ESSENTIALS.each { |attr, value| plan.send("#{attr}=", value) }
      plan.id = 15
      plan.save!
      populate_essentials_addons
    rescue => e
      Rails.logger.error "Exception Occurred when adding Essentials Plan: #{e.message}\n#{e.backtrace}"
    end
  end

  def populate_essentials_addons
    begin
      essential_add_ons = Subscription::Addon.where(name: [Subscription::Addon::INTEGRATION_ADDON, 'Freddy Copilot'])

      essentials_plan = SubscriptionPlan.find_by(name: "Essentials")
      essential_add_ons.each do |add_on|
        essentials_plan.addons << add_on
      end
    rescue => e
      Rails.logger.error "Exception Occurred when populating Essentials Plan Addons: #{e.message}\n#{e.backtrace}"
    end
  end
end
