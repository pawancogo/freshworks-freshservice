class Subscription
	module ItilSubscription
		extend ActiveSupport::Concern

		REQUESTERS_FOR_FREE_PLAN = 100
		AGENT_LIMIT_FOR_DEDICATED_SUPPORT_AGENT = 50

		include ::Redis::OthersRedis
	    include ::ModelUtilitiesConcerns::ValidationErrors
		include ::Helpdesk::FreshvisualsHelper


		included do
			attribute :asset_size
			attr_accessor :asset_price, :agent_price, :agent_unit_price, :cost_per_asset, :chargebee_collab_qty, :unlimited_asset_plan, :fr_project_licenses_price, :saas_management_price, :skip_entity_limit_validation

			has_one :itil_subscription, :class_name => '::Itil::ItilSubscription', :dependent => :destroy
			delegate :asset_limit, :free_assets, :free_assets=, :total_assets, :requester_limit, :requester_limit=, :transaction_limit, :transaction_limit=, :asset_amount, :total_managed_assets, to: :itil_subscription, allow_nil: true

			has_many :subscription_asset_plans,  :class_name => '::Itil::SubscriptionAssetPlan', :dependent => :delete_all
			has_many :asset_plans, :class_name => '::Itil::AssetPlan', :through => :subscription_asset_plans

			validate :check_asset_limit, on: :update

			before_create :set_itil_subscription
			before_update :update_itil_subscription, :build_asset_plans

			after_update :update_cache_and_redis
			after_update :remove_deleted_customers, if: :subscription_reactivated?
			after_update :remove_fm_redis_key, :remove_interstellar_redis_keys, if: %i[saved_change_to_state? status_changed_from_trial?]
			after_commit :sync_account_in_feature_management_portal, on: :update, if: -> { plan_changed? || saved_change_to_state? }
			after_commit :process_features_on_subscription_activation, on: :update, if: :subscription_activated?
			after_commit :deactivate_freshvisuals, on: :update, if: :subscription_suspended?
			after_commit :reactivate_freshvisuals, on: :update, if: :status_changed_from_suspended?
			after_commit :folder_hierarchy_move_folders_to_root, on: [:update], unless: :plan_changed?
			after_commit :downgrade_surveys, :remove_tfs_config_fields, on: :update, if: :plan_changed?
			after_commit :sync_tfs_fields, on: :update, if: :plan_upgraded_to_tfs?

			validates_numericality_of :agent_limit, :if => :itil_free_plan?, :less_than_or_equal_to => AGENTS_FOR_FREE_PLAN, 
				:message => ::I18n.t('not_eligible_for_free_plan')
		end

		class_methods do
			def itil_free_agent_count
				where(state: ACTIVE_FREE, amount: 0.00).sum(:agent_limit).to_i
			end
		end

		%W(Blossom Garden Estate Forest).each do |plan|
			define_method("#{plan.downcase}?") do
				self.subscription_plan_id == SubscriptionPlan::SUBSCRIPTION_PLAN_IDS.key(plan)
			end
		end

		def itil_free_plan?
			self.subscription_plan.name == SubscriptionPlan::SUBSCRIPTION_PLANS[:sprout]
		end 

		def unlimited_asset_plan?
			# attribute set or current plan defined to unlimited 
			self.unlimited_asset_plan || self.asset_limit.nil?
		end

		%w(V1 V2 V3).each do |version|
			define_method("#{version.downcase}_plan?") do
				plan_version.eql?(version)
			end
		end

		def plan_version
			SubscriptionPlan::SUBSCRIPTION_PLANS_VERSION_BY_ID[subscription_plan_id]
		end
		
		def non_asset_plan?
			SubscriptionPlan::NON_ASSET_PLANS.keys.include?(subscription_plan_id)
		end

		def was_non_asset_plan?
			SubscriptionPlan::NON_ASSET_PLANS.keys.include?(subscription_plan_id_was)
		end

		def fr_project_plan?
			SubscriptionPlan::FR_PROJECT_PLANS.key?(subscription_plan_id)
		end

		def copilot_plan?
			SubscriptionPlan::FREDDY_ADDON_PLANS.key?(subscription_plan_id)
		end

		def fr_project_addon
			{id: SubscriptionPlan::FR_PROJECT_ADDON_INFO[:addon_id], quantity: requester_pm_total_licenses.to_i}
		end

		def saas_addon
			{id: SubscriptionPlan::SAAS_ADDON_ID, quantity: saas_user_limit}
		end

		def sandbox_plan?
			SubscriptionPlan::SANDBOX_ADDON_PLANS.key?(subscription_plan_id)
		end

		# rubocop:disable Style/RedundantSelf
		def fr_project_addon=(addon)
			# addon will be empty hash ({}) if a non fr_project inclusive plan is selected or valid plan is selected but no licenses are purchased
			return if self.fr_project_addon[:quantity] == addon[:quantity].to_i

			# if addon is empty hash then addon[:quantity].to_i will be 0, as required
			self.requester_pm_total_licenses = addon[:quantity].to_i
		end
		# rubocop:enable Style/RedundantSelf

		def business_agent_addon_supported_plan?
			SubscriptionPlan::BUSINESS_AGENT_ADDON_PLANS.key?(subscription_plan_id)
		end

		def chargeable_assets
			was_non_asset_plan? ? 0 : (asset_limit.nil? ? asset_limit : (asset_limit - free_assets))
		end

		def total_assets_limit # if nil -> unlimited
			asset_packets_size = Itil::AssetPlan.total_asset_size(asset_addons, plan_version)
			asset_packets_size += free_assets if asset_packets_size.present?
		end

		def plan_changed?
			saved_change_to_subscription_plan_id?
		end

		def folder_hierarchy_move_folders_to_root
			return if SubscriptionPlan::SOLUTION_FOLDER_HIERARCHY.include?(plan_canon_name)
			SidekiqWorker.enqueue(Solution::Folder::MoveDescendantArticlesToRootWorker, {})
		end

   def asset_addons
     @asset_addons = Itil::AssetPlan.plans_hash_arr asset_size, renewal_period, plan_version
   end

		def asset_addons=(addons)
			if( (addons - asset_addons).present? or (asset_addons - addons).present? )
				set_asset_addons addons 
			end
		end

		def asset_size
			@asset_size = defined?(@asset_size) ? @asset_size : chargeable_assets
		end

		def asset_size=(val)
			val = val.to_i unless val.nil?
			# val.nil? to check if moving to unlimited plan
			attribute_will_change!('asset_size') if (val.nil? || (asset_size.to_i != val))
			@asset_size = val
		end

		def reset_asset_addons
			@reset_asset_addons = true
		end

		def itil_paying_account?
			active? && amount > 0.00
		end
		
		def set_credits_given
			update_columns(credits_given: true)
		end

		def issued_requester_pm_licenses
			license_count_redis_key = Itil::RedisKeys::REQUESTER_FR_PM_LICENSE_USERS % { account_id: account.id }
			BaseRedis.smembers(license_count_redis_key).length
		end

		def premium_v3?
			premium? && v3_plan?
		end

		protected

		def check_asset_limit
			return if skip_entity_limit_validation
			if !(trial? or suspended? or non_asset_plan? or unlimited_asset_plan?) && total_assets_limit < total_assets.to_i
				errors.add(:base, I18n.t("subscription.error.lesser_assets", :asset_count => total_assets.to_i))
			end
		end

		def check_requester_pm_license_limit
			return unless fr_project_plan?
			license_count_redis_key = Itil::RedisKeys::REQUESTER_FR_PM_LICENSE_USERS % { account_id: account.id }
			issued_licenses = BaseRedis.smembers(license_count_redis_key).length
			return unless requester_pm_total_licenses.to_i < issued_licenses
			errors.add(:base, I18n.t("subscription.error.lesser_requester_pm_licenses", requester_pm_licenses: issued_licenses))
		end

		private

			def set_asset_addons(addon_arr)
				reset_asset_addons
				@asset_addons = addon_arr
			end

			def set_itil_subscription
				attr_hash = {:asset_limit => subscription_plan.free_assets, :free_assets => subscription_plan.free_assets}
				attr_hash.merge!(:requester_limit => REQUESTERS_FOR_FREE_PLAN) if itil_free_plan?
				self.build_itil_subscription(attr_hash).account_id = account.id
			end

			def update_itil_subscription
				# Priya - asset_size_changed? needs to be checked
				return unless self.changes.key?(:subscription_plan_id) || asset_size_changed?
				req_limit = itil_free_plan? ? REQUESTERS_FOR_FREE_PLAN : nil
				if self.non_asset_plan?
					set_asset_addons []
					ci_limit , ci_amount = [0,0]
				else
					# At this point plan might have been changed, but still not yet commited. Hence get the old plan id's version
					set_asset_addons(nil)
					ci_limit = total_assets_limit
					ci_amount = asset_price
				end
				itil_subscription.update(:requester_limit => req_limit, :asset_limit => ci_limit,
					:asset_amount => ci_amount,:free_assets => free_assets)
			end

			def collab_to_set?
				false
				#chargebee_collab_qty || collab_supported?
			end

			def build_asset_plans
				if asset_size_changed? or @reset_asset_addons.present?
					upsert_array, asset_plan_ids = construct_asset_plan_array
					remove_asset_plan(asset_plan_ids)
					upsert_asset_plan(upsert_array) if upsert_array.any?
				end
			end

			def upsert_asset_plan(upsert_array)
				subscription_asset_plans.import! Itil::AssetPlan::SUBSCRIPTION_ASSET_PLAN_MAPPING_COLUMNS, upsert_array, on_duplicate_key_update: [:asset_plan_id]
			end

			def remove_asset_plan(plan_ids)
				subscription_asset_plans.where.not(asset_plan_id: plan_ids).delete_all
			end

			def construct_asset_plan_array
				result = []
				asset_plan_ids = []
				asset_addons.each do |plan_hash|
					asset_plan_id = Itil::AssetPlan.asset_pack_ids_by_key[plan_hash[:id]]
					result << [asset_plan_id, account.id, id, plan_hash[:quantity]]
					asset_plan_ids << asset_plan_id
				end
				return result, asset_plan_ids
			end

			%W(asset_size).each do |addon|
				define_method("#{addon}_changed?") do
					changed.include? (addon)
				end
			end

			def remove_deleted_customers
				DeletedCustomers.find_by(account_id: account_id)&.remove_customer
			end

			def subscription_reactivated?
				saved_change_to_state? && %w(suspended free).include?(state_before_last_save)
			end

			def reset_portal_cache?
				saved_change_to_subscription_plan_id? && saved_changes[:subscription_plan_id].include?(SubscriptionPlan.where(name: "Sprout").select(:id).first.id)
			end

			def update_cache_and_redis
				args = { account_id: account_id,
							state_changes: saved_changes[:state].to_a, :reset_portal_cache? => reset_portal_cache?}
				GlobalSidekiqWorker.enqueue(Itil::UpdateSubscription, args)
			end

			def subscription_activated?
				previous_changes.key?('state') && active?
			end

			def subscription_suspended?
				previous_changes.key?('state') && suspended?
			end

			def status_changed_from_suspended?
				previous_changes['state']&.first == 'suspended'
			end

			def status_changed_from_trial?
				previous_changes['state']&.first == TRIAL
			end

			def process_features_on_subscription_activation
				remove_cdn_feature
				enable_dispay_alert_intelligence_feature
				create_major_incident_feature
				account.enable_freddy_banner if account.freddy_copilot_addon?
				enable_instance_management_feature
			end

			def remove_cdn_feature
				account.features.attachments_from_cdn&.destroy
			end

			def enable_dispay_alert_intelligence_feature
				return if account.features_included?(:display_alert_intelligence)

				account.add_feature(:display_alert_intelligence) if account.features_included?(:alert_management) && premium_v3_plan_and_not_sandbox? && account.enable_display_alert_intelligence?
			end

			def create_major_incident_feature
				# check when reactivation of account from suspended state happens
				return if account.features_included?(:major_incident)

				account.add_feature(:major_incident) if premium_v3_plan_and_not_sandbox?
			end

			def enable_instance_management_feature
				return if !enterprise_plan? || account.features_included?(:instance_management_enable)
				account.add_feature(:instance_management_enable)
			end

			def premium_v3_plan_and_not_sandbox?
				premium_v3? && !is_sandbox?
			end

			def sync_account_in_feature_management_portal
				SidekiqWorker.enqueue(FeatureManagement::AccountSyncWorker, { account_id: Account.current.id, action: :update })
			end

		def remove_fm_redis_key
			BaseRedis.remove_key(Redis::RedisKeys::COMPLETED_FM_EVENTS % { account_id: account_id })
		end

		def remove_interstellar_redis_keys
			BaseRedis.remove_key(Redis::RedisKeys::ACCOUNT_SEGMENT_INFO % { account_id: account_id })
			BaseRedis.remove_key(Redis::RedisKeys::INTERSTELLAR_ACCOUNT_INFO % { account_id: account_id }) if Account.current.grow_calendly_req_demo?
		end

		def downgrade_surveys
			return unless account.csat_survey_serv?
			SidekiqWorker.enqueue(Csat::DowngradeWorker, { account_id: account.id })
		end

		def plan_upgraded_to_tfs?
			return false unless plan_changed? && account.tfs_unification?

			SubscriptionPlan::ML_TFS_PRO_PLAN.key?(saved_change_to_subscription_plan_id[0]) &&
				SubscriptionPlan::ML_TFS_PLANS.key?(subscription_plan_id)
		end

		def sync_tfs_fields
			SidekiqWorker.enqueue(Freddy::SyncTfsFieldsWorker, { account_id: account.id })
		end

		def remove_tfs_config_fields
			SidekiqWorker.enqueue(Freddy::RemoveTfsConfigFieldsWorker, { account_id: account.id })
		end
	end
end

