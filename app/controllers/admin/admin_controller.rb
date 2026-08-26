class Admin::AdminController < ApplicationController
  # 1. I have not added any authorization for this controller
  # => i dont think it is being used anywhere
  include Demo::RestrictActions
  include Itil::RouteHelper
  include EsmAuthorization

  before_action :set_selected_tab, :set_current_workspace, :check_user_workspace

  protected
    
    def set_selected_tab
        @selected_tab = :admin
    end

    def check_sb_account
      access_denied if current_account.is_sandbox?
    end

    def validate_user_email_status
      return true if current_user.valid_for_admin_config_updates?

      flash[:error] = t("flash.general.unverified_user")
      respond_to do |format|
        format.html do
          redirect_back(fallback_location: root_path)
        end
        format.json do
          render json: { success: false, msg: error_msg } and return
        end
        format.js
      end
    end

  private

    def allowed_to_access?
      set_current_workspace
      return access_denied if @current_workspace.nil?
      esm_allowed?
    end
end
