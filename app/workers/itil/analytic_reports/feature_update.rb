module Itil::AnalyticReports
  class FeatureUpdate < BaseWorker

    include Itil::AnalyticReports::AccountHelper

    sidekiq_options queue: :analytic_reports,retry: 3,dead: true,failures: :exhausted 

    def perform(args)
      @account = args[:acc_id]
      Sharding.select_shard_of(@account) do
        @subscription_state = Account.fetch_by_id(@account)&.subscription&.state
        send("#{args[:action]}_feature",args)
      end
    end

    private

      def deactivate_feature(args)
        Rails.logger.info "Processing Freshvisuals deactivate feature for account: [#{@account}] and subscription state: [#{@subscription_state}]"
        deactivate_account(@account, args[:account_mode]) if @subscription_state.nil? || @subscription_state == 'suspended'
      end

      def activate_feature(args)
        Rails.logger.info "Processing Freshvisuals activate feature for account: [#{@account}] and subscription state: [#{@subscription_state}]"
        activate_account(@account, args[:account_mode]) if @subscription_state.nil? || @subscription_state != 'suspended'
      end
  end
end