class DataMigrationMappingValidation < ApiValidation
  attr_accessor :source_workspace_id, :target_workspace_id, :group_mappings, :id

  # TODO: need to move redis base in phase 2
  MAX_GROUP_MAPPINGS = 1000.freeze

  validates :source_workspace_id, data_type: {rules: Integer, allow_nil: false}
  validates :target_workspace_id, data_type: {rules: Integer, allow_nil: false}
  validates :group_mappings, data_type: {rules: Array, allow_nil: false}, custom_length: {maximum: MAX_GROUP_MAPPINGS, element_type: 'group_mappings', message: :array_too_long}, array: {data_type: {rules: Hash}}
  validate :validate_workspace_ids, if: -> { source_workspace_id.present? && target_workspace_id.present? }
  validate :validate_group_mappings_presence

  private

  def validate_group_mappings_presence
    group_mappings.each_with_index do |mapping, index|
      if mapping['source_group_id'].blank?
        errors.add(:group_mappings, "source_group_id can't be blank (item #{index + 1})")
      end

      if mapping['target_group_id'].blank?
        errors.add(:group_mappings, "target_group_id can't be blank (item #{index + 1})")
      end
    end
  end

  def validate_workspace_ids
    if id.present?
      data_migration_mapping = DataMigrationMapping.find_by(id: id)
      has_same_source_target_ws = data_migration_mapping&.source_workspace_id == source_workspace_id && data_migration_mapping&.target_workspace_id == target_workspace_id
      errors.add(:workspace_id, 'source_workspace_id and target_workspace_id cannot be updated once created') unless has_same_source_target_ws
    end
    errors.add(:workspace_id, 'source_workspace_id and target_workspace_id are same') if source_workspace_id == target_workspace_id
  end
end