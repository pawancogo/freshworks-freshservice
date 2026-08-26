# frozen_string_literal: true
module ReferenceForm
  module ServiceObjects
    class ValidateField
      class << self
        def field_limit_reached?(form)
          form.fields.count { |f| f.deleted == false } == WorkspaceStrategies::Helpers::ServiceCatalog.fetch(:shared_fields_limit)
        end

        def label_uniqueness?(form, label_value)
          form.flat_fields.each do |form_field|
            return false if form_field.label_value == label_value
          end
          true
        end
      end
    end
  end
end
