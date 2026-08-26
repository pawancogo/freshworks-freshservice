# frozen_string_literal: true
module Seeds
  module Account
    module Itsm
      class FormservModuleConfiguration < Seeds::BaseFixture
        FORMSERV_MODULES = %w(Itil::ProblemField).freeze

        def seed
          Rails.logger.info('called FormservModuleConfiguration')
          seed_formserv_module_configuration
        end

        private

        def should_skip_seeding?(module_name)
          return true if current_account.cloned_account?
          Rails.logger.info("called FormservModuleConfiguration with feature flag value as:  #{current_account.itsm_problem_formserv_migration?}")
          return true unless current_account.itsm_problem_formserv_migration?
          Rails.logger.info("called FormservModuleConfiguration called after flag check")
          return true if ::FormservModuleConfiguration.exists?(module_name: module_name, account_id: current_account.id)

          false
        end

        def write_mode_for_seeding
          current_account.itsm_problem_formserv_migration? ? ::FormservModuleConfiguration::MODE_BOTH : ::FormservModuleConfiguration::MODE_ACTIVE_RECORD
        end

        def seed_formserv_module_configuration
          FORMSERV_MODULES.each do |module_name|
            next if should_skip_seeding?(module_name)

            begin
              ::FormservModuleConfiguration.create!(
                module_name: module_name,
                account_id: current_account.id,
                write_mode: write_mode_for_seeding,
                read_mode: ::FormservModuleConfiguration::MODE_ACTIVE_RECORD
              )

              Rails.logger.info("Seeded FormservModuleConfiguration for account: #{current_account.id} with module_name: #{module_name}")
            rescue => e
              error_msg = "Failed to seed FormservModuleConfiguration for account: #{current_account.id} - #{e.message}"
              Rails.logger.error("#{error_msg}\n#{e.backtrace.join('\n')}")
            end
          end
        end
      end
    end
  end
end
