class DataMigrationMappingDelegator < BaseDelegator
  validate :validate_source_workspace, if: -> { self[:source_workspace_id].present? }
  validate :validate_target_workspace, if: -> { self[:target_workspace_id].present? }
  validate :validate_group_mappings, unless: -> { errors.include?(:workspace) }

  def initialize(params)
    super(params)
  end

  private

  def validate_source_workspace
    @source_workspace = validate_workspace(self[:source_workspace_id])
  end

  def validate_target_workspace
    @target_workspace = validate_workspace(self[:target_workspace_id])
  end

  def validate_workspace(workspace_id)
    workspace = Account.current.workspaces.visible.find_by(display_id: workspace_id)
    errors.add(:workspace, message: :workspace_not_present, workspace_id: workspace_id) if workspace.nil?
    workspace
  end

  def validate_group_mappings
    source_group_ids = self[:group_mappings].pluck(:source_group_id)
    target_group_ids = self[:group_mappings].pluck(:target_group_id)
    group_validations(@source_workspace, source_group_ids) if source_group_ids.present?
    group_validations(@target_workspace, target_group_ids) if target_group_ids.present?
  end

  def group_validations(workspace, group_ids)
    invalid_groups = group_ids - workspace.groups.where(id: group_ids).ids
    errors.add(:groups, :invalid_group_id, invalid_group_ids: invalid_groups.join(', ')) if invalid_groups.present?
  end
end