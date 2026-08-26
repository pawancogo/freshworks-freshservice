# frozen_string_literal: true
Rails.application.reloader.to_prepare do
module Erm
  module FeatureManagement
    class ErmEnablementService < Erm::EnablementService
      private

      def sync_worker
        ::FeatureManagement::ErmSyncWorker
      end

      def execute_sync(args = {})
        # args contains the flag and the feature as an arrray (  {:enable=>false, :features=>["dummy_feature"] })
        Rails.logger.info("ErmEnablementService calling FeatureManagement api called for account_id: #{current_account.id}, feature_name: #{args[:features].first}, enabled: #{args[:enable]}")
        response = ::FeatureManagement::Api::AccountFeatures.override_feature(account_id: current_account.id, feature_name: args[:features].first, enabled: args[:enable])
        Rails.logger.info("FeatureManagement override api response: #{response.body}")
      end

      def sync_with_service?
        true
      end

      def module_name
        'FEATURE-MANAGEMENT-PORTAL' # portal appendix will help it to differentiate it from native feature-management
      end
    end
  end
end
end
