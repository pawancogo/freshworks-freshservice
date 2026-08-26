# frozen_string_literal: true
module Itil
  module QueryHashValidationHelper
    def validate_itil_filter_query_hash(query_hash, error_key, module_type)
      query_hash.each_with_index do |query, index|
        query_hash_validator = Itil::ItilFilterQueryHashValidation.new(query.merge(module_type: module_type), supported_custom_field_names(module_type))
        next if query_hash_validator.valid?
        add_error_messages(query_hash_validator, error_key, index)
      end
    end

    def validate_adv_itil_query_hash(adv_query_hash, error_key, module_type)
      adv_query_hash.each do |match_cond, queries|
        queries.each_with_index do |query, index|
          validate_adv_itil_query(query, error_key, index, module_type, match_cond)
          query[:nested_fields].each do |nested_query|
            validate_adv_itil_query(nested_query, error_key, index, module_type, match_cond)
          end if query[:nested_fields].present?
        end
      end
    end

    private

    def validate_adv_itil_query(query, error_key, index, module_type, match_cond = nil)
      query_hash_validator = Itil::ItilFilterQueryHashValidation.new(query.merge(module_type: module_type), supported_custom_field_names_adv(module_type), true)
      add_error_messages(query_hash_validator, error_key, index, match_cond) unless query_hash_validator.valid?
    end

    def add_error_messages(query_hash_validator, error_key, index, match_cond = nil)
      message = ErrorHelper.format_error(query_hash_validator.errors, query_hash_validator.error_options)
      messages = message.is_a?(Array) ? message : [message]
      error_index_key = match_cond.present? ? :"#{error_key}[#{match_cond}][#{index}]" : :"#{error_key}[#{index}]"
      errors.add(error_index_key, message: messages.map { |m| "#{m.field}: #{m.message}" }.join(' & '))
    end

    def supported_custom_field_names(module_type)
      @supported_custom_field_names ||= begin
        Account.current.safe_send("all_#{module_type.downcase}_fields_from_cache").each_with_object([]) do |field, custom_field_names|
          next if field.is_default_field? || !"::#{module_type}::#{module_type}FilterConstants".constantize.custom_conditional_field_types.include?(field.field_type)
          custom_field_names << field.name[0..(-Account.current.id.to_s.length - 2)]
        end
      end
    end

    def supported_custom_field_names_adv(module_type)
      @adv_suppported_field_names ||= begin
        Account.current.safe_send("all_#{module_type.downcase}_fields_from_cache").each_with_object([]) do |field, custom_field_names|
          next if field.is_default_field? || !"::#{module_type}::#{module_type}FilterConstants".constantize.adv_custom_conditional_field_types.include?(field.field_type)
          custom_field_names << field.name[0..(-Account.current.id.to_s.length - 2)]
        end
      end
    end
  end
end
