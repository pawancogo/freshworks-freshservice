class Support::PreviewController < SupportController
  
  before_action :check_privilege
  before_action :preview_url, only: :index
  include Redis::RedisKeys
  include Redis::PortalRedis

  layout nil

  def index
    handle_try_it_out
  end

  private

    def handle_try_it_out
      return unless params[:try_it_out].eql?('true')
      Portal::Version::TryItOut::CookieService.new(cookies: cookies, portal: current_portal).set_cookie
    end

  	def preview_url
      return v2_preview_url if current_account.support_v2_enabled?
    	preview_key = PREVIEW_URL % { :account_id => current_account.id, 
      :user_id => User.current.id, :portal_id => current_portal.id}
      @preview_url = get_portal_redis_key(preview_key) || support_home_url      
  	end

  def v2_preview_url
    @preview = true
    @preview_url = v2_preview_path
  end

  def v2_preview_path
    return preview_url_from_page_label if params[:page]
    params[:preview_url].to_s.starts_with?('/support') ? "#{params[:preview_url]}?preview=true" : support_v2_home_path
  end

  def preview_url_from_page_label
    Portal::PreviewRedirect.new(page_label: params[:page]).call
  end
end
