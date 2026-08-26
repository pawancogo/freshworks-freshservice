# frozen_string_literal: true
module Utils
  module Freshquery
    private

    def get_value(field_alias, field_value)
      (field_value.is_a?(Numeric) || field_alias == 'workspace_id') ? field_value : "'#{field_value}'"
    end

    def get_expression(current_node, field_alias, value)
      if current_node.ope == ':'
        " #{field_alias}#{current_node.ope} #{value} "
      elsif current_node.ope == '!'
        " -#{field_alias}: #{value} "
      else
        " #{field_alias}:#{current_node.ope} #{value} "
      end
    end

    def clean_field_name(field_obj)
      field_obj.name.start_with?(*Import::CustomField::PREFIX_KEY_FIELDS.values) ? field_obj.name.split('_')[1..-2].join('_') : field_obj.field_display_name # lf_field_name_2 -> field_name
    end

    def clean_choice(choice)
      choice.start_with?(*Import::CustomField::PREFIX_KEY_FIELDS.values) ? choice.split('_')[1..].join('_') : choice  # remove msf_ prefix if present
    end

    def get_lookup_and_msf_config(field_type, field_obj)
      field_name = clean_field_name(field_obj)
      config = {
        name:  ::Ticket::ApiTicketHelper.display_name(field_obj.name),
        type: field_type,
        alias: 'custom_multi_select_dropdown_with_tags'
      }
      config[:choice_map] = get_multi_select_dropdown_choices[field_obj.field_display_name] if field_type.eql?(:custom_multi_select_dropdown)
      {field_name => config}
    end
  end
end
