# frozen_string_literal: true

module Erm
  module StatusPage
    class TemporaryFeature < Erm::FeatureTemplate
      # As we are sending the account as nil we need to override.
      def initialize(args)
        @args = args
        args.each { |k, v| instance_variable_set("@#{k}", v) }
      end

      # Overridden
      # Since we don't know the flag is enabled in status page, we will hit status page enable ERM API irrespective of flag is enabled or not.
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
        feature_names = Thread.current[:status_page_erm_feature]
        return false unless feature_names

        params[:features] = feature_names
        params[:level] = :account
        params[:plans] = [Account.current.plan_name]
        ::StatusPage::ErmSyncWorker.enqueue(params)
      end
    end
  end
end
