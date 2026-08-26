# frozen_string_literal: true
module Itil
  class AssetsValidation < ::ApiValidation
    attr_reader :item_ids, :cmdb_request_id, :cmdb_request_type

    validates :item_ids, required: true, data_type: { rules: Array , allow_nil: false}, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, custom_length: { maximum: -> { ::Itil::ApiItilConstants::ITIL_BULK_ACTION_LIMIT }, message_options: { element_type: :values } }, on: :associate
    validates :cmdb_request_id, required: true, data_type: { rules: Integer, greater_than: 0, allow_nil: false }, on: :detach
    validates :cmdb_request_type, data_type: { rules: String, allow_nil: true }, custom_inclusion: { in: Cmdb::AssetAssociationConstants::ASSOCIATION_TYPE }
  end
end
