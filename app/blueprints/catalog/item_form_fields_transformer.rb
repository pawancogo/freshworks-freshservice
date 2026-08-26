# frozen_string_literal: true
module Catalog
  class ItemFormFieldsTransformer < InstanceManagementTransformer
    def transform(result_hash, object, options = {})
      all_field_obj = object._parent_form.flat_fields
      transform_choices(result_hash, all_field_obj)
      field_option_dependency(result_hash[:dependencies]) if result_hash[:dependencies].present?
      super
    end

    def transform_choices(result_hash, all_field_obj)
      return if result_hash[:choices].blank?
      result_hash[:fields].each { |field| transform_choices(field, all_field_obj) } if result_hash[:fields].present? && Catalog::ItemFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[result_hash[:type]].eql?(:custom_dropdown)
      format_field_choices(result_hash, all_field_obj)
      result_hash
    end

    def format_field_choices(result_hash, all_field_obj)
      result_hash[:choices].each do |choice|
        field_choice_name_cache[choice[:id]] = "#{choice[:internal_name]}"
        (choice[:dependent_ids][:choice] || []).map! do |id|
          field_choice_name_cache[id] || id
        end
        next if choice[:dependent_ids][:field].blank?
        # Map dependent field ids to names preserving the order of dependent ids
        id_to_name = all_field_obj.to_h { |f| [f.id, f.name] }
        choice[:dependent_ids][:field] = choice[:dependent_ids][:field].filter_map { |fid| id_to_name[fid] }
      end
      result_hash
    end

    def field_option_dependency(field_option_dependencies)
      field_option_dependencies.each do |field_dep_model|
        construct_dependency(field_dep_model)
      end
    end

    def field_choice_name_cache
      @field_choice_name_cache ||= {}
    end
  end
end
