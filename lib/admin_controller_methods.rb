# This module, included by all controllers in the admin namespace,
# overrides AuthenticatedSystem methods to use browser-based
# authentication rather using a login form.
module AdminControllerMethods
  extend ActiveSupport::Concern

  included do
    skip_before_action :check_privilege, :set_time_zone, :set_current_account, :set_locale,
                     :check_account_state, :check_account_restriction, :ensure_proper_protocol,
                     :check_day_pass_usage, :check_session, :redirect_to_workspace_selection, raise: false
    skip_around_action :select_shard, raise: false

    layout "subscription_admin"
    before_action :set_time_zone, :check_admin_user_privilege
  end
  
  protected

    def check_root_user?
       if !(current_user and current_user.root_user?)
        flash[:notice] = "You dont have access to view this page"
          redirect_to(admin_subscription_login_path)
      end
      true    
    end
  
   def access_denied
     request_http_basic_authentication 'Admin Area'
   end
    
    def set_time_zone
      Time.zone = 'Pacific Time (US & Canada)'
    end

    # AdminControllerMethods is included in infra_alerts_processor gem, as it provides an
    # endpoint that is mounted into our application for which above skip actions should
    # be applied. As this module provides two before actions, implementing check_admin_user_privilege
    # also here like a dummy, which is overridden in all controllers that include this module
    # in itildesk, so that the gem need not implement this method which is specific to
    # itildesk.
    def check_admin_user_privilege
    end
    
    def cumilative_count(&block)
      count = 0
      Sharding.run_on_all_replicas(&block).each { |result| count += result }
      count
    end

    def merge_array_of_hashes(arr)
      arr.inject{|date, el| date.merge( el ){|k, old_v, new_v| old_v + new_v}}
    end

    # Since the default, catch-all routes at the bottom of routes.rb
    # allow the admin controllers to be accessed via any subdomain,
    # this before_filter prevents that kind of access, rendering
    # (by default) a 404.
    def check_admin_subdomain
      raise ActionController::RoutingError, "Not Found" unless admin_subdomain?
    end

    def current_user
      return @current_user if defined?(@current_user)
      if @admin_user_data
        @current_user = AdminUser.find_by(email: @admin_user_data[:email])
      else
        @current_user_session = AdminSession.find
        @current_user = @current_user_session.record if @current_user_session
      end
      @current_user
    end

    def current_user_session
      return @current_user_session if defined?(@current_user_session)
      activate_auth
      @current_user_session = AdminSession.find
      @current_user = @current_user_session.record if @current_user_session

      @current_user_session
    end

    def activate_auth
      Authlogic::Session::Base.controller = Authlogic::ControllerAdapters::RailsAdapter.new(self) unless Authlogic::Session::Base.controller
    end

    def last_request_update_allowed?
      false
    end

    def check_user_previlege(role)
      if !(current_user and current_user.has_role?(role))
        flash[:notice] = "You dont have access to view this page"
        redirect_to(admin_subscription_login_path)
      end
    end
    
    def current_pod
      PodConfig['CURRENT_POD']
    end

    def check_partner_role email_id
      (AdminUser.find_by(email: email_id).role == AdminUser::ADMIN_ROLES_KEYS_BY_NAME["Partner"])
    end

    def is_partner_user?
      admin_sub_domain? && ((current_user &&  check_partner_role(current_user.email)) || (params["admin_session"] && check_partner_role(params["admin_session"]["email"])))
    end

    def partner_domain
      AppConfig[:partner_import_subdomain]
    end

    def admin_domain
      AppConfig[:admin_subdomain]
    end

    def admin_sub_domain?
      request.subdomains.first == admin_domain
    end
    
    def partner_sub_domain?
      request.subdomains.first == partner_domain
    end
end