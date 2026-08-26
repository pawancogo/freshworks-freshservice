# frozen_string_literal: true
module FormService
  module FormAccess
    module BaseGlobalForm
      extend ActiveSupport::Concern

      WORKSPACE_SCOPE = 'global'.freeze

      included do
        belongs_to_account
      end

      def fields(exclude_fields: [])
        return super() if exclude_fields.blank?

        super().reject { |field| exclude_fields.include?(field.name) }
      end

      def global_field?
        true
      end

      def workspace_id
        Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      def blueprint
        Itil::CustomFormFieldBlueprint
      end
    end
  end
end
