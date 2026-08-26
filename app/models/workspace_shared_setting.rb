# frozen_string_literal: true

class WorkspaceSharedSetting < ApplicationRecord
  self.table_name = 'workspace_shared_settings'
  self.primary_key = :id

  belongs_to_account
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
  belongs_to :setting, polymorphic: true, foreign_type: :setting_type_id

  after_commit_for_account :notify_workspace_portal_mapping_changed_to_admins, mode: :msp, if: -> { !Account.current.new_signup? && Account.current.mee_multiple_portals_erm? && previous_changes.key?(:setting_id) }
  after_commit_for_account :logout_user_sessions, on: [:create, :destroy], mode: :msp

  handle_record_not_unique({index: 'index_ws_shared_stg_on_acc_id_ws_id_stg_type_stg_id', message: { settings: :already_present }})

  SETTING_TYPE_MAP = {
    1 => Helpdesk::SlaPolicy,
    2 => Portal
  }.freeze

  private_constant :SETTING_TYPE_MAP

  SETTING_MODEL_MAP = SETTING_TYPE_MAP.invert.freeze

  def setting_type
    SETTING_TYPE_MAP[setting_type_id]
  end

  # Override the `setting` association to handle `setting_type_id`
  def setting
    setting_type&.find_by(id: setting_id)
  end

  def logout_user_sessions
    SidekiqWorker.enqueue(LogoutUsersWorker, { workspace_display_ids: [workspace_id], event_type: Client::EVENT_TYPE[:portal_mapping_updated] })
  end

  private

  def notify_workspace_portal_mapping_changed_to_admins
    WorkspacePortalChangeNotifier.new(setting_type_id: setting_type_id, workspace_id: workspace_id).notify_email
  end
end
