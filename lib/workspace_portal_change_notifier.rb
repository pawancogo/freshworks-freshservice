# frozen_string_literal: true

class WorkspacePortalChangeNotifier
  include SecurityNotification
  def initialize(setting_type_id:, workspace_id:)
    @setting_type_id = setting_type_id
    @workspace_id = workspace_id
  end

  def notify_email
    return unless portal_setting?
    return unless msp_client?
    # TODO: subject should be moved to helper to make it generic
    subject = 'mailer_notifier.security_notification.msp_portal_changed_subject'
    notify_admins(Account.current.workspaces_from_cache_by_display_ids[workspace_id.to_i].portal, subject, 'msp_client_portal_changed', [], { to_emails: Account.current.account_configuration.contact_info[:notification_emails] })
  end

  private

  attr_reader :setting_type_id, :workspace_id

  def portal_setting?
    setting_type_id == WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal]
  end

  def msp_client?
    workspace_id == Client::MSP_CLIENT_DISPLAY_ID
  end
end
