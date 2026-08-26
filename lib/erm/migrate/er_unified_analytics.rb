# frozen_string_literal: true

module Erm
  module Migrate
    class ErUnifiedAnalytics
      include Reports::Freshvisuals::ConfigErmApi

      MAX_RETRIES = 3
      RETRY_DELAY_SECONDS = 5
      RETRY_DELAY_ON_429_SECONDS_DEFAULT = 60

      SUCCESS_CODE = '200'
      TOO_MANY_REQUESTS_CODE = '429'

      # Class-method entry points preserve the ERM migration contract
      # (er.yml declares pre_migration / pre_rollback_migration on the class).
      # The feature gate short-circuits before we allocate an instance so the
      def self.execute!(args = {})
        unless Account.current.freddy_insights_feature?
          Rails.logger.info("ErUnifiedAnalytics execute! skipped for account #{Account.current.id}: freddy_insights_feature not enabled")
          return true
        end

        new.execute!(args)
      end

      def self.pre_rollback!(args = {})
        new.pre_rollback!(args)
      end

      def execute!(_args = {})
        patch_with_retry(build_payload(true))
        Rails.logger.info("ErUnifiedAnalytics execute! succeeded for account #{Account.current.id}")
        true
      rescue StandardError => e
        Rails.logger.error("ErUnifiedAnalytics execute! failed for account #{Account.current.id}: #{e.class}: #{e.message}")
        false
      end

      def pre_rollback!(_args = {})
        patch_with_retry(build_payload(false))
        Rails.logger.info("ErUnifiedAnalytics pre_rollback! succeeded for account #{Account.current.id}")
        true
      rescue StandardError => e
        Rails.logger.error("ErUnifiedAnalytics pre_rollback! failed for account #{Account.current.id}: #{e.class}: #{e.message}")
        false
      end

      private

      def patch_with_retry(payload)
        attempts = 0
        loop do
          attempts += 1
          failure = try_patch(payload)
          return true unless failure

          delay, description = failure
          raise description if attempts >= MAX_RETRIES

          Rails.logger.warn("ErUnifiedAnalytics patch failed for account #{Account.current.id} (attempt #{attempts}/#{MAX_RETRIES}): #{description}. Retrying in #{delay}s")
          sleep(delay)
        end
      end

      def try_patch(payload)
        response = update_analytics_restrictions(payload)
        return if response.code == SUCCESS_CODE

        delay = (response.code == TOO_MANY_REQUESTS_CODE) ? retry_after_from(response) : RETRY_DELAY_SECONDS
        [delay, "HTTP #{response.code}, body: #{response.body}"]
      rescue StandardError => e
        [RETRY_DELAY_SECONDS, "#{e.class}: #{e.message}"]
      end

      def retry_after_from(response)
        value = response['retry-after'] || response['Retry-After']
        parsed = value.to_i
        (parsed > 0) ? parsed : RETRY_DELAY_ON_429_SECONDS_DEFAULT
      end

      def build_payload(enable)
        {
          featureConfig: {
            pages: {
              landing: {
                NEW_INSIGHTS_EXPERIENCE: enable
              }
            }
          }
        }
      end
    end
  end
end
