# frozen_string_literal: true

module Task
  module TaskFiltersHelper

    def task_default_parent_dropdown_fields
      Task::FilterConstants::TASK_DEFAULT_PARENT_DROPDOWN_FIELDS_KEYS.map { |f| f.merge(name: I18n.t(f[:name_key])).except(:name_key) }
    end

    def task_default_dropdown_fields
      Task::FilterConstants::TASK_DEFAULT_DROPDOWN_FIELDS_KEYS.map { |f| f.merge(name: I18n.t(f[:name_key])).except(:name_key) }
    end

    def parent_field_labels
      Hash[task_default_parent_dropdown_fields.map { |field| [field[:value], field[:name]] }]
    end

    # Fetch task category fields based on filter_id's parent module
    def fetch_task_parent_module_fields(filter_id)
      parent_module = determine_task_parent_module(filter_id)
      return [] if parent_module.blank? || parent_module.eql?(:projects)
      fetch_task_parent_module_dropdown_fields(parent_module)
    end

    # Determines the parent module (ticket/problem/change/release) from filter_id
    def determine_task_parent_module(filter_id)
      case filter_id.to_s
      when /ticket/
        :ticket
      when /problem/
        :problem
      when /change/
        :change
      when /release/
        :release
      else
        # For custom filters, get parent type from filter's query_hash
        if filter_id.to_s.match?(/^\d+$/)
          filter = Account.current.task_custom_filters.find_by(id: filter_id.to_i)
          return nil unless filter
          filter.extract_parent_module_from_conditions
        end
      end
    end

    # Fetch task category fields based on parent module
    def fetch_task_parent_module_dropdown_fields(parent_module)
      msp = Account.current.msp?
      workspace_label = msp ? I18n.t('clients.client') : I18n.t('dashboard.widget.task.workspace')
      workspace_field = { value: 'workspace_id', name: workspace_label, default: true }

      default_fields = task_default_dropdown_fields + [workspace_field]
      default_fields += msp ? task_default_parent_dropdown_fields.reject { |f| f[:value] == 'parent_workspace_id' } : task_default_parent_dropdown_fields

      default_fields + task_form_custom_dropdown_fields(parent_module)
    end

    # Get dropdown fields from task form (only custom fields)
    def task_form_custom_dropdown_fields(parent_module)
      Account.current.task_fields_from_cache(parent_module)
        .filter_map { |field| { value: field.name, name: field.label, default: field.default } if field.custom && field.field_type == :custom_dropdown }
    end
  end
end
