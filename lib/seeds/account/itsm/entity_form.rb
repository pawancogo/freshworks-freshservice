# frozen_string_literal: true

module Seeds
  module Account
    module Itsm
      class EntityForm < Seeds::BaseFixture
        def seed
          return if current_account.cloned_account?

          seed_entity_form
        end

        private

        def seed_entity_form
          entity_form = nil
          begin
            entity_form = current_account.entity_form || current_account.build_entity_form(name: 'Entity Form'.freeze, fields: FormService::EntityFields.get_default_fields)
            entity_form.save! if entity_form.new_record?
          rescue => e
            form_errors = entity_form ? entity_form.errors.messages : e.message
            error_msg = "EntityForm creation failed for account: #{current_account.id} - message: #{form_errors} with exception: #{e.backtrace&.join('\n')}"
            Rails.logger.error(error_msg)
            NewRelic::Agent.notice_error(e, custom_params: { description: "Error occurred while creating Entity form for ACC ID = #{current_account.id}", form_errors: form_errors.to_s })
          end
        end
      end
    end
  end
end
