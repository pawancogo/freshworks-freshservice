# frozen_string_literal: true
module InstanceManagement
  class InternalBaseController < ActionController::Base
    around_action :set_tenant_and_user, unless: :internal_call?
    before_action :validate_client_secret, unless: :internal_call?
    IMC_SYSTEM_USER_ID = [-1, 0]

    # set_tenant_and_user method is used to set the account and user before any action based on the account_id and user_id passed in the request.
    def set_tenant_and_user
      account_id = params[:account_id]
      user_id = params[:user_id]
      workspace_id = params[:workspace_id]
      return render_json_with_log('Account Id / User Id not present', 400) unless account_id.present? && user_id.present?

      begin
        Sharding.select_shard_of(account_id) do
          account = fetch_and_set_current_account(account_id)
          return unless account

          user = fetch_and_set_current_user(user_id)
          return unless user

          set_current_workspace(workspace_id)
          yield
        end
      rescue => err
        reset_tenant_and_raise_error(err)
      ensure
        reset_current_thread_values
      end
    end

    # validate_client_secret method is used to verify the client secret token passed in the header.
    def validate_client_secret
      service_name = request.headers['X-sandbox-service']
      return render_json_with_log('Service name not present in header', 401) if service_name.blank?

      secret_token = request.headers['X-sandbox-secret']
      secret_service = InstanceService.find_by(name: service_name)
      return render_json_with_log('Authorization Failed', 401) if secret_service.blank? || !secret_service.valid_token?(secret_token)
      Thread.current[:instance_service_id] = secret_service.id
    end

    def internal_call?
      request.headers['Internal-Call'] == 'true'
    end

    def render_json_with_log(message, status_code, err = nil)
      log_error(err) if err.present?
      Rails.logger.error(message)
      render json: { error: message }, status: status_code
    end

    # log_error method is used to log the error message and backtrace in the rails logger.
    def log_error(err)
      Rails.logger.error("#{err.backtrace.first(20).join("\n")}")
    end

    def reset_current_thread_values
      Account.reset_current
      User.reset_current
      Workspace.reset_current
      Thread.current[:instance_service_id] = nil
    end

    def fetch_and_set_current_account(account_id)
      account = Account.fetch_by_id(account_id)
      if account.blank?
        render_json_with_log("Invalid account id: #{account_id} is passed in the request", 400)
        return nil
      end
      account.make_current
      account
    end

    def fetch_and_set_current_user(user_id)
      user = IMC_SYSTEM_USER_ID.include?(user_id.to_i) ? Account.current.system_user_from_cache : User.find_by(id: user_id)
      if user.blank?
        render_json_with_log("Invalid user id: #{user_id} is passed in the request", 400)
        return nil
      end
      user.make_current
      user
    end

    def set_current_workspace(workspace_id)
      workspace = workspace_id.present? ? Account.current.workspaces_from_cache_by_display_ids[workspace_id] : Account.current.global_workspace_from_cache
      workspace&.make_current
    end

    def reset_tenant_and_raise_error(err)
      reset_current_thread_values
      render_json_with_log(err&.message, 400, err)
    end
  end
end
