class BannerController < ApiApplicationController
  include Itil::Banner
  include DefaultLocaleConcern
  def index
    banner = list_banners
    data = {}
    if !!banner
      data[:listBanners] = banner[0]
      data[:index] = banner[1]
    end
    @json_response = Itil::BannerBlueprint.render(data, view: :banner)
    render "/json_response"
  end

  # over-ridden check_privilege to restrict consuming day_pass for occasional agent, when redirect from support portal
  def check_privilege
    if api_current_user.nil? || (api_current_user.customer? && !api_current_user.requester_with_pm_access?) || !allowed_to_access?
      access_denied
      return false
    elsif verify_password_expired?
      render_request_error :password_expired, 403
      return false
    end
    true
  end
end
