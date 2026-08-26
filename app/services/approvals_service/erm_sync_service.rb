# frozen_string_literal: true

module ApprovalsService
  class ErmSyncService < ::ApplicationService
    ERM_SYNC_ENDPOINT = '/api/channel/approvals-platform/accounts/%{account_id}/erm-sync'

    def call
      sync_flags
    end

    private

    def sync_flags
      ApprovalServiceProxy.new(
        request_method: :put,
        endpoint: ERM_SYNC_ENDPOINT % { account_id: current_account.id },
        body: payload,
        handler_type: :freshservice_approvals,
        api_type: :private
      ).call
    end

    def payload
      enabled_flags, disabled_flags = approvals_service_temp_flags
      {
        enabled_flags: enabled_flags,
        disabled_flags: disabled_flags,
        account_info: {
          full_domain: current_account.full_domain,
          created_at: current_account.created_at,
          updated_at: current_account.updated_at
        }
      }
    end

    def approvals_service_temp_flags
      erm_flags = Erm.config.features.select { |_, value| value['owners'].include?(:approvals_service) }.keys
      enabled_flags = current_account.flags.slice(*erm_flags).keys
      disabled_flags = erm_flags - enabled_flags
      [enabled_flags, disabled_flags]
    end
  end
end
