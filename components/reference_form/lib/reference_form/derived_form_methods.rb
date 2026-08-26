# frozen_string_literal: true
module ReferenceForm
  module DerivedFormMethods
    def shared_fields
      derived_fields.filter_map do |field|
        reference_field_form.find_field_by(:id, field.reference['field_id'])
      end
    end

    def active_derived_fields
      derived_fields.select { |field| !field.deleted? && !field.archived? }
    end

    private

    def derived_fields
      flat_fields.select { |field| field if field.derived && !field.deleted }
    end

    def reference_field_form
      workspace.service_catalog_reference_form
    end
  end
end
