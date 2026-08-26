class DataMigrationMapping < ActiveRecord::Base
  belongs_to_account
  belongs_to :source_workspace, class_name: 'Workspace', primary_key: :display_id, foreign_key: :source_workspace_id
  belongs_to :target_workspace, class_name: 'Workspace', primary_key: :display_id, foreign_key: :target_workspace_id

  scope :un_archieved_workspace, -> { joins(:target_workspace).where.not(workspaces: { state: Workspace::WORKSPACE_STATE[:archived]}) }

  serialize :group_mappings, JSON

  enum status: {visible: 0, used: 1}

  default_scope { where(status: :visible) }

  def backup
    copied_record = deep_dup
    copied_record.status = :used
    copied_record.save!
    copied_record
  end
end