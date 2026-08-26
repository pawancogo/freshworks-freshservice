# frozen_string_literal: true

module Csat
  class SurveyTriggerTransformer < InstanceManagementTransformer
    include Csat::SurveyTriggerSandboxHelper

    attr_accessor :integer_field_api_names

    # overridden
    def transform(result_hash, trigger, options = {})
      # dependency_hash is a per-view singleton, so clear it to remove any residual data from previous render
      dependency_hash.clear

      # to ensure that data type of `id` field is retained when fields are synced
      @integer_field_api_names = []

      result_hash[:survey] = transform_survey(trigger) if dep_required
      result_hash[:condition_data] = transform_conditions(trigger)
      result_hash[:event] = transform_event(trigger)
      result_hash[:audience] = transform_audience(trigger)
      result_hash[:integer_field_api_names] = integer_field_api_names.uniq
      super
    end

    def transform_survey(survey_trigger)
      survey = Dynamic::Csat::Survey.new(id: survey_trigger.survey_id, config: survey_trigger.survey_info.merge({ id: survey_trigger.survey_id }).with_indifferent_access)
      construct_dependency(survey, nil, :SurveyConfiguration)
      survey
    end

    def transform_conditions(trigger)
      condition_data = trigger.condition_data&.deep_symbolize_keys!
      return condition_data if condition_data.blank?

      condition_data = condition_data[:all] || condition_data[:any]
      condition_data.each do |condition|
        condition[:name], condition[:value] = transform_field_name_and_value(condition[:name], condition[:value], Csat::SurveyTrigger.trigger_types[trigger.trigger_type], false)
      end
      condition_data
    end

    def transform_field_name_and_value(field_name, field_value, trigger_type, event)
      is_scheduled_trigger = trigger_type.eql?(Csat::SurveyTrigger.trigger_types[:scheduled])
      transformed_field_name = is_scheduled_trigger ? field_name : SurveyTriggerConditionHelper.custom_field_name(field_name)
      _, is_default = InstanceManagement::Utils.test_transform_static_field(field_name)

      # default fields should get marked with @|x_x|@ prefix, i.e, status -> @|x_x|@status
      # this helps us transform and restore default and custom fields with identical api name (such as status, source etc.)
      marked_default_field_name, _ = InstanceManagement::Utils.test_transform_static_field(field_api_name(field_name, trigger_type)) if is_default

      marked_field_api_name = is_default ? marked_default_field_name : field_api_name(transformed_field_name, trigger_type)
      transformed_field_value = transform_value(transformed_field_name.to_sym, field_value, trigger_type, marked_field_api_name, event)
      [marked_field_api_name, transformed_field_value]
    end

    def transform_event(survey_trigger)
      event = survey_trigger.event.deep_symbolize_keys! if survey_trigger.event.is_a?(Hash)
      return survey_trigger.event unless event.is_a?(Hash) && event[:name]
      return event.compact if event[:from].nil? && event[:to].nil?

      _, event[:from] = transform_field_name_and_value(event[:name], event[:from], survey_trigger.trigger_type, true)
      event[:name], event[:to] = transform_field_name_and_value(event[:name], event[:to], survey_trigger.trigger_type, true)
      event
    end

    def transform_audience(trigger)
      audience = trigger.audience
      return audience unless audience.is_a?(Array)
      (0...audience.count).each do |index|
        audience[index], _ = transform_field_name_and_value(audience[index], nil, trigger.trigger_type, false)
      end
      audience
    end

    def field_api_name(field_name, trigger_type)
      fields = fields_based_on_type(trigger_type)
      field = fields.detect { |field| field.name.eql?(field_name) }
      construct_dependency(field, field_name, field_module_type(trigger_type))
    end

    def transform_value(field_name, field_value, trigger_type, marked_field_api_name, event)
      if field_value.is_a?(Array)
        field_value.map! { |val| transform_value_to_api_name(field_name, val, trigger_type, marked_field_api_name, event: event) }
      elsif field_value.present?
        field_value = transform_value_to_api_name(field_name, field_value, trigger_type, marked_field_api_name, event: event)
      end
      field_value
    end

    def populate_integer_field(field_api_name, field_value)
      value = field_value.is_a?(Hash) ? field_value[:id] : field_value
      integer_field_api_names << field_api_name if value.is_a?(Integer)
    end

    def transform_value_to_api_name(field_name, field_value, trigger_type, marked_field_api_name, event: false)
      populate_integer_field(marked_field_api_name, field_value)
      field_list = fields_based_on_type(trigger_type)
      case field_name
        when :source
          transform_source_value(field_value)
        when :status
          transform_status_value(field_value)
        when :workspace_id, :workspace_ids
          transform_workspace(field_value)
        when :requested_parent_catalog_item, :requested_parent_catalog_category, :reporting_manager_id, :department_ids
          transform_lookup_value(field_name, field_value[:id], trigger_type)
        when *lookup_class_mapper(trigger_type).keys
          transform_lookup_value(field_name, field_value, trigger_type)
        when ->(name) { field_list.any? { |field| field.name.eql?(name.to_s) } }
          transform_field_value(field_name, field_value, trigger_type, event: event)
        else
          field_value
      end
    end

    def transform_workspace(field_value)
      workspace = Account.current.workspaces_from_cache_by_display_ids[field_value.to_i]
      return field_value unless workspace
      workspace.api_name
    end

    def transform_lookup_value(field_name, field_value, trigger_type, class_name = nil)
      class_name = lookup_class_mapper(trigger_type)[field_name].to_s if class_name.nil?
      class_obj = ActiveRecord::Base.const_get(class_name)
      lookup_object = class_obj.find_by(id: field_value)
      construct_dependency(lookup_object, field_value, class_obj.new.safe_send(:configuration_name))  # call framework transformer method
    end

    def transform_custom_object(data_source, field_value)
      bo_id = data_source[3..-1].to_i
      bo = Account.current.business_objects.find_by(id: bo_id)
      bo_api_name = construct_dependency(bo, bo_id, :BusinessObjectConfiguration)
      Rails.logger.info("message = Custom Object data source in survey trigger resolved to blank api_name | api_name = #{bo_api_name.inspect}") if bo_api_name.blank?
      field_value[:value]
    end

    def get_lookup_field_value(class_name, field_value)
      class_name.eql?(Constants::TICKET_FIELD_LOOKUP_CLASS_MAPPER[:location_id].to_s) ? field_value : field_value[:id]
    end

    def transform_event_dependent_field_value(field, field_value, trigger_type, event)
      event ? transform_picklist_id(field, field_value, trigger_type) : transform_picklist_value(field, field_value, trigger_type)
    end

    def transform_custom_lookup_value(field, field_name, field_value, trigger_type)
      return transform_custom_object(field.data_source, field_value) if field.data_source.to_s.starts_with?('bo_')
      class_name = LookupFields::Constants::DATA_SOURCE_CLASSES[field.data_source]
      transform_lookup_value(field_name, get_lookup_field_value(class_name, field_value), trigger_type, class_name)
    end

    def transform_field_value(field_name, field_value, trigger_type, event: false)
      field = fields_based_on_type(trigger_type).detect { |field| field.name.eql?(field_name.to_s) }
      if field.api_name.eql?('major_incident_type')
        transform_event_dependent_field_value(field, field_value, trigger_type, event)
      elsif %w(custom_multi_select_dropdown custom_dropdown).include?(field.field_type.to_s)
        transform_picklist_value(field, field_value, trigger_type)
      elsif %w(custom_lookup custom_multi_lookup).include?(field.field_type.to_s)
        transform_custom_lookup_value(field, field_name, field_value, trigger_type)
      elsif field.name.eql?('ticket_type')
        transform_picklist_id(field, field_value, trigger_type)
      else
        field_value
      end
    end

    def transform_picklist_value(field, field_value, trigger_type)
      matched_picklist = picklist_based_on_type(trigger_type, field).detect { |choice| choice.value.to_s.eql?(field_value.to_s) }
      construct_dependency(matched_picklist, field_value, picklist_configuration_based_on_type(trigger_type))  # call framework transformer method
    end

    def transform_picklist_id(field, field_value, trigger_type)
      matched_picklist = picklist_based_on_type(trigger_type, field).detect { |choice| choice.id.to_s.eql?(field_value.to_s) }
      construct_dependency(matched_picklist, field_value, picklist_configuration_based_on_type(trigger_type))  # call framework transformer method
    end

    def transform_source_value(field_value)
      source = Workspace.current.ticket_sources_from_cache.detect { |source| source.choice_id.eql?(field_value.to_i) }
      construct_dependency(source, field_value, :TicketSourceChoiceConfiguration)  # call framework transformer method
    end

    def transform_status_value(field_value)
      status = Account.current.ticket_statuses.detect { |status| status.status_id.eql?(field_value.to_i) }
      construct_dependency(status, field_value, :TicketStatusChoiceConfiguration)  # call framework transformer method
    end
  end
end
