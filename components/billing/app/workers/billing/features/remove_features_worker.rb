# frozen_string_literal: true
module Billing
  module Features
    class RemoveFeaturesWorker < BaseWorker
      sidekiq_options queue: :remove_features

      # rubocop:disable Metrics/AbcSize, MCop/CopDisableFinder
      def perform(args)
        begin
          return false unless args
          args.symbolize_keys!
          return false if args[:features_list].blank?
          set_current_user args
          set_thread_context
          args[:features_list].each do |feature|
            Account.current.remove_feature(feature.to_sym) if Account.current.features_included?(feature.to_sym)
          end
          Account.current.clear_account_features_cache
        rescue Exception => e
          Rails.logger.error "Error with Account id: #{Account.current.id}, features_list: #{args[:features_list]}, error: #{e}"
          NewRelic::Agent.notice_error(e, {description: "Error with Account id: #{Account.current.id}, features_list: #{args[:features_list]}"})
        ensure
          revert_thread_context
        end
      end
      # rubocop:enable Metrics/AbcSize, MCop/CopDisableFinder

      private

      def set_thread_context
        Thread.current["remove_features_#{Account.current.id}"] = true
      end

      def revert_thread_context
        Thread.current["remove_features_#{Account.current.id}"] = nil
      end
    end
  end
end
