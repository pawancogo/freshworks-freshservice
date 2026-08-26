# frozen_string_literal: true
module Software
  class SaasDiscoveryConnector
    SYNC_STATUS_FO_API = {
      index: {
        http_method: 'get',
        url: '/api/v3/account/%{account_id}/saas/syncstatus'
      },
      sync_now: {
        http_method: 'post',
        url: '/api/v3/account/%{account_id}/saas/syncreq'
      },
      overview: {
        http_method: 'get',
        url: '/api/v3/account/%{account_id}/saas/syncstatus/overview'
      },
      software_status: {
        http_method: 'get',
        url: '/api/v3/account/%{account_id}/saas/softwarestatus'
      },
      saas_transactions: {
        http_method: 'get',
        url: '/api/v2/saas/transactions/in/time_range'
      }
    }

    SYNC_STATUS_FO_API.each do |key, _value|
      define_method "#{key}" do |args = {}|
        response = Software::FreshOrchestratorProxy.new(url: construct_url(key), request_method: SYNC_STATUS_FO_API[key][:http_method], params: args[:params], body: args[:body]).call
        response.body.deep_symbolize_keys!
      end
    end

    def error_report_available?(status)
      status[:error_report_status].present? && !credential_verification_failed?(status) && (valid_error_report_state?(status) || error_report_unavailable?(status))
    end

    private

    def construct_url(api_call)
      if api_call.to_s == "saas_transactions"
        "#{ORCHESTRATOR_CONFIG[:api_domain]}#{SYNC_STATUS_FO_API[api_call][:url]}"
      else
        "#{ORCHESTRATOR_CONFIG[:api_domain]}#{SYNC_STATUS_FO_API[api_call][:url] % { account_id: Account.current.id }}"
      end
    end

    def credential_verification_failed?(status)
      status[:credential_verification] == Software::SaasDiscoveryConstants::STATUS_MAPPING[:failed]
    end

    def error_report_unavailable?(status)
      (status[:overall_status] == Software::SaasDiscoveryConstants::STATUS_MAPPING[:incomplete] && status[:error_report_status] == Software::SaasDiscoveryConstants::STATUS_MAPPING[:not_available])
    end

    def valid_error_report_state?(status)
      [Software::SaasDiscoveryConstants::STATUS_MAPPING[:success], Software::SaasDiscoveryConstants::STATUS_MAPPING[:failed], Software::SaasDiscoveryConstants::STATUS_MAPPING[:in_progress]].include?(status[:error_report_status])
    end
  end
end
