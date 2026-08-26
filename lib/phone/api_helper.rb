module Phone
  module ApiHelper

  include Freshcaller::Auth

  private

    def create_user_api
      account_api.create_user(name: params[:name], email: params[:email], role: 'agent')
    end


    def build_link_params
        Freshcaller::Account.new(name: current_account.name,
                               full_domain: "#{params[:domain]}.#{FreshcallerConfig['base_domain']}",
                               current_user: Freshcaller::User.new(email: params[:email],
                                                                   name: system_user.name,
                                                                   access_token: system_user.single_access_token,
                                                                   password: params[:password]),
                               account_app: account_app_api)
      end

      def build_signup_params
        Freshcaller::Account.new(name: current_account.name,
                               current_user: Freshcaller::User.new(email: current_user.email, name: system_user.name,
                                                                   access_token: system_user.single_access_token),
                               account_app: account_app_api,
                               organisation_domain: (current_account.freshid_org_v2_enabled? || current_account.freshid_v2_sso_migration?) ? current_account.organisation&.domain : nil)
      end

      def account_app_api
        Freshcaller::AccountApp.new(name: current_account.name,
                                            domain: "https://#{current_account.full_domain}",
                                            client_ip: request.ip)
      end

      def fetch_licence_count
      account_api.fetch_subscription
      end

      def account_api
        Freshcaller::Account.new({full_domain: freshcaller_app.configs[:domain_name], current_user: Freshcaller::User.new({email: freshcaller_app.configs[:email]})})
      end

      def freshcaller_add_resource call_id, remote_id
        account_api.add_resource(call_id: call_id, remote_resource_id: remote_id, remote_resource_type: 'Ticket')
      end

      def freshcaller_app
        Account.current.freshcaller_account
      end

      def system_user
        @sys_user ||= current_account.system_user_from_cache
      end

      def get_recording call_id
        account_api.fetch_recording(call_id.to_i)
      end

    end
end