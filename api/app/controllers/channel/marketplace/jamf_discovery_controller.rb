# frozen_string_literal: true
module Channel
  module Marketplace
    class JamfDiscoveryController < ApiApplicationController
      include Asset::Channel::JamfSyncStatusHelper

      skip_before_action :check_privilege, :load_object
      before_action :sanitize_params, only: [:sync_status]
      before_action :parameter_validation, only: [:verify_credential, :sync, :sync_status]
      before_action :delegator_validation, only: [:verify_credential, :sync]

      def verify_credential
        jamf_adapter = Integrations::JamfAdapter.new(@credential)
        @response_data = jamf_adapter.check_jamf_status
        render '/response', status: @response_data[:status]
      end

      def sync
        SidekiqWorker.enqueue(Asset::ListJamfDevices, {
          account_id: Account.current.id,
          credential_id: params[:credential_id].to_i,
          config_id: params[:config_id],
          overwrite_user_and_department: params[:overwrite_user_and_department]
        })
        set_sync_status(Account.current.id, params[:config_id], SYNC_STATUS['IN_PROGRESS'])
        head :accepted
      end

      def sync_status
        account_id = Account.current.id
        config_id = params[:config_id]
        head :not_found and return unless sync_status_key_exists?(account_id, config_id)
        @response_data = {
          config_id: params[:config_id],
          status: SYNC_STATUS.key(get_sync_status(account_id, config_id).to_i)
        }
        render '/response', status: :ok
      end

      private

      def allowed_permit_action?
        [:verify_credential, :sync].include?(action)
      end

      def accessible_permit_keys
        case action
        when :verify_credential
          [:credential_id]
        when :sync
          [:credential_id, :config_id, :overwrite_user_and_department]
        end
      end

      def sanitize_params
        params[:config_id] = RailsFullSanitizer.sanitize(params[:config_id]) if params[:config_id].present?
      end

      def parameter_validation
        validator = JamfDiscoveryValidation.create(params, action)
        render_errors(validator.errors, validator.error_options) unless validator.valid?
      end

      def delegator_validation
        @credential = Account.current.itil_credentials.active_credentials.find_by(id: params[:credential_id].to_i)
        delegator = JamfDiscoveryDelegator.new(params, @credential)
        render_errors(delegator.errors, delegator.error_options) unless delegator.valid?
      end

      def force_jwt_auth_except_actions
        %i[verify_credential sync sync_status]
      end
    end
  end
end
