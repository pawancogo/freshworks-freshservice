# frozen_string_literal: true
module ReferenceForm
  module ServiceObjects
    class ReferenceFormFieldsCentralService
      def initialize(args)
        @central_changes = args[:central_changes]
        @form_id = args[:form_id]
      end

      def call
        push_changes_to_central
      end

      private

      def push_changes_to_central
        form = Workspace.current.service_catalog_reference_form
        field_ids_set = @central_changes.keys.to_set
        form.fields.each do |field|
          next if !field_ids_set.include?(field.id)
          field.central_changes = @central_changes[field.id]['changes']
          field.central_v2_operation = @central_changes[field.id]['operation']
          field.push_to_central_v2
        end
      end
    end
  end
end
