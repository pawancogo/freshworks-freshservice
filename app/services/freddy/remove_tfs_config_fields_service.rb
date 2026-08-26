# frozen_string_literal: true

module Freddy
  class RemoveTfsConfigFieldsService
    def initialize(subscription)
      @subscription = subscription
      @account = subscription.account
    end

    def call
      return unless field_removal_eligible? && ml_tfs_config

      return unless remove_forest_fields_from_ml_tfs_config
      ml_tfs_config.save
      return unless @account.tfs_unification?

      Freddy::Central::TicketFieldSuggesterHelper.new.push_tfs_field_destroy_events(
        removed_fields: Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_FOREST_PLAN
      )
    end

    private

    def field_removal_eligible?
      if @account.tfs_unification?
        SubscriptionPlan::ML_TFS_PRO_PLAN.key?(@subscription.subscription_plan_id)
      else
        @account.tfs_enabled? && SubscriptionPlan::ML_TFS_PRO_PLAN.key?(@subscription.subscription_plan_id)
      end
    end

    def ml_tfs_config
      @ml_tfs_config ||= ::Config.ml_tfs
    end

    def remove_forest_fields_from_ml_tfs_config
      updated = false
      updated |= remove_tfs_fields_from_config(:eligible_fields)
      updated |= remove_tfs_fields_from_config(:fields)
      updated
    end

    def remove_tfs_fields_from_config(key)
      current_fields = ml_tfs_config.config[key] || []
      removable_fields = ::Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_FOREST_PLAN
      intersecting_fields = current_fields & removable_fields
      return false if intersecting_fields.empty?

      ml_tfs_config.config[key] = current_fields - removable_fields
      true
    end
  end
end
