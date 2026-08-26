# encoding: utf-8
module Mobile::MobileHelperMethods
  
  include Helpdesk::TicketsHelper

  USER_AGENT = "HTTP_USER_AGENT"

  DOMAINS =  [ :localhost, :"192.168.1.28", :"siva.freshbugs.com", :"freshvikram.freshbugs.com", :"m.freshbugs.com" ]
  
  def self.included(base)
    base.send :helper_method, :set_native_mobile, :is_native_mobile?, :server_side_authentication_enabled_for_mobile?
  end

  private

    def is_native_mobile?
       return @is_native_mobile if defined?(@is_native_mobile)
       user_agent = request.env[USER_AGENT]
       @is_native_mobile = user_agent && Mobile::Constants::INDEXED_SUPPORTED_MOBILE_AGENTS.any? do |pattern|
         user_agent.include?(pattern)
      end
    end

    def native_mobile_login_v3?
      is_native_mobile? && request.headers['Mobile-Login-V3'] == "true"
    end

    def server_side_authentication_enabled_for_mobile?
      !is_native_mobile? || native_mobile_login_v3?
    end

    def is_hybrid?
      defined?(@is_hybrid) ? @is_hybrid : @is_hybrid = request.env[USER_AGENT] && request.env[USER_AGENT][/#{AppConfig['app_name']}_Hybrid_Web/].present?  
    end
    
    def decode_mobile_auth_token(token, secret)
      JWT.decode(token, secret, true)
    end

    def set_native_mobile
      if is_native_mobile?
        params[:format] = "nmobile"
        request.format = 'nmobile'
      end
    end

    def require_user_login
     render :json => { :status_code=>302, :Location=>login_url }, :status => 302 unless current_user
    end
end
