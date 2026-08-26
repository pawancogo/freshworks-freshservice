class Subscription::Addon < ActiveRecord::Base
  not_sharded
  self.primary_key = :id
	
	has_many :subscription_plan_addons, class_name: "Subscription::PlanAddon", foreign_key: :subscription_addon_id
	has_many :plans,class_name: "SubscriptionPlan", through: :subscription_plan_addons, source: :subscription_plan

	has_many :subscription_addon_mappings, class_name: "Subscription::AddonMapping", foreign_key: :subscription_addon_id
	has_many :subscriptions, through: :subscription_addon_mappings

	validates_uniqueness_of :name
	validates_presence_of :amount, greater_than: 0
	validates_presence_of :renewal_period, only_integer: true, greater_than: 0

  ESM_ONLY_ADDONS = ['Freddy Copilot', 'Freddy']
	ADDON_TYPES = {
		on_off: 1,
		agent_quantity: 2,
		portal_quantity: 3
	}

  SAAS_ADDON = 'SaaS Management'.freeze
	INTEGRATION_ADDON = 'Connector App Tasks'.freeze
  ESIGNATURE_ADDON = 'Esignature'.freeze
	SANDBOX_ADDON = 'Sandbox'.freeze

	FSITIM_ADDON_MAPPING = {
		'freshservice_it_infra_mgmt_growth' => 'Freshservice IT Infra Mgmt Growth',
		'freshservice_it_infra_mgmt_pro' => 'Freshservice IT Infra Mgmt Pro',
		'freshservice_it_infra_mgmt_enterprise' => 'Freshservice IT Infra Mgmt Enterprise'
	}.freeze

  class << self
		# i/p - 'round_robin_v2' or ['round_robin_v2', '100_packet_annual', 'project_v2']
		# o/p - single Subscription::Addon or ActiveRelation multiple records
		def fetch_addon(addon_id)
			addon_ids = Array(addon_id)
			addon_names = addon_ids.map do |id|
				#TODO: Normalize the strings to lowercase prior to applying the condition check FR FS-359196
				FSITIM_ADDON_MAPPING.fetch(id, id.tr('_', ' ').titleize)
			end
			result = where(name: addon_names)
			addon_id.is_a?(String) ? result.first : result
		end

		def retrieve_addon_price_from_ubx(addon_id)
			Billing::Service::AddonService.addon_amount(addon_id) / 100.0
		end
  end

	def billing_addon_id
		name.tr(' ', '_').downcase.to_sym
	end

	def billing_quantity(subscription)
		return subscription.saas_user_limit if SAAS_ADDON.eql?(name)
		case addon_type
		when ADDON_TYPES[:agent_quantity]
			subscription.agent_limit		
		when ADDON_TYPES[:portal_quantity]
			subscription.account.portals.count	
		end
	end

	def features
		AddonConfig[name]
	end

	def allowed_in_plan?(plan)
		plan.addons.include?(self)
	end
end