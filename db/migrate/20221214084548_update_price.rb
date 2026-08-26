class UpdatePrice < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    SubscriptionPlan.where(name: ['Starter','Growth','Pro','Enterprise']).each do |plan|
      plan.update_attribute(:amount, updated_price[plan.canon_name]['USD'])
      plan.update_attribute(:price, updated_price[plan.canon_name])
    end
  end

  def self.down
    SubscriptionPlan.where(name: ['Starter','Growth','Pro','Enterprise']).each do |plan|
      plan.update_attribute(:amount, existing_price[plan.canon_name]['USD'])
      plan.update_attribute(:price, existing_price[plan.canon_name])
    end
  end

  def self.existing_price
    {
      :starter => {"USD" => 19, "AUD" => 25, "EUR" => 15, "GBP" => 15, "INR" => 999, "BRL" => 105, "ZAR" => 290},
	  :growth => {"USD" => 49, "AUD" => 70, "EUR" => 40, "GBP" => 40, "INR" => 2499, "BRL" => 275, "ZAR" => 750},
	  :pro => {"USD" => 89, "AUD" => 125, "EUR" => 75, "GBP" => 70, "INR" => 3999, "BRL" => 495, "ZAR" => 1365},
	  :enterprise => {"USD" => 109, "AUD" => 155, "EUR" => 95, "GBP" => 85, "INR" => 4999, "BRL" => 605, "ZAR" => 1670}
    }.freeze
  end

  def self.updated_price
    {
      :starter => {"USD" => 19, "AUD" => 25, "EUR" => 15, "GBP" => 15, "INR" => 1399, "BRL" => 105, "ZAR" => 290},
      :growth => {"USD" => 49, "AUD" => 70, "EUR" => 40, "GBP" => 40, "INR" => 3599, "BRL" => 275, "ZAR" => 750},
      :pro => {"USD" => 95, "AUD" => 135, "EUR" => 80, "GBP" => 75, "INR" => 6999, "BRL" => 495, "ZAR" => 1365},
      :enterprise => {"USD" => 119, "AUD" => 175, "EUR" => 105, "GBP" => 95, "INR" => 8799, "BRL" => 605, "ZAR" => 1670}
    }.freeze
  end
end
