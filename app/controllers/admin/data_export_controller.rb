class Admin::DataExportController < Admin::AdminController
  include SecurityNotification
  include Export::Util
  
  before_action :check_export_status, only: :export
  before_action :require_user, only: [:download]
  before_action :load_data_export_item, only: [:download_report, :download]
  skip_before_action :check_privilege, :verify_authenticity_token, only: :download_report
  skip_before_action :check_privilege, :set_current_workspace, :check_user_workspace, only: [:download]
  after_action :notify_admin_and_leader, only: [:download], if: -> { current_account.secret_groups_enabled? && current_account.groups_from_cache.any? { |group| group.restricted? } }

  def check_export_status
    @data_export = current_account.data_exports.data_backup[0]
    @archived_data_export = current_account.data_exports.archived_data_backup[0] if current_account.archived_ticket_export? && current_account.ticket_archival?
    if data_export_completed? && archived_export_completed?
      @data_export&.destroy
      @archived_data_export&.destroy
    elsif cleared_terminated_export?
      Rails.logger.info "Terminated export removed and new account export will be triggered for account - #{current_account.id}"
    else
      flash[:info] = t("export_data_running")
      return redirect_to(account_url)
    end
    @data_export = current_account.data_exports.new(
                                                    :user_id => current_user.try(:id),
                                                    :source => DataExport::EXPORT_TYPE[:backup]
                                                    )
    @data_export.save
  end

  def cleared_terminated_export?
    (@data_export.present? && @data_export.terminated? && @data_export.destroy) rescue false
  end

  def data_export_completed?
    return true if @data_export.nil?
    @data_export.completed?
  end

  def archived_export_completed?
    return true if @archived_data_export.nil?
    @archived_data_export.completed?
  end

  def index
  end

  def export
    args = {
      domain: current_account.full_domain,
      email: current_user.email,
      export_id: @data_export.id
    }
    remove_hash_values # removing previous hash values (account_users_key, account_tickets_key & export_status_keys) from prev export if present
    remove_archived_hash_values if current_account.archived_ticket_export?
    clean_up_s3_folders
    Account.current.workspaces_from_cache.each do |workspace|
      args[:workspace_id] = workspace.display_id
      SidekiqWorker.enqueue(Export::ExportData, args)
    end
    flash[:info] = t("export_data_successfull")
    redirect_to account_url #admin_data_export_index_url
  end

  def download
    attachment = @item.attachment
    file_url = helpdesk_attachment_path(attachment)
    redirect_to file_url  
  end

  def download_report
    params[:email] = "others"
    attachment = @item.attachment
    file_url = helpdesk_attachment_path(attachment)
    file_url = file_url+"?email=others"
    redirect_to file_url  
  end

  protected

    def load_data_export_item
      @item = current_account.data_exports.where('source = ? and token = ?',params[:source],params[:token]).first
      if @item.nil?
        flash[:notice] = t("export_file_not_available")
        redirect_to support_home_url
      end
    end

  private

  def notify_admin_and_leader
    return unless @item.source == DataExport::EXPORT_TYPE[:backup]
    subject = "mailer_notifier.security_notification.data_export.subject"
    account_admins_emails = current_account.roles.account_admin_role.users.map(&:email)
    account_admins_and_leaders = current_account.group_leaders_email_id | account_admins_emails
    notify_admins(current_user, subject, 'account_export', [], to_emails: account_admins_and_leaders )
  end
end