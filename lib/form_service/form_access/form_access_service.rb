# frozen_string_literal: true
module FormService
  module FormAccess
    class FormAccessService
      attr_reader :form_context

      def initialize(form_context)
        @form_context = form_context
      end

      # account here should be actually context or when we move this entire thing to workspace it should be actually workspace
      def create_form(account, fields = [])
        form = form_context.get_form(account)
        return form if form

        form = form_context.build_form(build_form_attributes, account)
        # we should think about validation and error handling here while setting fields directly to form
        form.fields = fields
        form.save!

        form
      end

      def update_form(fields = [])
        form = form_context.get_form
        form.fields = fields
        form.save!
      end

      def delete_field(tenant, field_id)
        form = form_context.get_form(tenant)
        form.delete_field(field_id.to_s)
      end

      def build_form_attributes
        {
         name: form_context.form_name,
         module_id: FormService::Constants::FORM_MODULES[form_context.form_module_key],
         workspace_id: form_context.workspace_id,
         active: true
        }
      end

      def build_global_form_attributes
        {
         name: form_context.global_form_name,
         workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
         module_id: form_context.module_id,
         active: true
        }
      end
    end
  end
end
