class Itil::ProbeSettingsController < ApplicationController
	include GlobalOnlyModuleValidationConcern
	include Helpdesk::ToggleEmailNotification

  DEACTIVATE_USER_SYNC_FEATURES = %w(ad_user_delete_sync ad_user_disable_sync)

  	before_action :set_current_workspace, :check_user_workspace
	include ProbeAdUserSyncParentFeatureConcern
	before_action :set_selected_tab

	#not rendering anything while trying to add or delete blacklisted s/w for SAM enabled account for which the section is hidden in UI

	def index
		@auto_update_enabled = current_account.features_included?(:discovery_auto_assignment)
		load_admins
	end

	def add_admin_user
		ad_user = current_account.ad_users.joins(:itil_domain).readonly(false)
			.where(["itil_domains.name = ? AND itil_ad_users.login_name = ?",params[:domain_name],params[:login_name]]).first
		if ad_user
			(@user = ad_user).update(:admin => true)
		else
			# the same set code will be in the create_user.rb file also.
			domain = current_account.domains.find_or_create_by(name: params[:domain_name])
			user_hash = {
				:user =>	{ 
					:name => params[:login_name],
					:ad_user_attributes => { 
						:domain_id => domain.id,
						:login_name => params[:login_name],
						:admin => true 
						}  
					}	
				}
			user_hash[:user][:deleted] = true
			UserCreateService.new({user_params: user_hash[:user]}).call
		end
		load_admins
		render partial: 'admin_ad_users'
	end

	def delete_admin_user
		current_account.ad_users.find_by(id: params[:id]).try(:update, :admin => false)
		head :ok
	end

	def toggle_discovery_auto_update
		current_account.features_included?(:discovery_auto_assignment) ? current_account.features.discovery_auto_assignment.destroy : current_account.features.discovery_auto_assignment.create
		head :ok
	end

  def user_sync_settings
    @deleted_users_sync = current_account.features_included?(:ad_user_delete_sync)
    @disabled_users_sync = current_account.features_included?(:ad_user_disable_sync)
  end

  # toggle_ad_user_delete_sync, toggle_ad_user_disable_sync
  DEACTIVATE_USER_SYNC_FEATURES.each do |feature_name|
    define_method :"toggle_#{feature_name}" do
      feature_name = feature_name.to_sym
      current_account.features_included?(feature_name) ? current_account.remove_feature(feature_name) : current_account.add_feature(feature_name)
      head :ok
    end
  end

	private

		def set_selected_tab
			@selected_tab = :admin
		end

		def load_admins
			@admin_ad_users = current_account.ad_users.where(admin: true).includes(:itil_domain)
		end

end