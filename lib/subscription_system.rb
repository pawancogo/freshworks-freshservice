module SubscriptionSystem

  # Set up some stuff for ApplicationController
  def self.included(base)
    # base.send :before_action, :login_required
    #:admin?
    base.send :helper_method, :current_account, :admin_subdomain?, :feature?,
        :allowed_in_portal?, :current_portal, :main_portal?
  end
  
  def requires_feature(f, json=false)
	return if feature?(f)
	render (json || is_native_mobile?) ? { json: { requires_feature: false } } : { template: "/errors/non_covered_feature", locals: {feature: f} }
  end
  
  def check_portal_scope(f)
    require_user unless allowed_in_portal?(f)
  end

  def check_agent_access
    access_denied if current_user.nil? || !current_user.agent?
  end

  protected
  
    def current_account
      @current_account ||= retrieve_current_account
    end
    
    def current_portal
      current_account
      @current_portal
    end
    
    def main_portal?
      current_portal.main_portal
    end
    
    # def admin?
    #   logged_in? && current_user.admin?
    #end
    
    def admin_subdomain?
      request.subdomains.first == AppConfig[:admin_subdomain]
    end
    
    def feature?(f)
      current_account.features_included? f
    end
    
    def allowed_in_portal?(f)
      (logged_in? || current_account.portal_config?(f))
    end

  private
    def retrieve_current_account
      @current_portal = Portal.fetch_by_url request_host 
      @current_portal.make_current if @current_portal
      return @current_portal.account if @current_portal
      
      account = Account.fetch_by_full_domain(request_host) || 
                  (Rails.env.development? ? Account.first : nil)
      (raise ActiveRecord::RecordNotFound and return) unless account
      
      @current_portal = account.main_portal_from_cache
      @current_portal.make_current if BaseRedis.key_exists?(Redis::RedisKeys::SET_CURRENT_PORTAL)
      account
    end

end
