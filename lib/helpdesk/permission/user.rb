module Helpdesk::Permission
	module User
	 
    include Helpdesk::Permission::Util
    include Portal::PortalUrl

    def has_login_permission?(email, account = Account.current )
      valid_permissible_user?(email, account)
    end

    def has_signup_permission?(email, account = Account.current )
      valid_permissible_domain?(email, account)
    end
    alias_method :has_valid_domain?, :has_signup_permission?

    def redirect_on_signup_permission_fail(account, portal_id = 0)
      handle_signup_redirect(account, portal_id, signup_access_denied_message)
    end

    private
      def login_access_denied_message
        domain_access_denied_message t("flash.login.login_permission_denied")
      end

      def signup_access_denied_message
        domain_access_denied_message t("flash.login.signup_permission_denied")
      end

      def domain_access_denied_message permission_denied
        return "<div align= 'right'> #{permission_denied}. #{t('flash.login.contact_administrator')} </div>" if Account.current.support_v2_enabled?
        "<div align= 'center'> #{permission_denied}. <br> #{t("flash.login.contact_administrator")} </div>"
      end

      def handle_signup_redirect(account, portal_id = 0, message = signup_access_denied_message)
        redirect_url = redirect_portal_url(account, portal_id) + support_login_path
        redirect_to redirect_url, notice: message
      end

      def redirect_portal_url account, portal_id = 0   
        portal_url_from_id portal_id, account
      end
      
	end
end