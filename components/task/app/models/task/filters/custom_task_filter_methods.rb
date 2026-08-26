# frozen_string_literal: true
module Task
  module Filters
    module CustomTaskFilterMethods
      include Task::FilterConstants
      include Task::ApiTasksContants

      def get_module_name
        :it_task
      end

      def task_filter_custom_fields(parent_form_id)
        return [] unless  FormService::Constants::ID_TO_TASK_FORM_MAP.key?(parent_form_id)
        taskable_form = Account.current.send("#{FormService::Constants::FORM_MODULES.key(parent_form_id)}_form")
        taskable_form.supported_custom_fields_in_filtering
      end

      def custom_fld_name_with_model(fld_name)
        "itil_task_field_data.#{fld_name}"
      end

      def get_container_from_field(task_fld)
        case task_fld.field_type
        when :custom_dropdown
          'dropdown'
        when :custom_date
          'time'
        when :custom_checkbox
          'boolean'
        end
      end

      def handle_special_values(condition, params)
        fld_name = fetch_condition_type(condition)
        values = condition.container.value.split(','.freeze)
        return unless fld_name && (values.include?('0') || fld_name.eql?(:taskable_type) || fld_name.eql?(:workspace))
        @condition = condition
        new_values = handle_default_field_values(fld_name, values)
        values.delete('0')
        new_values += values
        condition.container.values[0] = new_values.join(','.freeze)
      end

      def fetch_condition_type(condition)
        key = condition.key.to_s
        case
        when key.include?('parent_owner_id'.freeze), key.include?('owner_id'.freeze)
          :user
        when key.include?('group_id'.freeze), key.include?('parent_group_id'.freeze)
          :group
        when key.include?('workspace_id'.freeze), key.include?('parent_workspace_id'.freeze)
          :workspace
        when key.include?('taskable_type')
          :taskable_type
        when key.include?('status')
          :status
        end
      end

      def handle_default_field_values(fld_name, fld_value)
        values = []
        case fld_name
        when :user
          values = [User.current.id]
        when :group
          values = User.current.agent_groups.pluck(:group_id)
        when :workspace
          # User won't have access to task workspace but might have access to parent entity workspace, hence all workspaces are included during filtering.
          values = fld_value.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s) ? Account.current.workspaces_from_cache.visible.map(&:display_id) : fld_value
        when :taskable_type
          values = fld_value.include?('0') ? parent_mapping_id_by_model.values : [parent_mapping_id_by_model[fld_value.first.to_i]]
        when :status
          parent_mod_id = @condition.container.field_options.dig(:parent_id)
          parent_mods = (parent_mod_id == FILTER_ALL_PARENT_TYPES) ? parent_mapping_id_by_key.values : [parent_mapping_id_by_key[parent_mod_id]]
          values = parent_mods.each_with_object([]) { |parent, result| result.concat(Task::Status.fetch_unresolved_status_ids(parent)) }
        end
        values.presence || ['-2']
      end
    end
  end
end
