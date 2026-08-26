# frozen_string_literal: true
module Device42
  class AccountCreateWorker < BaseWorker
    sidekiq_options queue: :signup, retry: 3
    include Itam::AuthGateway::Device42Core::Constants

    def perform(args = {})
      begin
        Rails.logger.info("ItimService AccountCreateWorker:: #{args.inspect}")
        response = Itam::Utils::ApiClientService.new.post(payload(args).to_json, ENDPOINTS[:onboard_tenant])
        Rails.logger.info("ItimService response:: #{response.inspect}")
      rescue => e
        Rails.logger.error("Error while D42 Account Create | Message: #{e.inspect}")
        NewRelic::Agent.notice_error(e, {description: 'Error occoured in D42 AccountCreateWorker'})
        raise(e)
      end
    end

    private

    def payload(args)
      base = {
        tenant_name: current_account.full_domain,
        account_id: current_account.id
      }
      base[:parent_account_id] = args[:source_account_id] if sandbox_account?(args)
      base
    end

    def sandbox_account?(args)
      args[:sandbox_account]
    end

    def current_account
      Account.current
    end
  end
end
