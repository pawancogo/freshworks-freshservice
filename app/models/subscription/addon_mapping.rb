class Subscription::AddonMapping < ActiveRecord::Base
	not_sharded	
	self.primary_key = :id

	belongs_to :subscription, :class_name => "Subscription"
	belongs_to :subscription_addon, :class_name => "Subscription::Addon"

	validates_uniqueness_of :subscription_addon_id, :scope => :subscription_id
	before_create :set_account_id

	after_commit :update_addons_im_sandbox_accounts, on: [:create, :update], if: -> { subscription.account.reverse_sync_for_im_sandbox_accounts? }
	after_destroy_commit :delete_addons_im_sandbox_accounts, if: -> { subscription.account.reverse_sync_for_im_sandbox_accounts? }

	def set_account_id
		self.account_id = subscription.account_id
	end

	def im_reverse_sync(addon_action, subscription_addon_ids, options = {})
		Rails.logger.info("options:: #{options.inspect}")
		Rails.logger.info("addon_action:: #{addon_action.inspect}")
		Rails.logger.info("subscription_addon_id:: #{subscription_addon_ids.inspect}")
		acc_subscription = Account.current.subscription
		if addon_action.eql?('destroy')
			remove_im_addon_mapping(acc_subscription.id, subscription_addon_ids)
		else
			upsert_im_addon_mapping(acc_subscription.id, subscription_addon_ids, options)
		end
		acc_subscription.reload
		Account.current.clear_addons_from_cache
	end

	def remove_im_addon_mapping(subscription_id, subscription_addon_id)
		Subscription::AddonMapping.where(subscription_id: subscription_id, subscription_addon_id: subscription_addon_id, account_id: Account.current.id).delete_all
	end

	def upsert_im_addon_mapping(subscription_id, subscription_addon_ids, options)
		addons_mapping = []
		if options['bulk_operation']
			quantity_hash = options['quantity_hash']
			subscription_addon_ids.each do |addon_id|
				addons_mapping << im_addon_mapping_obj(subscription_id, addon_id, quantity_hash[addon_id.to_s])
			end
		else
			addons_mapping << im_addon_mapping_obj(subscription_id, subscription_addon_ids, options['quantity'])
		end
		Rails.logger.info("addons_mapping:: #{addons_mapping.inspect}")
		Subscription::AddonMapping.import! Ubx::Constants::SUBSCRIPTION_ADDON_MAPPING_COLUMNS, addons_mapping, on_duplicate_key_update: [:quantity]
	end

	def im_addon_mapping_obj(subscription_id, subscription_addon_id, quantity)
		addon_mapping = Subscription::AddonMapping.find_or_initialize_by(subscription_id: subscription_id, subscription_addon_id: subscription_addon_id, account_id: Account.current.id)
		addon_mapping.quantity = quantity
		addon_mapping
	end

	def update_addons_im_sandbox_accounts
		upsert_addons_im_cloned_accounts(:save)
	end

	def delete_addons_im_sandbox_accounts
		upsert_addons_im_cloned_accounts(:destroy)
	end

	def upsert_addons_im_cloned_accounts(addon_action)
		SidekiqWorker.enqueue(InstanceManagement::ReverseSyncWorker, {
		  account_id: account_id,
		  model_name: 'Subscription::AddonMapping',
		  entity_api_name: subscription_addon_id,
		  operation: addon_action,
		  entity_hash: { quantity: quantity }
		})
	end
end