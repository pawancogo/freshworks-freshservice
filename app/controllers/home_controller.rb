class HomeController < ApplicationController
  skip_before_action :check_privilege, :verify_authenticity_token
  before_action { @hash_of_additional_params = { format: "html" } }
  before_action :set_content_scope
  
  def index
    # redirect_to MOBILE_URL and return if (current_user && mobile?)
    redirect_to helpdesk_formatted_dashboard_path and return if current_user && privilege?(:helpdesk_actions) && !current_user.occassional_agent_without_daypass?
    flash.keep(:notice)
    redirect_url = post_logout_redirect_url
    redirect_to redirect_url and return if redirect_url.present?
    redirect_to support_home_path and return

    # @categories = current_portal.solution_categories.customer_categories if allowed_in_portal?(:open_solutions)
    # if allowed_in_portal?(:open_solutions)
    #   @categories = main_portal? ? current_portal.solution_categories.customer_categories : current_portal.solution_categories
    # end

    # if params[:format] == "mob"
    #   @user_session = current_account.user_sessions.new
    #   redirect_to login_path
    # end
    
  end
 
  protected
  
    def set_content_scope
      @content_scope = 'portal_'
    end

  def post_logout_redirect_url
    if current_portal.check_post_logout_redirect_flag && params[:post_logout_redirect_uri]
      host = URI.parse(params[:post_logout_redirect_uri].to_s).host
      return params[:post_logout_redirect_uri] if host && Account.current.portals.find_by(portal_url: host).present? || Account.current.full_domain == host
    end
  end
end
