# frozen_string_literal: true

class Support::V2::HomeController < Support::V2::BaseController
  skip_before_action :require_login

  def index
    # To change to support v2 login after login v2
    if params[:login_error] || (params[:logged_out] && !can_skip_logout_param?)
      flash[:notice] = I18n.t(:'flash.general.logged_out') if params[:logged_out] && !flash[:notice]
      render_response and return
    end
    redirect_to support_login_path and return if Support::PortalFeatures.portal_restricted_for_non_logged_in?

    render_response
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

  def can_skip_logout_param?
    BaseRedis.get_key(Itil::RedisKeys::SKIP_LOGOUT_PARAM % { account_id: Account.current.id }).to_s.to_bool
  end
end
