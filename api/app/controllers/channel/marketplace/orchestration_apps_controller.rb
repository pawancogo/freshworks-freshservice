# frozen_string_literal: true
module Channel
  module Marketplace
    class OrchestrationAppsController < ApiApplicationController
      skip_before_action :check_privilege, :load_object
      before_action :permit_params, :sanitize_params, :validate_params, :delegator_validation, only: [:verify_credential, :get_fields]

      def verify_credential
        @response_data = check_app_creds_status
        render '/response', status: :ok
      end

      def get_fields
        @response_data = get_app_fields
        render '/response', status: :ok
      end

      private

      def check_app_creds_status
        response = get_api_response(action)
        return { error: get_error_status(response), error_text: response[:text], status: response[:status] } if response[:status] != 200
        { success: true, status: 200 }
      end

      def get_app_fields
        response = get_api_response(action)
        return { error: get_error_status(response), error_text: response[:text], status: response[:status] } if response[:status] != 200
        {"fields": send("process_#{params[:app_name].downcase}_fields", JSON.parse(response[:text]))}
      end

      def process_tanium_fields(response)
        entity_response = get_api_response('get_entities')
        entities = JSON.parse(entity_response[:text])
        response.filter { |field| field['enabled'] }.map do |field|
          entity = entities.find { |e| e['id'] == field['entityId'] }
          {
            id: field['id'],
            name: field['fieldName'],
            display_name: field['displayName'],
            type: field['assetDataType'],
            enabled: field['enabled'],
            tableName: entity.dig('tableName')
          }
        end.filter { |field| field[:tableName] == 'ci_item' }.sort_by { |field| field[:display_name] }
      end

      def get_api_response(api_action)
        begin
          params = construct_params(api_action)
          HttpRequestProxy.new.fetch_using_req_params(params, {})
        rescue
          error = "Error calling the #{api_action} app for the account: #{Account.current.id}}"
          Rails.logger.info(error)
          @response_data = {status: 400, text: error}
        end
      end

      def construct_params(action)
        api_endpoints = "MkpOrchestrationAppsConstant::#{action.to_s.upcase}".constantize[params['app_name'].to_sym]
        {
          domain: params['domain'],
          custom_auth_header: { session: @credential.credential_data_decrypted.dig('credentials', 'api_value') },
          ssl_enabled: 'true',
          content_type: api_endpoints[:content_type],
          method: api_endpoints[:http_method],
          rest_url: api_endpoints[:rest_url]
        }
      end

      def get_error_status(response)
        if response[:status] == 400
          :syntax
        elsif response[:status] == 401
          :authenticate
        else
          :default
        end
      end

      def accessible_permit_keys
        [:credential_id, :domain, :app_name]
      end

      def permit_params
        params[cname] = params[cname]&.permit(*accessible_permit_keys)
      end

      def sanitize_params
        params[:domain] = RailsFullSanitizer.sanitize(params[:domain])
      end

      def validate_params
        validator = AppCredentialsValidation.new(params)
        render_errors(validator.errors, validator.error_options) unless validator.valid?
      end

      def delegator_validation
        delegator = CredentialsDelegator.new({credential_id: params[:credential_id]})
        render_errors(delegator.errors, delegator.error_options) unless delegator.valid?
        @credential = delegator.credential
      end
    end
  end
end
