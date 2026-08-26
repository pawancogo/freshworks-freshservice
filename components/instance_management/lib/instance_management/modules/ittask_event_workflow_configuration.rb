# frozen_string_literal: true

module InstanceManagement
  module Modules
    class IttaskEventWorkflowConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::WorkflowImportConcern

      attr_accessor :parent_entity

      def import(data, api_name, model_hash, import_options = {})
        additional_config = YAML.safe_send(:load, model_hash.dig(:additional_config))
        self.parent_entity = Va::TaskWfAutomationDefinition::TASK_PARENT[additional_config[:task_parent_id]]
        super
      end

      def module_name
        :ittask
      end

      def field_column_name(field)
        field.is_a?(Helpdesk::TicketField) ? field.prefered_col_name : field.column_name
      end

      def field_choice_module_type
        case evaluate_on&.to_sym
        when :ticket, :parent_ticket
          :TicketPicklistConfiguration
        when :problem, :parent_problem
          :ProblemPicklistConfiguration
        when :change, :parent_change
          :ChangePicklistConfiguration
        when :release, :parent_release
          :ReleasePicklistConfiguration
        else
          'Itil::ItTaskFormFieldChoiceConfiguration'.to_sym
        end
      end

      def module_fields_list
        case evaluate_on&.to_sym
        when :ticket, :parent_ticket
          Workspace.current.all_ticket_fields_from_cache
        when :problem, :parent_problem
          Workspace.current.all_problem_fields_from_cache
        when :change, :parent_change
          Workspace.current.all_change_fields_from_cache
        when :release, :parent_release
          Workspace.current.all_release_fields_from_cache
        else
          Task::TaskFormHelper.task_form_fields(Account.current, parent_entity)
        end
      end

      def resolve_status_value(field_value)
        case evaluate_on.to_s
        when 'ticket', 'parent_ticket'
          Account.current.ticket_statuses.detect { |status| status.api_name.eql?(field_value.to_s) }&.status_id || field_value
        when 'problem', 'parent_problem'
          Account.current.problem_statuses.detect { |status| status.api_name.eql?(field_value.to_s) }&.status_id || field_value
        when 'change', 'parent_change'
          Account.current.change_statuses.detect { |status| status.api_name.eql?(field_value.to_s) }&.status_id || field_value
        when 'release', 'parent_release'
          Account.current.release_statuses.detect { |status| status.api_name.eql?(field_value.to_s) }&.status_id || field_value
        else
          status_field = module_fields_list.detect { |field| field.name.eql?('status') }
          status_ch = status_field.choices.find { |choice| choice.api_name.eql?(field_value) }
          status_ch&.id || field_value
        end
      end

      def resolve_field_value(field_value, field_name)
        return super unless evaluate_on.eql?('task')
        return field_value if field_value.blank?
        field = module_fields_list.detect { |field| field.api_name.eql?(field_name.to_s) }
        raise InstanceManagement::Exceptions::MissingDependencyException.new("Task field not found in target account : #{field_name.to_s}") if field.blank?

        return field_value unless field && field.field_type.to_sym.eql?(:custom_dropdown)
        field_ch = field.choices.find { |choice| choice.api_name.eql?(field_value) }
        field_ch&.id || InstanceManagement::Constants::NEGATIVE_ONE
      end

      def resolve_value_from_api_name(field_value, field_name, entity_field)
        return super unless evaluate_on.eql?('task')
        task_field = module_fields_list.find { |field| field.api_name.eql?(field_name.to_s) }
        field_name = task_field.name.to_sym if task_field.present? && task_field.name.in?(%w(group_id owner_id status))
        super(field_value, field_name, entity_field)
      end

      private

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/task_automators/#{model.id}"
      end
    end
  end
end
