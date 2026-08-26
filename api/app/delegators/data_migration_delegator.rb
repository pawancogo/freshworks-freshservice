# frozen_string_literal: true
class DataMigrationDelegator < BaseDelegator
  validate :target_ws_exist, if: -> { self[:target_workspace_id].present? }
  validate :validate_fields_deletion, if: -> { self[:module].present? && self[:filter].present? }

  private

  def target_ws_exist
    exist = Account.current.workspaces.find_by(display_id: self[:target_workspace_id])&.state == Workspace::WORKSPACE_STATE[:archived]
    errors.add(:target_workspace_id, 'Target Workspace does not exist. Review the condition.') if exist
  end

  def validate_fields_deletion
    return unless self[:module].eql?('ticket')
    total_fields = Account.current.all_ticket_custom_fields.pluck(:name)
    custom_field_names = self[:filter].select { |param| param[:type] == 'custom_field' }.map { |param| param[:condition] }
    result = custom_field_names.select { |field| !total_fields.include?("#{field}_#{Account.current.id}") }
    errors.add(:base, {error: 'One or more fields have been deleted. Review the condition.', fields_deleted: result.uniq}.to_json) if result.size > 0
  end
end
