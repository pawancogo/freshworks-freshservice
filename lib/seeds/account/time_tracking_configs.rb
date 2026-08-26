# frozen_string_literal: true
module Seeds
  module Account
    class TimeTrackingConfigs < Seeds::BaseFixture
      include ::TimeTrackingConfigConstants

      def seed
        begin
          default_configs = ::TimeTrackingConfigConstants::DEFAULT_CONFIGS.dup
          default_configs.merge!(ITIL_MODULES_CONFIGS) if current_account.features_included?(:itil_modules)
          ::Config.time_tracking = default_configs
        rescue => ex
          Rails.logger.error("Unable to seed the Time sheet Configs for the account :: #{current_account.id} :: with exception: #{ex.backtrace.join('\n')}")
        end
      end
    end
  end
end
