class Subscription::Currency < ActiveRecord::Base
  not_sharded
  self.primary_key = :id

  has_many :subscriptions,
		:class_name => "Subscription",
		:foreign_key => :subscription_currency_id

end