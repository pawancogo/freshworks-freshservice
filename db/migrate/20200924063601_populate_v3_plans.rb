class PopulateV3Plans < ActiveRecord::Migration[5.2]
  shard :none

  # Only USD pricing is updated. Changes are only in Pro & enterprise
  PLAN_PRICE = {
      :starter => {"USD"=>19.0, "AUD"=>29.0, "EUR"=>22.0, "GBP"=>16.0, "INR"=>999.0, "BRL" => 79, "ZAR" => 299},
      :growth => {"USD"=>49, "AUD"=>69, "EUR"=>42, "GBP"=>36, "INR"=>2499, "BRL" => 199, "ZAR" => 749},
      :pro => {"USD"=>89, "AUD"=>108, "EUR"=>62, "GBP"=>57, "INR"=>3499, "BRL" => 329, "ZAR" => 1199},
      :enterprise => {"USD"=>109, "AUD"=>140, "EUR"=>77, "GBP"=>72, "INR"=>4499, "BRL" => 399, "ZAR" => 1499}
  }

  PLAN_LIST = [
      { :name => 'Starter', :amount => PLAN_PRICE[:starter]["USD"], :free_agents => 0, :day_pass_amount => 3.00,
        :price => PLAN_PRICE[:starter], :classic => 1, :display_name => "Starter" },
      { :name => 'Growth', :amount => PLAN_PRICE[:growth]["USD"], :free_agents => 0, :day_pass_amount => 7.00,
        :price => PLAN_PRICE[:growth], :classic => 1, :display_name => "Growth" },
      { :name => 'Pro', :amount => PLAN_PRICE[:pro]["USD"], :free_agents => 0, :day_pass_amount => 14.00,
        :price => PLAN_PRICE[:pro],:classic =>1 , :display_name => "Pro" },
      { :name => "Enterprise", :amount => PLAN_PRICE[:enterprise]["USD"], :free_agents => 0, :day_pass_amount => 18.00,
        :price => PLAN_PRICE[:enterprise],:classic =>1, :display_name => "Enterprise" }
  ]

  # TODO:Priya - Check for trial_period usage
  def self.up
    PLAN_LIST.each do |plan|
      new_plan = SubscriptionPlan.new
      %w(name amount free_agents day_pass_amount price classic display_name).map(&:to_sym).each { |elem| new_plan.send("#{elem}=", plan[elem]) }
      new_plan.save!
    end
  end

  def self.down
    SubscriptionPlan.where(name: PLAN_LIST.collect{|e| e[:name]}).destroy_all
  end

  def self.expose_new_plans
    SubscriptionPlan.where(name: PLAN_LIST.collect{|e| e[:name]}).update_all(classic: 0)
    SubscriptionPlan.where(name: ['BlossomFeb2018', 'GardenFeb2018', 'EstateFeb2018', 'ForestFeb2018']).update_all(classic: 1)
  end

  def self.hide_new_plans
    SubscriptionPlan.where(name: PLAN_LIST.collect{|e| e[:name]}).update_all(classic: 1)
    SubscriptionPlan.where(name: ['BlossomFeb2018', 'GardenFeb2018', 'EstateFeb2018', 'ForestFeb2018']).update_all(classic: 0)
  end
end
