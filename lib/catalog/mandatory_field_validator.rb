# frozen_string_literal: true

module Catalog
  module MandatoryFieldValidator
    def missing_mandatory_fields(catalog_item, custom_fields)
      fields_hash = custom_fields.with_indifferent_access
      catalog_item.non_content_visible_fields.each_with_object([]) do |field, missing|
        next unless field.required
        next if field.formula_field?
        next if field.nested_field?

        value = fields_hash[field.name]
        missing << field unless value == false || value == 0 || value.present?
      end
    end
  end
end
