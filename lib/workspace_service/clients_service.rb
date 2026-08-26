# frozen_string_literal: true

module WorkspaceService
  class ClientsService < BaseService
    include WorkspaceHelper
    include SanitizeSerializeValues

    def entity
      Client
    end

    def validator
      ClientValidation
    end

    def scoper
      current_account.clients
    end

    def transform_params(params, action, item = nil)
      params.tap do |p|
        p[:template_type] = Workspace::TEMPLATE_TYPE[:it]
        p[:primary] = !!item&.primary
        p[:restricted] = false
        p[:email_domains] = p[:email_domains].map(&:downcase).join(',') if p[:email_domains].is_a?(Array)
        p[:workspace_strategy_attributes] = workspace_strategy_params(params)
      end
      ParamsHelper.assign_and_clean_params({ custom_fields: :custom_field },
                                           params)
      params
    end

    def fetch_view(export: false)
      (Current.private_api? || export) ? :api_client : :public_api_v2
    end

    def transform_before_validation(params, action)
      params.tap do |p|
        p[:name] = RailsFullSanitizer.sanitize(params[:name].strip) if params.include?(:name)
        p[:description] = RailsFullSanitizer.sanitize(params[:description].strip) if params.include?(:description) && params[:description].present?
      end
      return params unless params[:metadata]
      metadata = params[:metadata]
      %i[email_domains support_portal_id custom_fields].each do |key|
        params[key] = metadata[key] if metadata.key?(key)
      end
      params
    end

    def label
      'Client'
    end

    private

    def workspace_strategy_params(params)
      strategy = {
        strategy_type: WorkspaceStrategy.strategy_types[:client]
      }
      return strategy unless params[:metadata]
      strategy.tap do |st|
        if params[:metadata].key?(:location)
          location = params[:metadata][:location]
          location[:address_attributes] = location[:address] if location[:address].present?
          location.delete(:address)
          st[:location_attributes] = location
          params[:metadata].delete(:location)
        end
        st[:meta_data] = sanitize_hash_values(params[:metadata])
        params.delete(:metadata)
      end
    end
  end
end
