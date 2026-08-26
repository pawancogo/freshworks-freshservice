# frozen_string_literal: true

module Erm
  module FeatureManagement
    class TemporaryFeature < Erm::FeatureTemplate
      # As we are sending the account as nil we need to override.
      def initialize(args)
        @args = args
        args.each { |k, v| instance_variable_set("@#{k}", v) }
      end

      # Overridden
      # Making an api call to check for the feature status would be costly so will assume it to disabled always.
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
        feature_names = Thread.current[:feature_management_portal_feature]
        return false unless feature_names

        params.merge!(features: feature_names)
        if tenant.nil?
          plans = Thread.current[:feature_management_portal_plans]
          params.merge!(level: :plan, plans: plans)
          ::FeatureManagement::ErmSyncWorker.global_enqueue(params)
        else
          params.merge!(level: :account, plans: [Account.current.plan_name])
          ::FeatureManagement::ErmSyncWorker.enqueue(params)
        end
      end
    end
  end
end
