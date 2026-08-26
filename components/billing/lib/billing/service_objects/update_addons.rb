# frozen_string_literal: true
module Billing::ServiceObjects
  class UpdateAddons

    attr_reader :params

    # cb_addon_params = {"business_agents"=>{"amount"=>3900, "id"=>"business_agents", "object"=>"addon", "quantity"=>1, "unit_price"=>3900}, "api_pack_v3"=>{"amount"=>350000, "id"=>"api_pack_v3", "object"=>"addon", "quantity"=>1, "unit_price"=>350000}}
    def initialize(subscription: Account.current.subscription, params: {})
      @params = params
      @subscription = subscription
      @trial_addons = Account.current.business_agent_addon_trial_feature_enabled? ? active_trial_addons : []
      @old_addons = subscription.addons - @trial_addons  # active addons
      @cb_addon_params = params[:cb_addon_params].with_indifferent_access
      @addons_added = params[:applicable_plan_addons] - @old_addons
      @addons_removed =  @old_addons - params[:applicable_plan_addons]
      @addons_updated =   params[:applicable_plan_addons] & @old_addons
    end

    def process
      return response unless (params[:applicable_plan_addons].any? || @old_addons.any?)
      ActiveRecord::Base.transaction do
        remove_addons
        upsert_addons
      end
      @subscription.reload # reloading the subscription object since addons are directly updated using sql query in update_addons
      @subscription.account.clear_addons_from_cache
      upsert_addons_im_cloned_accounts
      response
    end

    private

    def upsert_addons
      Subscription::AddonMapping.import! Ubx::Constants::SUBSCRIPTION_ADDON_MAPPING_COLUMNS, construct_upsert_array, :on_duplicate_key_update => [:quantity] if @addons_added.any? or @addons_updated.any?
    end

    def remove_addons
      Subscription::AddonMapping.where(subscription_addon_id: (@addons_removed).map(&:id), account_id: Account.current.id, subscription_id: @subscription.id).delete_all  if @addons_removed.any?
    end

    def construct_upsert_array
      result = []
      addon_mappings_data = Subscription::AddonMapping.where(account_id: Account.current.id)
      params[:applicable_plan_addons].each { |addon|
        if addon_mapping = addon_mappings_data.detect {|addon_mapping| addon_mapping.subscription_addon_id == addon.id}
          if addon_mapping.quantity != @cb_addon_params[addon.billing_addon_id.to_s][:quantity]
            addon_mapping.quantity = @cb_addon_params[addon.billing_addon_id.to_s][:quantity]
            result << addon_mapping
          end
        else
          result << Subscription::AddonMapping.new({subscription_addon_id: addon.id, quantity: @cb_addon_params[addon.billing_addon_id.to_s][:quantity], account_id: Account.current.id, subscription_id: @subscription.id} )
        end
      }
      result
    end

    def active_trial_addons
      Account.current.addons.where(id: Account.current.subscription_trials.active_trial_addons.pluck(:entity_id))
    end

    def response
      {
        addons_added: @addons_added,
        addons_removed: @addons_removed,
        addons_updated: @addons_updated
      }
    end

    def upsert_addons_im_cloned_accounts
      Rails.logger.info "upsert_addons_im_cloned_accounts:: #{response.inspect}"

      addons_quantity_map = Subscription::AddonMapping.where(account_id: Account.current.id)
                                                      .pluck(:subscription_addon_id, :quantity)
                                                      .to_h
      Rails.logger.info "upsert_addons_im_cloned_accounts addons_quantity_map:: #{addons_quantity_map.inspect}"

      upsert_addons = [response[:addons_added], response[:addons_updated]].flatten
      process_im_addons(upsert_addons, :save, addons_quantity_map)
      process_im_addons(response[:addons_removed], :destroy)

    end

    def process_im_addons(addons, operation, addons_quantity_map = nil)
      return if addons.blank?

      SidekiqWorker.enqueue(InstanceManagement::ReverseSyncWorker,
        {
          account_id: Account.current.id,
          model_name: 'Subscription::AddonMapping',
          entity_api_name: addons.map(&:id),
          operation: operation,
          entity_hash: { quantity_hash: addons_quantity_map, bulk_operation: true }
        }
      )
    end
  end
end