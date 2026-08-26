class Support::HomeController < SupportController

  before_action :set_custom_flash_message

  def index
    flash.keep(:notice)

    if params[:login_error] || params[:logged_out]
      flash[:notice] = I18n.t(:'flash.general.logged_out') if params[:logged_out] && !flash[:notice]
      set_portal_page :portal_home
      return
    end
    redirect_to support_login_path and return unless allowed_in_portal?(:open_solutions) || allowed_in_portal?(:signup_link) || allowed_in_portal?(:anonymous_tickets)

    # Adding a redirect_to_login for product portals if it is not having any top level solution or folder category
    if !current_portal.main_portal && current_portal.solution_categories.blank?
      if current_user
        redirect_to support_tickets_path and return
      elsif !allowed_in_portal?(:signup_link)
        redirect_to support_login_path and return
      end
    end

    set_portal_page :portal_home
  end

  def day_pass
    respond_to do |format|
      format.json do
        day_pass_granted = grant_day_pass_for_portal(true, true)
        render json: { success: day_pass_granted }, status: day_pass_granted ? :ok : :forbidden
      end
      format.html { redirect_to Ember::PathConstants::DASHBOARD_PATH }
    end
  end

  private

  def set_custom_flash_message
    flash[:notice] = session.delete(:flash_message) if session[:flash_message]
  end
end
