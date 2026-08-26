class Admin::AccountAdditionalSettingsController < Admin::AdminController
  include StrongParams::AccountAdditionalSettings
  before_action :validate_font, only: :update_font

  ADMIN_FONT_FAMILY = ['-apple-system,BlinkMacSystemFont,Segoe UI,Roboto,Helvetica Neue,Arial,sans-serif', 'Helvetica Neue, Helvetica, Arial, sans-serif', 'arial, helvetica, sans-serif', 'times new roman, serif', 'arial black, sans-serif', 'arial narrow, sans-serif', 'courier new, monospace', 'garamond, serif', 'georgia, serif', 'tahoma, arial, sans-serif', 'trebuchet ms, arial, sans-serif', 'verdana, arial, sans-serif']

  def update
    account_additional_settings = current_account.account_additional_settings_from_cache
    if params[:workspace] && params[:workspace].key?(:bcc_email)
      data = {bcc_email: params[:workspace][:bcc_email]}
      status = Workspace.current.update(preferences: (Workspace.current.preferences || {}).merge(data))
    else
      status = account_additional_settings.update(params[:account_additional_settings])
    end
    if status
      flash[:notice] = I18n.t('bcc_email_updated_success_msg')    
    else
      flash[:notice] = I18n.t('bcc_email_updated_failure_msg')
    end

    redirect_back_or_default resource_locator('admin_email_configs', :index)
  end

  def assign_bcc_email
    @additional_settings = Workspace.current
    render :partial => "bcc_email"
  end

  def update_font
    unless params["font-family"].blank?
      @account_additional_settings = current_account.account_additional_settings_from_cache
      @account_additional_settings.font_settings = {"font-family" => params["font-family"]}
    end
    
    respond_to do |format|
      format.html
      format.js { 
        render :update do |page|
          page.replace "font_setting_partial", :partial => '/itil/email_notifications/fontsettings'
        end
      }
    end
  end

  def toggle_analytics
    current_account.toggle_analytics_disabled!
    disable_sb_account_analytics if current_account.has_sandbox?
    flash[:notice] = t('accounts.show.analytic_change_success')
    redirect_to accounts_url
  end

  def save_account_info
    res = current_account.update(save_account_params)
    render json: {status: res}
  end

  def demo_email
    SubscriptionNotifier.send_with_sidekiq(:demo_email, current_account, current_user)
    render json: {status: current_account.enable_demo_request!}
  end

  protected
  def save_account_params
    params.require(:account).permit(main_portal_attributes: [:id, :name], 
                              account_configuration_attributes: [:id, 
                              contact_info: [:last_name, :email, :first_name, :phone, :notification_emails]])
  end

  private
  def disable_sb_account_analytics
    Sharding.select_sandbox_shard do
      sb_account = Account.fetch_by_id(current_account.sandbox_account_id).make_current
      sb_account.toggle_analytics_disabled!
    end
    current_account.make_current
  end

  def validate_font
    params["font-family"] = Helpdesk::HtmlSanitizer.plain(params["font-family"])
    return if ADMIN_FONT_FAMILY.include?(params['font-family'])
    flash[:error] = 'Unable to update font settings. Please try again later.'
    respond_to do |format|
      format.html
      format.js do
        render :update do |page|
          page.redirect_to '/itil/email_notifications'
        end
      end
    end
  end
      
end
