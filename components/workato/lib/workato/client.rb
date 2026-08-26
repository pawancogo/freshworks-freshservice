# frozen_string_literal: true

module Workato
  class Client
    include Workato::Api
    include Workato::Recipe
    include Workato::Tenant
    include Workato::Connection
    include Workato::LookupTable
    include Constants

    attr_accessor :error

    def initialize
      @http_request_proxy = HttpRequestProxy.new
      @external_id = set_external_id(Account.current.id) if Account.current.present?
      @error = nil
      super
    end

    def setup_endpoints(folder_id)
      http_parameter = construct_params_for_http(:setup_endpoints, body: {
          customer_id: @external_id,
          folder_id: folder_id
      })
      process_request(http_parameter)
    end

    def fetch_endpoints(customer_id)
      http_parameter = construct_params_for_http(:fetch_endpoints, { id: customer_id })
      res_data = process_request(http_parameter)
      res_data.try(:[], :result)
    end

    def fetch_access_profile(customer_id, api_collection_ids)
      access_profiles = list_access_profiles customer_id
      access_profiles.map! do |profile|
        next unless api_collection_ids & profile[:api_collection_ids] != 0
        http_parameter = construct_params_for_http(:refresh_secret, { id: customer_id, profile_id: profile[:id]})
        process_request(http_parameter)
      end
    end

    def trigger_endpoint(options)
      http_parameter = construct_params_for_http(:trigger_endpoint, { id: @external_id,
          endpoint_name: options[:endpoint], secret: options[:secret] })
      res_data = process_request(http_parameter)
      res_data.try(:[], :result)
    end

    def task_usage
      current_tenant = fetch_tenant
      return if current_tenant.blank?
      if current_account.subscription.trial? || !Workato::WORKATO_CONFIG[:plans][0].eql?(current_tenant[:plan_id])
        current_tenant[:current_billing_period_start] = current_account.subscription.billing_cycle_start_date.iso8601
        current_tenant[:current_billing_period_end] = fetch_billing_period_end_date
      end
      current_tenant.slice(:task_limit, :task_count, :current_billing_period_end, :current_billing_period_start, :plan_id, :task_limit_adjustment)
    end

    def plan_update(options)
      Workato::AccountUpdater.enqueue options.merge!(action: 'plan_update')
    end

    def enqueue_tenant_update(options)
      Workato::AccountUpdater.enqueue options.merge!(action: 'tenant_update')
    end

    def update_recipes(params)
      Workato::RecipeUpdater.enqueue(params)
    end

    def connector_params(options)
      if options['provider'] =~ /freshservice/
        auth_data = fs_connector_params
      else
        auth_data = RECIPE_CONNECTION_PARAMS[options['provider'].to_sym]
        if auth_data[:header_pair].present?
          auth_data[:header_pair].first[:value] = OpenSSL::HMAC.hexdigest(OpenSSL::Digest::Digest.new('sha256'), Workato::WORKATO_CONFIG[:callback_token], TOKEN_PARAM)
          auth_data[:base_url] = "https://#{AppConfig[:freshops_subdomain][PodConfig['CURRENT_POD']]}.#{AppConfig['base_domain'][Rails.env]}"
        end
      end
      { input: auth_data }
    end

    def init_alert_lookup_table_id
      @current_tenant_id = fetch_tenant&.[](:id)
      @alert_lookup_table_id = fetch_alert_lookup_table_id if @current_tenant_id.present?
    end

    private

    def domain
      Account.current.full_domain.split('.', 2).last
    end

    def list_access_profiles(customer_id)
      http_parameter = construct_params_for_http(:fetch_access_profiles, { id: customer_id })
      res_data = make_rest_call(http_parameter)
      res_data[:json_data].try(:[], :result)
    end

    def process_request(args)
      response = make_rest_call(args)
      @error = response[:error] if response[:error].present?
      response[:json_data]
    end

    def current_account
      Account.current
    end

    def current_user
      User.current
    end

    def full_domain
      Account.current.full_domain if Account.current.present?
    end

    def fs_connector_params
      { helpdesk: full_domain, is_api_key: 'true', api_key: current_user.single_access_token }
    end

    def set_external_id(account_id)
      @external_id = "#{EXTERNAL_ACCOUNT_PREFIX}#{account_id}"
    end

    def fetch_billing_period_end_date
      if current_account.current_instance && current_account.current_instance.cloned?
        # fetch the parent account's subscription next renewal date
        current_sandbox_account_id = current_account.id
        prod_source_account = Account.fetch_by_id(current_account.current_instance.source_account_id).make_current
        prod_next_renewal_date = prod_source_account.subscription.next_renewal_at.iso8601
        # switch back to sandbox account
        Account.fetch_by_id(current_sandbox_account_id).make_current
        prod_next_renewal_date
      else
        current_account.subscription.next_renewal_at.iso8601
      end
    end
  end
end
