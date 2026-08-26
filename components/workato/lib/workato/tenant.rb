# frozen_string_literal: true

module Workato
  module Tenant
    include Constants

    def initiate_tenant_creation(options = {})
      http_parameter = construct_params_for_http(:create_tenant, { body: {
          external_id: current_account.id.to_s,
          account_email: current_account.admin_email,
          task_count: plan_quantity,
          fs_connection_email: current_user.email,
          origin_url: origin,
          app: options[:app_name],
          tenant_name: tenant_name,
          modules: enabled_modules
      }})
      process_request(http_parameter)
    end

    def fetch_tenant(options = {})
      http_parameter = construct_params_for_http(:fetch_tenant, { id: @external_id})
      tenant = process_request(http_parameter)
      tenant[:base_url] = Workato::WORKATO_CONFIG[:host] if tenant.present?
      tenant
    end

    def delete_tenant(options = {})
      http_parameter = construct_params_for_http(:delete_tenant, { id: 'E' + options[:id].to_s})
      process_request(http_parameter)
    end

    def fetch_folders(options = {})
      http_parameter = construct_params_for_http(:fetch_folders, { id: @external_id, parent_id: options[:parent_id]})
      res_data = make_rest_call(http_parameter)
      folder_results = res_data[:json_data].try(:[], :result)
      return folder_results
    end

    def folder_present?(folder_id)
      fetch_folders.any? { |folder| folder[:id] == folder_id }
    end

    def fetch_jwt_token(customer_id)
      epoch = Time.now().to_i
      random = SecureRandom.alphanumeric(64)
      user = fetch_system_user(customer_id)
      identifier = user.present? ? "#{customer_id}:#{user[:id]}" : customer_id
      payload = {
        "sub": "#{Workato::WORKATO_CONFIG[:vendor_api_key]}:#{identifier}",
        "iat": epoch,
        "jti": random,
        "origin": origin
      }
      secret = OpenSSL::PKey::RSA.new(Workato::WORKATO_CONFIG[:jwt_secret].gsub("\\n", "\n"))
      JWT.encode payload, secret, 'RS256'
    end

    def update_tenant(options)
      http_parameter = construct_params_for_http(:update_tenant, { id: @external_id, body: options.slice(:plan_id, :custom_task_limit, :billing_start_date,
        :origin_url, :frame_ancestors, :name, :task_limit_adjustment) })
      process_request(http_parameter)
    end

    def post_plan_update(options)
      return unless options[:quantity].present? && options[:quantity] != 0
      tasks = task_limit(options[:task_usage_data])
      return unless tasks == 0 # To check if addon is purchased post task consumption
      Workato::RecipeUpdater.enqueue(recipe_activation: true)
    end

    def fetch_members(customer_id)
      http_parameter = construct_params_for_http(:fetch_members, { id: @external_id })
      process_request(http_parameter)
    end

    def visible_folder(folders)
      folders.detect { |folder| folder[:name] == CUSTOMER_RECIPES_FOLDER } if folders.is_a?(Array)
    end

    def fetch_tenants(options = {})
      http_parameter = construct_params_for_http(:list_tenants, { page: options[:page]})
      res_data = process_request(http_parameter)
      res_data.try(:[], :result)
    end

    def fetch_alert_config(app_name, current_user)
      alerts_pref = {}
      tenant_alerts = fetch_alerts_from_lookup({app: app_name})
      return [] if tenant_alerts[:result].blank?
      alerts = tenant_alerts[:result].first
      alerts_pref[:pref] = alerts[:data][:AlertEnabled]
      agent_ids = alerts[:data][:AgentIDs].include?(',') ? alerts[:data][:AgentIDs].split(',').map(&:to_i) : [alerts[:data][:AgentIDs].to_i]
      alerts_pref[:users] = fetch_users_info(agent_ids)
      alerts_pref
    end

    def alert_enabled?(app_name)
      init_alert_lookup_table_id
      alert_data = fetch_alerts_from_lookup({app: app_name})
      return false if alert_data[:result].blank?
      return alert_data[:result].first[:data][:AlertEnabled]
    end

    def configure_alerts(app_name, params)
      setup_alerts_in_lookup(params, {app: app_name})
    end

    def send_notification(params, current_user)
      options = params.deep_symbolize_keys
      if options[:type] == ALERT_TYPES[1]
        return if options[:alert_preference].eql?('false')
        error_alert_template_options(options)
      else
        usage_alert_template_options(params[:task_usage_data], options)
      end
      Workato::AlertNotifier.send_with_sidekiq(:send_mail, options)
    end

    def tenant_name
      # when account full domain = 'xyz.freshservice.com', tenant_name => 'FS Tenant <Account ID> xyz'
      # when account full domain = 'xyz.customdomain.org', tenant_name => 'FS Tenant <Account ID> xyz.customdomain'
      base_domain = AppConfig['base_domain'][Rails.env]
      full_domain = current_account.full_domain
      domain_to_append = full_domain.include?(base_domain) ? full_domain.gsub(".#{base_domain}", '') : full_domain.split('.')[0..-2].join('.')
      "FS Tenant #{current_account.id} #{domain_to_append}"
    end

    private

    def enabled_modules
      features = []
      features << Workato::Constants::EMPLOYEE_ONBOARDING_MODULE if Account.current.features_included?(:employee_onboarding)
      features << Workato::Constants::OFFBOARDING_MODULE if Account.current.features_included?(:offboarding)
      return features
    end

    def fetch_system_user(customer_id)
      members = fetch_members(customer_id)
      members.detect { |member| member[:external_id] == Account.current.id.to_s } if members.present? && members.is_a?(Array)
    end

    def origin
      Account.current.full_url
    end

    def plan_quantity
      addon_quantity = current_account.addons_from_cache[:connector_app_tasks].try(:[], :quantity)
      ADDON_BASE_COUNT[:recurring] * addon_quantity if addon_quantity.present?
    end

    def error_alert_template_options(options)
      app_data = Workato::WORKATO_CONFIG[:apps]
      options[:app_id] =  app_data[options[:app_name].to_sym]
      users = fetch_users_info(options[:agents].split(',').map(&:to_i))
      options[:user_email] = []
      users.each do |user|
        options[:user_email] << user[:email]
      end
    end

    def usage_alert_template_options(task_usage_data, options)
      options[:remaining_tasks] = task_limit(task_usage_data)
      options[:renewal_date] = task_usage_data[:current_billing_period_end].to_date
    end

    def task_limit(task_usage_data)
      tasks = (task_usage_data[:task_limit] <= task_usage_data[:task_count]) ? 0 : task_usage_data[:task_limit] - task_usage_data[:task_count]
      tasks
    end

    def fetch_users_info(agent_ids, notify = false)
      users_info = User.where(id: agent_ids, helpdesk_agent: true, deleted: false).pluck(:id, :name, :string_uc02, :email)

      users = users_info.map do |id, first_name, last_name, email|
        { id: id, first_name: first_name, last_name: last_name, email: email }
      end
      users
    end
  end
end
