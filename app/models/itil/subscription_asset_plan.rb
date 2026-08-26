class Itil::SubscriptionAssetPlan < ApplicationRecord
	self.table_name = "itil_subscription_asset_plans"

	belongs_to_account

	belongs_to :subscription
	belongs_to :asset_plan, :class_name => 'Itil::AssetPlan'


	validates_uniqueness_of :asset_plan_id, :scope => [:account_id , :subscription_id]
end