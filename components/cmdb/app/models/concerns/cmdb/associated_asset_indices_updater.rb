# frozen_string_literal: true
module Cmdb
  module AssociatedAssetIndicesUpdater
    extend ActiveSupport::Concern

    included do
      after_commit :update_associated_assets_indices, on: :update, if: :update_asset_indices?
    end

    ASSOCIATIONS_TO_UPDATE_BY_MODEL = {
      'User' => { associations: [:config_items, :managed_config_items], attributes_to_observe: %w[name string_uc02 email], method_to_call: :trigger_es_worker },
      'Itil::Product' => { attributes_to_observe: %w[name], method_to_call: :trigger_central_push_v2 }
    }.deep_freeze

    private

    def update_associated_assets_indices
      method_to_call = ASSOCIATIONS_TO_UPDATE_BY_MODEL[self.class.name][:method_to_call]
      safe_send(method_to_call) if method_to_call.present?
    end

    def trigger_es_worker
      SidekiqWorker.enqueue(UpdateAssociatedEsDocs, { base_class_name: self.class.name, base_object_id: id, associations: ASSOCIATIONS_TO_UPDATE_BY_MODEL[self.class.name][:associations] })
    end

    def trigger_central_push_v2
      options = {
        conditions: @conditions,
        joins: @joins
      }
      SidekiqWorker.enqueue(AssociatedEntitiesCentralPush, { klass_name: 'Cmdb::ConfigItem', exec_method_name: :push_to_central_v2, options: options })
    end

    def update_asset_indices?
      observed_attributes_changed? && asset_association_present?
    end

    def observed_attributes_changed?
      observed_attributes = ASSOCIATIONS_TO_UPDATE_BY_MODEL[self.class.name][:attributes_to_observe]
      changed_attributes =  get_associated_model_changes
      (observed_attributes & changed_attributes).present?
    end

    def get_associated_model_changes
      @model_changes.keys.map(&:to_s) # @model_changes should be present in respective model which includes this helper.
    end

    def asset_association_present?
      if self.class.name == 'Itil::Product'
        @conditions = ["cmdb_ci_level_0_fields.#{::Cmdb::CiLevel_0Field.product_field} = ? AND cmdb_config_items.roots_ref_id = ?", id, ::Cmdb::CmdbConstants::CI_TYPES[:hardware]]
        @joins = 'INNER JOIN cmdb_ci_level_0_fields ON cmdb_config_items.id = cmdb_ci_level_0_fields.config_item_id AND cmdb_config_items.account_id = cmdb_ci_level_0_fields.account_id'
        Account.current.config_items.joins(@joins).where(@conditions).exists?
      else
        ASSOCIATIONS_TO_UPDATE_BY_MODEL[self.class.name][:associations].any? { |association| send(association).exists? }
      end
    end
  end
end
