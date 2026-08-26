# frozen_string_literal: true
module Seeds
  module Account
    module Itsm
      class ProblemGlobalForm < Seeds::BaseFixture
        def seed
          seed_problem_global_form if current_account.itsm_problem_formserv_migration? && write_to_formserv?
        end

        private

        def should_skip_seeding?
          if current_account.global_problem_form.present?
            Rails.logger.info("Skipping global problem form seeding - form already exists for account: #{current_account.id}")
            return true
          end

          unless Itil::ProblemField.where(account_id: current_account.id).exists?
            Rails.logger.warn("Skipping global problem form seeding - problem fields not found for account: #{current_account.id}")
            return true
          end

          return true if current_account.cloned_account?

          false
        end
        def seed_problem_global_form
          begin
            # Ensure problem fields exist before creating forms
            # Problem fields are seeded in 840_itil_problem_fields.rb
            # should implement lot of case for skipping the seeding - should verify once all
            return if should_skip_seeding?

            account = current_account

            form_context = ::Itil::GlobalProblemFormContext.new
            form_access_service = ::FormService::FormAccess::FormAccessService.new(form_context)
            # for now it will be empty but once John comes up with his piece of code, we will able to fit that piece here
            # this part should also be accessed by form_access_service or should we build something new for fields
            # Here the ids in db for the existing problem fields should be used
            default_fields_provider = ::Problem::FormService::GlobalProblemDefaultFieldsProvider.new
            fields_hash = default_fields_provider.get_fields
            form = form_access_service.create_form(account, fields_hash)

            Rails.logger.info("Seeded global problem form for account: #{account.id} with form ID: #{form.id}")
            enqueue_reconciliation(form)
          rescue => e
            error_msg = "Failed to seed global problem form for account: #{account.id} - #{e.message}"
            # should monitor this and alert it. Once this stabilizes should raise this as exception
            Rails.logger.error("#{error_msg}\n#{e.backtrace.join("\n")}")
          end
        end

        def enqueue_reconciliation(form)
          GlobalSidekiqWorker.enqueue(
            Problem::FormservWriteReconciliationWorker,
            {
              current_account_id: current_account.id,
              use_case: "seed",
              form_scope: "global",
              service_form_id: form.service_form_id
            }
          )
        rescue StandardError => e
          Rails.logger.error("[Formserv WriteReconciliation] Failed to enqueue global seed reconciliation " \
                             "for account: #{current_account.id} - #{e.message}")
        end

        def write_to_formserv?
          config = current_account.formserv_module_configuration_from_cache('Itil::ProblemField')
          config&.write_mode_formserv? || false
        end
      end
    end
  end
end
