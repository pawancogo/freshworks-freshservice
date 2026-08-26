# frozen_string_literal: true
module Workato
  class TenantsController < Workato::ApplicationController
    skip_before_action :load_object, :build_object
    before_action :set_app_name, only: [:show, :create, :fetch_tenant_alert_config, :configure_tenant_alerts]
    before_action :set_alert_lookup_table_id, only: [:fetch_tenant_alert_config, :configure_tenant_alerts]
    before_action :validate_app_type, only: [:create]

    def show
      tenant = client.fetch_tenant
      if tenant.present? && tenant[:id].present?
        folder = fetch_created_folder
        fetch_app_connections(tenant, folder)
        tenant[:token] = client.fetch_jwt_token(tenant[:id])
        render_data(tenant)
      else
        render_base_error(:connector_account_not_found, 404)
      end
    end

    def create
      client.initiate_tenant_creation(app_name: @app_name)
      render_errors(recipe: client.error) if client.error.present?
    end

    def jwt_token
      tenant = client.fetch_tenant
      if tenant.present? && tenant[:id].present?
        render_data({token: client.fetch_jwt_token(tenant[:id])})
      else
        render_base_error(:connector_account_not_found, 404)
      end
    end

    def api_endpoints
      tenant = client.fetch_tenant
      if tenant.present? && tenant[:id].present?
        endpoints = client.fetch_endpoints tenant[:id]
        access_profile = client.fetch_access_profile tenant[:id], endpoints.map { |endpoint| endpoint[:api_collection_id] } if endpoints.present?
        if endpoints.present? && access_profile.present?
          render_data({
          endpoints: endpoints,
          profile: access_profile
          })
        else
          render_errors(endpoints: client.error)
        end
      else
        render_base_error(:connector_account_not_found, 404)
      end
    end

    def configure_api_endpoints
      return render_base_error(:folder_not_found, 404) unless client.folder_present?(params[:folder_id])
      client.setup_endpoints params[:folder_id]
    end

    def task_usage
      tenant_task_usage = client.task_usage
      if tenant_task_usage.present?
        render_data(tenant_task_usage)
      else
        render_base_error(:connector_account_not_found, 404)
      end
    end

    def fetch_tenant_alert_config
      render_data(client.fetch_alert_config(get_app_name, current_user))
    end

    def configure_tenant_alerts
      response = client.configure_alerts(get_app_name, params)
      client.update_recipes(params)
      if response.present?
        render_data({message: I18n.t('js_translations.connector_apps_messages.alert_pref_success')})
      else
        render_errors(alerts: client.error)
      end
    end

    private

    def fetch_app_connections(tenant, folder)
      return if folder.blank?
      tenant[:folder_id] = folder[:id]
      tenant[:connections] = client.fetch_connections({folder_id: folder[:id]}) # provider: params[:app_name]&.downcase
    end

    def fetch_created_folder
      folders = client.fetch_folders
      folders&.find { |folder| folder[:name].include?(@app_name) }
    end

    def get_app_name
      @app_name
    end

    def set_app_name
      @app_name = request.headers['HTTP_APP_NAME']
      render_errors(app_name: 'app_not_found') if @app_name.blank?
    end

    def validate_app_type
      return if params[:app_type].blank?

      sanitized_app_type = RailsFullSanitizer.sanitize(params[:app_type].to_s.strip.downcase)

      if Workato::Constants::APP_TYPE_FEATURES.key?(sanitized_app_type)
        validate_required_features(sanitized_app_type)
      else
        render_base_error(:invalid_app_type, 400, { list: Workato::Constants::APP_TYPE_FEATURES.keys.join(', ') })
      end
    end

    def set_alert_lookup_table_id
      client.init_alert_lookup_table_id
    end

    def private_api?
      false
    end

    def client
      @client ||= Workato::Client.new
    end

    def validate_required_features(app_type)
      missing_features = Array.wrap(Workato::Constants::APP_TYPE_FEATURES[app_type]).reject do |feature|
        current_account.features_included?(feature)
      end
      return if missing_features.empty?

      feature_names = missing_features.map { |f| f.to_s.humanize }.join(', ')
      render_base_error(:feature_not_enabled, 403, {feature: feature_names})
    end
  end
end
