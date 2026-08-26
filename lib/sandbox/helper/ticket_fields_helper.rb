# frozen_string_literal: true
module Sandbox::Helper::TicketFieldsHelper
  include Sandbox::Constants

  def get_master_dom_type(dom_type)
    %w(dropdown dropdown_blank).include?(dom_type) ? 'dropdown' : dom_type
  end

  def non_flexi_tf_special_field_limit?
    Account.current.non_flexi_tf_special_limit?
  end

  # method to get the new field limits
  def get_new_ticket_field_limits
    non_flexi_tf_special_field_limit? ? Sandbox::ModelConstants.new_ticket_field_limits(:special) : Sandbox::ModelConstants.new_ticket_field_limits
  end

  def get_module_type
    instance_variable_defined?('@module') ? @module : @mod
  end

  def ticket_field_modules?(module_type = nil)
    mod_type = module_type.presence || get_module_type
    [TICKET_FIELD_MODEL, FLEXI_FIELD_DEF_MODEL, TICKET_NESTED_MODEL].include?(mod_type)
  end

  def non_filterable_text_field?(field_type)
    %w(custom_text text).include?(field_type) && ticket_field_modules?
  end

  def non_filterable_paragraph_field?(field_type)
    %w(custom_paragraph paragraph).include?(field_type) && ticket_field_modules?
  end

  def non_filterable_field?(field_type)
    (non_filterable_text_field?(field_type) || non_filterable_paragraph_field?(field_type))
  end

  def prefix_key_field?(field_type)
    Import::CustomField::PREFIX_KEY_FIELDS.key?(field_type)
  end

  def vir_col_field?(record_content)
    field_type = record_content[:field_type]
    record_content[:prefered_ff_col].present? && (prefix_key_field?(field_type) || non_filterable_field?(field_type))
  end

  def virtual_columns(field_type)
    (non_filterable_field?(field_type) && non_flexi_tf_special_field_limit?) ? Import::CustomField::NON_FLEXIFIELDS_COLUMNS_SPECIAL_LIMITS[field_type.to_sym] : Import::CustomField::NON_FLEXIFIELDS[field_type.to_sym]
  end

  def delete_from_mapping_table(diff_hash, field_data, module_name)
    return diff_hash if diff_hash.dig(module_name, :conflict).blank?
    modified_keys = field_data[:modified].keys
    diff_hash[module_name][:modified] ||= {}
    diff_hash[module_name][:conflict].each do |id, _data|
      file_id = "#{id.to_s.split('_')[0]}.txt"
      diff_hash[module_name][:modified][id] = diff_hash[module_name][:conflict].delete(id) if file_id.in?(modified_keys)
    end
    diff_hash
  end
end
