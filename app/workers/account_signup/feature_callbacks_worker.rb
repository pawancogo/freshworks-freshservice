# frozen_string_literal: true
module AccountSignup
  class FeatureCallbacksWorker < BaseWorker
    sidekiq_options queue: :signup

    # This worker will trigger the callbacks that are skipped during the features_setup features import
    def perform(args)
      current_account.features.each do |feature|
        begin
          feature.central_operation = :create
          feature.send(:push_to_central_v2)
          feature.trigger_post_signup_callbacks
        rescue => e
          Rails.logger.tagged('FEATURE-CALLBACKS-WORKER') { Rails.logger.info("Exception FeatureCallbacksWorker: Account ID : #{current_account.id} - Message: #{e.message} - Backtrace: #{e.backtrace.join("\n")}") }
          NewRelic::Agent.notice_error(e, { error_desc: "Exception FeatureCallbacksWorker: #{e.message} - Account ID : #{current_account.id}" })
        end
      end
    end

    def current_account
      Account.current
    end
  end
end
