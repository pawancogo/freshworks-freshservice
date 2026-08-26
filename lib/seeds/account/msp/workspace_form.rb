# frozen_string_literal: true
module Seeds
  module Account
    module Msp
      class WorkspaceForm < Seeds::BaseFixture
        def seed
          return if current_account.cloned_account?

          seed_workspace_form
        end

        private

        def seed_workspace_form
          begin
            workspace_form = current_account.workspace_form || current_account.build_workspace_form(name: 'Workspace Form'.freeze, fields: FormService::ClientFields.get_default_fields)
            workspace_form.save! if workspace_form.new_record?
          rescue => e
            form_errors = workspace_form ? workspace_form.errors.messages : e.message
            error_msg = "WorkspaceForm creation failed for account: #{current_account.id} - message: #{form_errors} with exception: #{e.backtrace&.join('\n')}"
            Rails.logger.error(error_msg)
          end
        end
      end
    end
  end
end
