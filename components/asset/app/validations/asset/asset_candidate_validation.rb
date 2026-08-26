# frozen_string_literal: true

module Asset
  class AssetCandidateValidation < ApiValidation
    attr_accessor :source_id, :source_type, :discovered_asset_name, :meta, :workspace_id

    validates :source_id, required: true, data_type: { rules: Integer }, custom_numericality: { allow_nil: false, only_integer: true, greater_than: 0 }
    validates :workspace_id, required: true, data_type: { rules: Integer }, custom_numericality: { allow_nil: false, only_integer: true, greater_than: 0 }
    validates :discovered_asset_name, required: true, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
    validates :source_type, required: true, data_type: { rules: Integer }, custom_inclusion: { in: Cmdb::AssetCandidate.source_types.values }
    validates :meta, required: true, data_type: { rules: Hash, allow_nil: false }, hash: { asset_mapping_id: { data_type: { required: true, rules: Integer }, custom_numericality: { allow_nil: false, only_integer: true, greater_than: 0 } } }
  end
end
