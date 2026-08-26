# frozen_string_literal: true

module SandboxManagement
  class TicketAssignmentPolicyConfiguration < ::SandboxManagement::Configuration
    def scoper
      Workspace.current.assignment_policies
               .where(module_type: :ticket)
               .order(position: :asc)
    end

    def export
      IntelligentAssignment::PolicyBlueprint.render_as_hash(model, view: :config_export)
    end

    def pre_import_hook(model_data)
      transform_conditions(model_data[:data][:conditions])
      model_data
    end

    def find_model_instance(_model_class, config, workspace_id)
      Workspace.current.assignment_policies.find_by(
        workspace_id: workspace_id,
        api_name: config.entity_api_name,
        module_type: :ticket
      )
    end

    # -------------------------
    # Condition Transformation
    # -------------------------
    def transform_conditions(condition_data)
      condition_data.each_value do |conditions|
        conditions.each { |condition| transform_condition(condition) }
      end
    end

    def transform_condition(condition)
      condition[:name]  = resolve_field_name(condition)  if condition[:name].is_a?(Integer)
      condition[:value] = resolve_field_value(condition) if condition.key?(:value)
      condition
    end

    # -------------------------
    # Field Name Resolution
    # -------------------------
    def resolve_field_name(condition)
      field_id = condition[:name]

      field = if condition[:evaluate_on] == "requester"
        Account.current.contact_form.contact_fields_from_cache.find { |f| f.id == field_id }
              else
                Workspace.current.all_ticket_fields_from_cache.find { |f| f.id == field_id }
      end

      if condition[:field_type].in?(%w[custom_multi_select_dropdown custom_lookup custom_multi_lookup])
        field&.prefered_ff_col
      else
        field&.name
      end
    end

    # -------------------------
    # Field Value Resolution
    # -------------------------
    def resolve_field_value(condition)
      case condition[:name]
      when "source" then resolve_source_value(condition[:value])
      when "status" then resolve_status_value(condition[:value])
      else
        resolve_by_field_type(condition)
      end
    end

    def resolve_by_field_type(condition)
      case condition[:field_type]
      when "custom_multi_select_dropdown" then resolve_multi_select_dropdown_value(condition)
      when "custom_lookup", "custom_multi_lookup" then resolve_lookup(condition)
      else
        normalize_value(condition[:value])
      end
    end

    def resolve_multi_select_dropdown_value(condition)
      field = Workspace.current.all_ticket_fields_from_cache.find do |f|
        f.prefered_ff_col.eql?(condition[:name])
      end

      condition[:value].map do |v|
        field&.picklist_values&.detect { |choice| choice.id == v }&.display_id.to_s
      end
    end

    # -------------------------
    # Lookup Handling
    # -------------------------
    def resolve_lookup(condition)
      condition[:data_source] = "bo_#{condition[:data_source]}" if condition[:data_source].is_a?(Integer)
      normalize_value(condition[:value])
    end

    # -------------------------
    # Helpers
    # -------------------------
    def normalize_value(value)
      case value
      when Integer then value.to_s
      when Array   then value.map(&:to_s)
      else value
      end
    end

    def resolve_source_value(field_value)
      Workspace.current.ticket_sources_from_cache
               .detect { |src| src.id.eql?(field_value) }
               &.choice_id.to_s
    end

    def resolve_status_value(field_value)
      Account.current.ticket_status_values_from_cache
             .detect { |status| status.id.eql?(field_value) }
             &.status_id.to_s
    end
  end
end
