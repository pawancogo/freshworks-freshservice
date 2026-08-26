# frozen_string_literal: true

module Erm
  module Migrate
    class ItomSpAsm
      class << self
        def execute!(_args = {})
          account = Account.current
          if account.nil?
            Rails.logger.warn('ITOM::SP::ASM Pre-migration skipped: no current account')
            return false
          end

          log_prefix = "ITOM::SP::ASM:#{account.id}"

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
            flag: 'itom_sp_asm',
            run_async: false,
            args: {}
          }
        end
      end
    end
  end
end
