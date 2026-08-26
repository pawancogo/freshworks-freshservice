# frozen_string_literal: true

module Erm
  module Migrate
    class ErExecutiveRole
      def self.post_execute!(args = {})
        begin
          unless Account.current.er_executive_role?
            Rails.logger.info("Executive Insights role feature flag is disabled for account #{Account.current.id} - skipping migration")
            return false
          end

          unless Account.current.plan_name.to_sym == :enterprise
            Rails.logger.info("Account #{Account.current.id} is not on Enterprise plan (current: #{Account.current.plan_name}) - skipping migration")
            return false
          end

          Rails.logger.info("Enabling Executive Insights role feature for account #{Account.current.id}")

          # Add the feature - this will trigger ExecutiveInsightsRoleFeature callbacks
          # which will enqueue the worker to create the role
          Account.current.add_features([:executive_insights_role])

          Rails.logger.info("Successfully enabled Executive Insights role feature for account #{Account.current.id}")
          true
        rescue StandardError => e
          Rails.logger.error("Executive Insights role feature enablement failed for account #{Account.current.id}: #{e.message}")
          false
        end
      end

      def self.post_rollback!(args = {})
        begin
          Rails.logger.info("Disabling Executive Insights role feature for account #{Account.current.id}")

          # Remove the feature - this will trigger ExecutiveInsightsRoleFeature callbacks
          # which will enqueue the worker to remove the role
          feature = Account.current.features.executive_insights_role
          feature.destroy if feature.persisted?

          Rails.logger.info("Successfully disabled Executive Insights role feature for account #{Account.current.id}")
          true
        rescue StandardError => e
          Rails.logger.error("Executive Insights role feature disablement failed for account #{Account.current.id}: #{e.message}")
          false
        end
      end
    end
  end
end
