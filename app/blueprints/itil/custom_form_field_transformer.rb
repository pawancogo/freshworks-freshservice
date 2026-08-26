# frozen_string_literal: true
module Itil
  class CustomFormFieldTransformer < ::Ticket::TicketFieldTransformer
    def transform(result_hash, object, options = {})

      parsed_field_options = object.parsed_field_options || {}
      return result_hash if parsed_field_options.dig(:conditions).blank? && parsed_field_options.dig(:bo_id).blank?

      filter_fo = parsed_field_options.deep_stringify_keys

      if filter_fo.key?('bo_id')
        business_object = Account.current.business_objects.find_by(id: filter_fo['bo_id'])
        filter_fo['bo_api_name'] = transform_business_object(object)
      end

      filter_fo['conditions'].map do |cond|
        next if cond['value'] == 'null'
        model_name = LOOKUP_CONDITION_MODEL_MAPPING[cond['name']]
        handle_model_condition(model_name, cond) if model_name.present?
        handle_bo_conditions(business_object, cond) if business_object.present?
      end

      result_hash.merge!({field_options: filter_fo})

      result_hash
    end

    private

    def handle_model_condition(model_name, cond)
      object = model_name.to_s.constantize.find_by(id: cond['value'])
      cond['value'] = construct_dependency(object, cond['value'], model_name.to_s.constantize.new.safe_send(:configuration_name))
    end
  end
end
