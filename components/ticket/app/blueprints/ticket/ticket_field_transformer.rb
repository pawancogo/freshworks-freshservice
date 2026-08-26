# frozen_string_literal: true
module Ticket
  class TicketFieldTransformer < InstanceManagementTransformer
    LOOKUP_CONDITION_MODEL_MAPPING = { 'department_id' => 'Itil::Department', 'location_id' => 'Cmdb::Location', 'requester_group_id' => 'Itil::RequesterGroup', 'agent_group_id' => 'Group', 'ci_type_id' => 'Cmdb::CiType' }

    def transform(result_hash, object, options = {})
      filter_fo = result_hash[:field_options]

      filter_fo['bo_api_name'] = transform_business_object(object) if filter_fo && filter_fo.dig('bo_id').present?

      transform_field_conditions(filter_fo) if result_hash.dig(:field_options, 'conditions').present?
      construct_section_field_dependencies(object) if object.has_section?

      result_hash
    end

    private

    def transform_business_object(object)
      bo = Account.current.business_objects.find_by(id: object.bo_id)
      construct_dependency(bo)
    end

    def transform_field_conditions(filter_fo)
      business_object = Account.current.business_objects.find_by(id: filter_fo['bo_id']) if filter_fo.key?('bo_id')
      filter_fo['conditions']&.map do |cond|
        next if cond['value'] == 'null'
        model_name = LOOKUP_CONDITION_MODEL_MAPPING[cond['name']]

        handle_ticket_fields(cond) if cond['parent_value'].eql?('ticket_fields')
        handle_current_user(cond) if cond['parent_value'].eql?('current_user')
        handle_model_condition(model_name, cond) if model_name.present?
        handle_bo_conditions(business_object, cond) if business_object.present?
      end
    end

    def handle_bo_conditions(business_object, cond)
      lego_field = business_object.lego_fields.find { |field| field.name.eql?(cond['name']) }
      unless lego_field&.type.in?([Itil::BusinessObject::BoConstants::FIELD_TYPES[:auto_complete], Itil::BusinessObject::BoConstants::FIELD_TYPES[:relationship], Itil::BusinessObject::BoConstants::FIELD_TYPES[:section]])
        construct_dependency(lego_field)
        return
      end
      cond, field_dependency = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, cond, true)
      field_dependency << business_object
      field_option_dependency(field_dependency)
    end

    def field_option_dependency(field_dependencies)
      field_dependencies.each do |field_dep_model|
        construct_dependency(field_dep_model)
      end
    end

    def handle_ticket_fields(cond)
      model = Account.current.ticket_fields_from_cache.detect { |field| field.name == cond['value'] }
      cond['value'] = construct_dependency(model, cond['value'], :TicketFieldConfiguration)
    end

    def handle_current_user(cond)
      model = Account.current.contact_form.contact_fields_from_cache.detect { |field| field.name == cond['value'] }
      cond['value'] = construct_dependency(model, cond['value'], :UserFieldConfiguration)
    end

    def handle_model_condition(model_name, cond)
      object = model_name.to_s.constantize.find_by(id: cond['value'])
      cond['value'] = construct_dependency(object, cond['value'], model_name.to_s.constantize.new.safe_send(:configuration_name))
    end

    def construct_section_field_dependencies(object)
      result = []
      section_base_fields = object.sections.collect(&:section_fields).flatten.collect(&:base_field)
      section_base_fields.each do |field|
        result << Ticket::TicketFieldTransformer.new.transform_dependency(field.attributes.with_indifferent_access, field)
      end
      dependency_hash[:dependencies] ||= []
      dependency_hash[:dependencies] << result
    end
  end
end
