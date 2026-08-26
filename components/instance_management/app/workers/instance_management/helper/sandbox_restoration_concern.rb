# frozen_string_literal: true
module InstanceManagement
  module Helper
    module SandboxRestorationConcern
      extend ActiveSupport::Concern

      private

      # Verify subscription state and feature availability before proceeding with restoration
      def verify_subscription_and_feature_availability(prod_account_id)
        begin
          Sharding.select_shard_of(prod_account_id) do
            account = Account.fetch_by_id(prod_account_id)
            subscription = account.subscription

            # Check if subscription is in a valid state for restoration (active, not suspended)
            unless subscription.active? || subscription.trial?
              Rails.logger.warn("Sandbox restoration skipped: Production account subscription is not active (state: #{subscription.state})")
              return false
            end

            # Check if instance management feature is enabled
            unless account.instance_management_enabled?
              Rails.logger.warn("Sandbox restoration skipped: Instance Management feature is not enabled for account #{prod_account_id}")
              return false
            end

            # Check if account is on enterprise plan (required for automatic sandbox restoration)
            unless subscription.enterprise_plan?
              Rails.logger.info("Sandbox restoration skipped: Account #{prod_account_id} is not on Enterprise plan")
              return false
            end

            Rails.logger.info("Subscription and feature verification passed for account #{prod_account_id}")
            return true
          end
        rescue => e
          Rails.logger.error("Failed to verify subscription state and feature availability: #{e.message}")
          return false
        end
      end

      # Builder method to gather sandbox restoration fields
      def build_sandbox_restoration_fields(sandbox)
        additional_data = sandbox.additional_data || {}
        new_domain = additional_data['new_domain']
        original_domain = additional_data['original_domain']

        # Extract domain suffix from original_domain or use environment-based suffix
        domain_suffix = if original_domain.present? && original_domain.include?('.')
          # Extract suffix from original_domain (everything after first dot)
          original_domain.split('.', 2).last
        else
          # Use environment-based suffix
          AppConfig[:base_domain][Rails.env]
        end

        # existing_domain: new_domain + domain suffix
        existing_domain = new_domain.present? ? "#{new_domain}.#{domain_suffix}" : nil

        # old_domain: first part of original_domain (before first dot)
        old_domain = original_domain.present? ? original_domain.split('.').first : nil

        # old_full_domain: full original_domain as-is
        old_full_domain = original_domain

        {
          cloned_instance_id: sandbox.id,
          existing_domain: existing_domain,
          old_domain: old_domain,
          old_full_domain: old_full_domain,
          cloned_instance_name: sandbox.name.gsub(' (Deleted)', ''), # Remove "(Deleted)" suffix
          user_email: sandbox.update_user&.email
        }
      end
    end
  end
end
