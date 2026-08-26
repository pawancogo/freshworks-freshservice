# frozen_string_literal: true
module Seeds
  module Account
    module Itsm
      class ItTaskForm < Seeds::BaseFixture
        def seed
          seed_it_task_form
        end

        private

        def seed_it_task_form
          # Create Form for TPCR modules
          default_fields = current_account.cloned_account? ? [] : FormService::ItTaskFields.get_default_fields
          [:ticket, :problem, :change, :release].each do |mod|
            it_task_form = current_account.send("#{mod}_task_form") || current_account.send("build_#{mod}_task_form", { name: "#{mod.to_s.titleize} Task Form".freeze, fields: default_fields })
            begin
              it_task_form.save! if it_task_form.new_record?
            rescue => e
              form_errors = it_task_form ? it_task_form.errors.messages : nil
              NewRelic::Agent.notice_error(e, custom_params: { description: "Error occurred while creating #{mod} Task form for ACC ID = #{current_account.id}", form_errors: form_errors.to_s })
            end
          end
        end
      end
    end
  end
end
