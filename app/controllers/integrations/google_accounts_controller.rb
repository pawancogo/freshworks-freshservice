class Integrations::GoogleAccountsController < Admin::AdminController
  include Integrations::GoogleContactsUtil

  before_action :update_params, only: [:edit, :update]

  def edit
    Rails.logger.debug "Integrations::GoogleAccountsController.edit #{params.inspect}"
    @google_account = Integrations::GoogleAccount.where(["id=? and account_id=?", params[:id], current_account]).first
    if(@google_account.blank?)
      flash[:error] = t('integrations.google_contacts.account_not_configured').html_safe
      redirect_to edit_integrations_installed_application_path(params[:iapp_id])
    else
      @google_groups = @google_account.fetch_all_google_groups(true)
      @omniauth_origin = "edit_app"
    end
  end

  def update
    Rails.logger.debug "Integrations::GoogleAccountController.update #{params.inspect}"
    begin
      params[:enable_integration] = "true"
      goog_acc = handle_contacts_import(params, nil, use_oauth2=true)
      unless goog_acc.blank?
        flash[:notice] = "#{t('integrations.google_contacts.update_action.success')} #{flash[:notice].blank? ? "" : t('integrations.google_contacts.update_action.also') + flash[:notice]}"
      end
    rescue => err
      Rails.logger.error("Error during update. \n#{err.message}\n#{err.backtrace.join("\n")}")
      flash[:error] = t('integrations.google_contacts.update_action.error')
    end
    if params[:iapp_id].blank?
      redirect_to :controller=> 'applications', :action => 'index'
    else
      redirect_to edit_integrations_installed_application_path(params[:iapp_id]) 
    end
  end

  def delete
    Rails.logger.debug "Integrations::GoogleAccountsController.delete #{params.inspect}"
    begin
      Integrations::GoogleAccount.destroy(params[:id].to_i)
      flash[:notice] = t('integrations.google_contacts.delete_action.success')
    rescue => err
        Rails.logger.error("Error during delete. \n#{err.message}\n#{err.backtrace.join("\n")}")
      flash[:error] = t('integrations.google_contacts.delete_action.error')
    end
    redirect_to edit_integrations_installed_application_path(params[:iapp_id])
  end

  private
    def handle_contacts_import(params, goog_acc=nil, use_oauth2=nil)
      goog_acc = Integrations::GoogleAccount.find_or_create(params, current_account) if goog_acc.blank?
      Rails.logger.debug "handle_contacts_import #{goog_acc.inspect}"
      if goog_acc.blank?
        Rails.logger.error "ERROR:: Google account not configured properly for importing."
        flash[:error] = t("integrations.google_contacts.internal_error")
      else
        begin
          add_group(params, goog_acc, use_oauth2) # In case the group name passed does not have an id, add it first.
          # Save the google account before starting the importer.  So that importer will assume the google account as primary/synced google account.
          if !params[:enable_integration].blank? and (params[:enable_integration] == "true" || params[:enable_integration] == "1")
            enable_integration(goog_acc)
          end
          schedule_import_contacts(params, goog_acc) if goog_acc.import_groups.present?
          return goog_acc
        rescue Exception => e
          Rails.logger.error "Problem in importing google contacts for #{goog_acc.inspect}. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
          flash[:error] = t("integrations.google_contacts.import_problem")
        end
      end
      return nil
    end

    def add_group(params, goog_acc, use_oauth2=nil)
      g_id = params[:integrations_google_account][:sync_group_id]
      g_name = params[:integrations_google_account][:sync_group_name]
      if g_id.blank?
        g_id = goog_acc.create_google_group(g_name, use_oauth2)
        if g_id.nil?
          Rails.logger.info 'Contact group creation failed'
          raise Exception
        end
        goog_acc.sync_group_id = g_id
      end
      g_id
    end

    def schedule_import_contacts(params, goog_acc)
      goog_acc.access_token = nil # Removing. Because some case accesstoken reponse happens to be very big and makes its hard to fit within delayed_jobs column size.
      # Now start the importing.
      goog_acc.account = nil
      goog_acc.account_id = current_account.id  # This is needed because sometimes the to_yaml of account object (called by send_later for serializing into DB) fails due to some anonymous variables populated in the current_account object.  Also in a way this is little efficient for to_yaml.
      user_email = current_user.email
      SidekiqWorker.enqueue(Integrations::GoogleContactImport, {
        google_account_id: goog_acc.id,
        sync_type: SyncType::IMPORT_EXPORT,
        send_email: true,
        email: user_email,
        domain: current_account.full_domain,
        group_ids: params['integrations_google_account']['import_groups']
      })
      flash[:notice] = t("integrations.google_contacts.import_later_success", email: user_email)
    end

    def update_params
      unless params["integrations_google_account"].blank?
        if params["integrations_google_account"]["overwrite_existing_user"].blank?
          params["integrations_google_account"]["overwrite_existing_user"] = false
        end
      end
    end

    def allowed_permit_action?
      [:update].include?(action_name.to_sym)
    end

    def permit_cname
      :integrations_google_account
    end

    def accessible_permit_keys
      [:overwrite_existing_user, :sync_group_id, :sync_group_name, :name, :email, :token, :secret, :sync_token, :installed_application_id, :sync_tag, import_groups: []]
    end
end
