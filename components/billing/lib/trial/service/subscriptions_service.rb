# frozen_string_literal: true
module Trial
  module Service
    class SubscriptionsService < ApplicationService
      include Trial::Helper::SubscriptionsHelper
      attr_reader :action, :cached_addons, :params

      def initialize( action:, params:)
        @action = action
        @params = params
        @status = nil
      end

      def call
        safe_send(action)
      end

      def create
        ActiveRecord::Base.transaction do
          begin
            upsert_subscription_trials
            Billing::InitiateFeatureSync.new(params: construct_subscription_object, options: { subscription: current_subscription, existing_addons: existing_addons, old_subscription: current_subscription }).perform
            set_status(:ok)
          rescue => e
            NewRelic::Agent.notice_error(e, { description: "error occurred while activating trial" })
            Rails.logger.tagged("Addons-Service #{current_account.id}") { Rails.logger.error("Error during trial activation: #{e.inspect}, trace: #{e.backtrace}") }
            set_status(:error)
          ensure
            current_account.clear_trial_addons_from_cache
          end
        end
        response
      end

      def cancel(status = Trial::Constants::TRIAL_STATUSES[:cancelled])
        ActiveRecord::Base.transaction do
          begin
            Trial::ServiceObjects::Subscription.new(entity_ids: subscription_addons_ids, entity_type: Trial::Constants::ENTITY_TYPE[:trial_addon]).update(status)
            current_account.clear_trial_addons_from_cache
            Billing::InitiateFeatureSync.new(params: construct_subscription_object, options: { subscription: current_subscription, existing_addons: existing_addons, old_subscription: current_subscription }).perform
            remove_feature
            set_status(:ok)
          rescue => e
            NewRelic::Agent.notice_error(e, {description: "error occured while canceling trial"})
            Rails.logger.tagged("Addons-Service #{current_account.id}") { Rails.logger.error(" Error during trial cancel : #{e.inspect}, trace: #{e.backtrace}") }
            set_status(:error)
          ensure
            current_account.clear_trial_addons_from_cache
          end
        end
        response
      end

      def extend
        Trial::ServiceObjects::Subscription.new(entity_ids: subscription_addons_ids, entity_type: Trial::Constants::ENTITY_TYPE[:trial_addon]).extend(params[:extend_days])
        set_status(:ok)
      rescue => e
        NewRelic::Agent.notice_error(e, {description: "error occured while extending trial"})
        Rails.logger.tagged("Addons-Service #{current_account.id}") { Rails.logger.error(" Error during trial extend : #{e.inspect}, trace: #{e.backtrace}") }
        set_status(:error)
      end

      private

      def trial_addons
        @trial_addons ||= addons_by_billing_ids(params[:addons])
      end

      def existing_addons
        @existing_addons ||= current_account.addons.to_a.dup
      end

      def remove_feature
        current_account.remove_feature(:business_agent_addon_trial)
      end

      def cancel_trial_addons
        current_account.addons_from_cache.select { |key, _| trial_addons.key?(key) }
      end

      def create_trial_addons
        format_addons.with_indifferent_access.merge(trial_addons)
      end

      def upsert_subscription_trials
        Trial::ServiceObjects::Subscription.new(entity_ids: subscription_addons_ids, entity_type: Trial::Constants::ENTITY_TYPE[:trial_addon]).activate
      end

      def format_addons
        @format_addons ||= {}.tap do |result|
          addon_mappings = current_subscription.subscription_addon_mappings
          addon_mappings.each do |addon_mapping|
            if (addon = existing_addons.detect { |a| a.id == addon_mapping.subscription_addon_id })
              result[addon.billing_addon_id] = { id: addon.billing_addon_id, quantity: addon_mapping.quantity }
            end
          end
        end
      end

      def construct_addons_params
        send("#{action}_trial_addons")
      end

      def construct_subscription_object
        subscription_object({ addons: construct_addons_params })[:subscription]
      end

      def response
        {
          status: @status
        }
      end

      def subscription_addons_ids
        @subscription_addons_ids ||= trial_addons.values.pluck('subscription_addon_id')
      end

      def set_status(status)
        @status = status
      end

      def current_account
        @current_account ||= Account.current
      end
    end
  end
end
