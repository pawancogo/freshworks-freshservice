# frozen_string_literal: true

module Erm
  module Migrate
    class ItomSpXwsSvccfg
      class << self
        def execute!(_args = {})
          account = Account.current
          log_prefix = "ITOM::SP::XWS::SVCCFG:#{account.id}"

          Rails.logger.info("#{log_prefix} Pre-migration started for account")

          migration_result = ::StatusPage::ErmMigratorService.call(payload: payload)

          Rails.logger.info("#{log_prefix} Pre-migration completed: success=#{migration_result}")

          migration_result
        rescue StandardError => e
          Rails.logger.error("#{log_prefix} Pre-migration failed: #{e.message}")
          false
        end

        private

        def payload
          {
            flag: 'itom_sp_xws_svccfg',
            run_async: false,
            args: {}
          }
        end
      end
    end
  end
end
