# frozen_string_literal: true

module SandboxManagement
  class ChangeRiskValueTransformer < ItilBusinessRule::Services::InstanceManagement::ConfigExport::ValueTransformer
    SANDBOX_LOOKUP_FIELD_NAME = {
      requester: :requester_id,
      requester_email: :requester_id
    }.freeze

    private

    def transform_value_to_api_name(field_name, field_value, type, evaluate_on)
      lookup_sym = SANDBOX_LOOKUP_FIELD_NAME.fetch(field_name.to_sym, field_name.to_sym)

      case lookup_sym
      when :status
        context.transform_status_value(field_value)
      when :workspace_id, :workspace_ids
        transform_workspace(field_value)
      when ->(_name) { field_exists?(field_name) }
        transform_custom_field_value(field_name, field_value, type, evaluate_on)
      when *ItilBusinessRule::InstanceManagement::Constants::LOOKUP_CLASS_MAPPER.keys
        transform_lookup_value(lookup_sym, field_value)
      else
        field_value
      end
    end

    def find_matching_choice(field, field_value, type)
      column = context.choice_column(field, type)
      choices = context.field_picklists(field)
      return nil if choices.blank?

      list = choices.respond_to?(:to_a) ? choices.to_a : Array(choices)
      columns = [column, :id, :value, :display_id].compact.uniq
      columns.each do |col|
        list.each do |choice|
          next unless choice.respond_to?(col)
          return choice if choice.safe_send(col).to_s == field_value.to_s
        end
      end
      nil
    end

    def field_exists?(field_name)
      find_field_by_name(field_name).present?
    end

    def find_field_by_name(field_name)
      if context.respond_to?(:find_field_by_export_name)
        field = context.find_field_by_export_name(field_name)
        return field if field.present?
      end
      context.fields_based_on_type.detect { |field| field.name.to_s == field_name.to_s }
    end
  end
end
