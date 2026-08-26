# frozen_string_literal: true
module Catalog
  class ItemFormFieldsTransformerDep < ItemFormFieldsTransformer
    def transform(result_hash, object, options = {})
      all_field_obj = object._parent_form.flat_fields
      transform_choices(result_hash, all_field_obj)
      field_option_dependency(result_hash[:dependencies]) if result_hash[:dependencies].present?
      result_hash[:dependencies] = dependency_hash[:dependencies]&.uniq
      result_hash.slice!(:dependencies)
      result_hash
    end
  end
end
