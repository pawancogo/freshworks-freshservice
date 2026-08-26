# frozen_string_literal: true

module Erm
  module AlertManagement
    class TemporaryFeature < Erm::FeatureTemplate
      # As we are sending the account as nil we need to override.
      def initialize(args)
        @args = args
        args.each { |k, v| instance_variable_set("@#{k}", v) }
      end

      # Overridden
      # Since we don't know the flag is enabled in Ams, we will hit ams enable ERM API irrespective of flag is enabled or not.
      def enabled?
        false
      end

      # Overridden
      def enable!
        enqueue_worker({ enable: true })
      end

      # Overridden
      def disable!
        enqueue_worker({ enable: false })
      end

      private

      def enqueue_worker(params)
        feature_names = Thread.current[:alert_management_erm_feature]
        return false unless feature_names

        params.merge!(features: feature_names)
        if tenant.nil?
          return true if Thread.current[:alert_management_erm_is_started]

          # If the worker is started we can skip for next set of accounts. As we are enabling for plan wise via worker.
          Thread.current[:alert_management_erm_is_started] = true
          plans = Thread.current[:alert_management_erm_plans]
          params.merge!(level: :plan, plans: plans)
          Ams::ErmSyncWorker.global_enqueue(params)
        else
          params.merge!(level: :account, plans: [Account.current.plan_name])
          Ams::ErmSyncWorker.enqueue(params)
        end
      end
    end
  end
end
