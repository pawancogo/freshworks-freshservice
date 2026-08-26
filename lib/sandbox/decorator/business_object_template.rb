# frozen_string_literal: true

class Sandbox::Decorator::BusinessObjectTemplate
  include Sandbox::Handler::DiffDecorator
  include Sandbox::Formserv::Utils
  include Sandbox::Constants
  include Sandbox::Utils

  def decorate_data(diff)
    diff[BUSINESS_OBEJCT_UNDERSCORE].each do |operation, file_data|
      next if operation.eql?(OPERATION_DELETED)
      new_file_data = {}
      file_data.each do |file_name, value|
        if operation.eql?(OPERATION_MODIFIED) || operation.eql?(OPERATION_CONFLICT)
          return if value.is_a?(Hash) && value[OBJECT_RECORDS_UNDERSCORE].present? || !(value.keys & BO_DIFF_DATA_KEYS == BO_DIFF_DATA_KEYS)
          data = decorate_modified_files(value)
        else
          data = value
        end
        new_file_data[file_name] = data
        file_data.delete(file_name)
      end
      diff[BUSINESS_OBEJCT_UNDERSCORE][operation] = new_file_data
    end
    nest_child_under_parent(diff, OBJECT_RECORDS_UNDERSCORE, BUSINESS_OBEJCT_UNDERSCORE) if diff[OBJECT_RECORDS_UNDERSCORE].present?
    diff
  end

  private

  def decorate_modified_files(value)
    prod_data = value[:prod_data].deep_symbolize_keys!
    sandbox_data = value[:sandbox_data].deep_symbolize_keys!
    ancestor_data = value[:ancestor_data].deep_symbolize_keys!
    prod_fields = prod_data.delete(:fields).select { |data| data[:visible] }
    sandbox_fields = sandbox_data.delete(:fields).select { |data| data[:visible] }
    ancestor_fields = ancestor_data.delete(:fields).select { |data| data[:visible] }
    decorated_data_p_s = generate_diff_hash(prod_data, sandbox_data).deep_symbolize_keys!
    handle_form_options_in_diff(decorated_data_p_s)
    decorated_data_a_s = generate_diff_hash(ancestor_data, sandbox_data).deep_symbolize_keys!
    handle_form_options_in_diff(decorated_data_a_s)
    decorated_data = decorated_data_p_s.keep_if { |k, _v| decorated_data_a_s.key? k }
    decorated_data ||= {}
    fields_decorated_data = compare_fields(prod_fields, sandbox_fields, ancestor_fields)
    decorated_data[:fields] = fields_decorated_data if fields_decorated_data.present?
    decorated_data
  end

  def handle_form_options_in_diff(diff_hash)
    # form options is treated as a non hash value. diff is captured for form options itself and not for the keys inside it.
    diff_hash.transform_keys! do |key|
      key.to_s.split('.').first.eql?('form_options') ? :form_options : key
    end
  end
end
