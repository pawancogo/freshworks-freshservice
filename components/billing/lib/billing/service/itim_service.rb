class Billing::Service::ItimService
  class << self
    include Itam::AuthGateway::Device42Core::Constants
    def fetch_itim_usage_details
      begin
        response = Itam::Utils::ApiClientService.new.get({}, Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:mru_details])
        Rails.logger.info("ItimService response:: #{response.inspect}")
        response.with_indifferent_access
      rescue StandardError => e
        Rails.logger.error "Exception occurred in fetch_itim_usage_details::#{current_account.id}\n#{e.message}"
        NewRelic::Agent.notice_error(e, {description: 'Error occoured in D42 fetch itim usage details'})
        raise(e.response)
      end
    end

    private

    def current_account
      Account.current
    end
  end
end