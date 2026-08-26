# frozen_string_literal: true

module Erm
  module ApprovalsService
    class TemporaryFeature < Erm::FeatureTemplate
      def initialize(args)
        @args = args
        args.each { |k, v| instance_variable_set("@#{k}", v) }
      end

      def enabled?
        false
      end

      def enable!
        Rails.logger.info('Inside ApprovalsService::TemporaryFeature enable!')
        enqueue_worker({ enable: true })
      end

      def disable!
        Rails.logger.info('Inside ApprovalsService::TemporaryFeature disable!')
        enqueue_worker({ enable: false })
      end

      private

      def enqueue_worker(params)
        feature_names = Thread.current[:approvals_service_erm_feature]
        return false unless feature_names

        params[:features] = feature_names
        if tenant.nil?
          return true if Thread.current[:approvals_service_erm_is_started]

          Thread.current[:approvals_service_erm_is_started] = true
          plans = Thread.current[:approvals_service_erm_plans]
          params.merge!(level: :plan, plans: plans)
          Rails.logger.info("tenant nil - #{Account.current}, params: #{params}")
          ::ApprovalsService::ErmSyncWorker.global_enqueue(params)
        else
          Rails.logger.info("tenant present - #{Account.current}, params: #{params}")
          params.merge!(level: :account, plans: [Account.current.plan_name])
          ::ApprovalsService::ErmSyncWorker.enqueue(params)
        end
      end
    end
  end
end
