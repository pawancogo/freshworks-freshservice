# frozen_string_literal: true

class DisplayAlertManagementFeature < Features::Feature
  after_create :create_alert_management_feature
  after_create :sync_all_workspaces, if: :sync?
  after_create :create_workflow_account, if: :sync?
  after_destroy :remove_alert_management_feature

  def trigger_post_signup_callbacks
    create_alert_management_feature
  end

  private

  def create_alert_management_feature
    account.add_feature(:alert_management) if ams_config_exist?
  end

  def remove_alert_management_feature
    account.remove_feature(:alert_management) if account.features_included?(:alert_management)
  end

  def sync_all_workspaces
    Ams::WorkspaceWorker.enqueue({ action: 'sync', account_id: account.id })
  end

  def ams_config_exist?
    Ams.account_config.present?
  end

  def create_workflow_account
    WorkflowService::AccountCreator.enqueue
  end

  def sync?
    !account.new_signup? && !account.im_sandbox?
  end
end
