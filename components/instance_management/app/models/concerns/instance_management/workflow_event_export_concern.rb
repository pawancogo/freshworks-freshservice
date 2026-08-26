# frozen_string_literal: true

module InstanceManagement
  module WorkflowEventExportConcern
    extend ActiveSupport::Concern

    def transform_event(event_hash)
      return event_hash if event_hash[:data].blank?
      event_data = event_hash.dig(:data, :events)
      return event_hash if event_data.blank?
      transform_event_data(event_data, false)
      trasform_event_performer(event_hash.dig(:data, :performer))
      event_hash
    end

    def transform_event_data(event_data, custom_nested_field)
      event_data.each do |e_data|
        transform_event_nested_fields(e_data) if e_data[:field_type].in?(%w[default_category nested_field])
        self.entity_field = entity_field_value_for_event(e_data, custom_nested_field)
        if e_data[:field_type].eql?('default_category')
          e_data[:name] = tranform_default_category_name(e_data[:name])
        else
          e_data[:name] = transform_event_field_name(e_data[:name], entity_field)
        end
        fn_wm, _ = ::InstanceManagement::Utils.test_resolve_static_field(e_data[:name])
        fn_sym = fn_wm.to_sym
        e_data[:to] = transform_value(e_data[:to], fn_sym) if e_data[:to].present?
        e_data[:from] = transform_value(e_data[:from], fn_sym) if e_data[:from].present?
        e_data[:value] = transform_value(e_data[:value], fn_sym) if e_data[:value].present?
        self.entity_field = nil
      end
    end

    # need to add changes for config item
    def transform_event_field_name(field_name, transform_name)
      transform_name || (return ::InstanceManagement::Utils.apply_not_transformed_mark(field_name))
      model = fields_list.detect { |field| field_column_name(field).eql?(field_name) }
      model.blank? && (return ::InstanceManagement::Utils.apply_not_transformed_mark(field_name))
      construct_dependency(model)
    end

    def tranform_default_category_name(field_name)
      model = fields_list.detect { |field| field.name.eql?(field_name) }
      model.blank? && (return ::InstanceManagement::Utils.apply_not_transformed_mark(field_name))
      construct_dependency(model)
    end

    def transform_event_nested_fields(e_data)
      Va::WfAutomationDefinition::NESTED_EVENTS_SEPERATION.each do |nested_k|
        transform_event_data(e_data[nested_k], e_data[:field_type].eql?('nested_field'))
      end
    end

    def trasform_event_performer(performers)
      return if performers&.dig("members").blank?
      performers["members"] = transform_value(performers["members"], :user_id)
      performers
    end

    def entity_field_value_for_event(e_data, custom_nested_field)
      e_data[:field_type].present? || custom_nested_field || customizable_default_field(e_data[:name])
    end
  end
end
