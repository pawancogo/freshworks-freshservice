class Admin::EmailCommandsSettingsController < Admin::AdminController
  include StrongParams::AccountAdditionalSettings

  def index
    @email_commands_setting = current_account.account_additional_settings_from_cache

    @email_content_commands = '"status":"pending", "priority":"medium", "agent":"John Robert"'
    
    delimeter = @email_commands_setting.email_cmds_delimeter

    @email_content_custom_commands = ""
    @email_content_custom_commands += "action: note <br>" unless current_account.esm_cloud_type?

    Workspace.current.active_ticket_fields.all_custom_fields.each do |field|
      @email_content_custom_commands += "#{field.label}: [Custom Field Value] <br>" unless field.field_type == "nested_field"
    end

    
    content_prefix = "Hi,\n\n";
    content_suffix = "\n\nYour issue is resolved now.\n\nThanks,\nAgent Name.\n"; 
    @content = "#{content_prefix}#{delimeter} #{@email_content_commands} #{delimeter}#{content_suffix}"

    respond_to do |format|
      format.html # index.html.erb
      format.xml  { render :json => @email_commands_setting }
    end
  end

  def update
    @email_commands_setting = current_account.account_additional_settings_from_cache

    if @email_commands_setting.update(params[:account_additional_settings])     
      flash[:notice] = I18n.t('email_commands_update_success')    
    else
      flash[:notice] = I18n.t('email_commands_update_failed')+(@email_commands_setting.errors.messages[:email_cmds_delimeter].first || "")
    end
    redirect_back_or_default :action => 'index'
  end

end
