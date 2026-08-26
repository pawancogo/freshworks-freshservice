# frozen_string_literal: true

module ActivitiesLog
  module Transformers
    module Modules
      module SubflowDefsTransformer
        def workflow_subflow_def_create(changes)
          node_initialise(changes, :create)
          get_subflow_def_create_title
          @humanized_changes[:sub_contents] ||= []
          transform_changes_for_subflow_def
          @humanized_changes
        end

        def exit_condition_title(name_changes)
          operation = (name_changes && name_changes[0].nil?) ? 'create' : 'update'
          @humanized_changes[:content] = subflow_def_trans("#{operation}.exit_condition_title", { condition_title: @properties.dig(:loop_data, :condition, :label) })
        end

        def workflow_subflow_def_update(changes)
          node_initialise(changes, :update)
          return if @changes.empty?
          @humanized_changes[:sub_contents] ||= []
          if @properties[:wf_node] == Workflow::SubflowDef::TYPES[:subflow]
            get_subflow_def_update_title
            transform_changes_for_subflow_def
          elsif @properties[:wf_node] == Workflow::SubflowDef::TYPES[:do_while_loop]
            @changes = @changes[:exit_condition]
            name_changes = @changes.dig(:name)
            process_condition_update
            exit_condition_title(name_changes)
          end
          @humanized_changes
        end

        def get_subflow_def_update_title
          change = @changes.key?(:input_data) ? 'inputs' : 'outputs'
          @humanized_changes[:content] = subflow_def_trans("#{@operation}.subflow_def_#{change}_title")
        end

        def get_subflow_def_create_title
          key = 'subflow_def_title'
          key = 'subflow_def_clone_title' if @changes.key?(:input_data) && @changes.key?(:output_data) && @changes[:output_data].keys.length > 1
          @humanized_changes[:content] = subflow_def_trans("#{@operation}.#{key}")
        end

        def subflow_def_trans(key, options = {})
          I18n.t("audit_log.workflow.subflow_def.#{key}", **options)
        end

        def parse_removed_keys(removed_keys, type)
          removed_keys.each do |key|
            @humanized_changes[:sub_contents] << subflow_def_trans("node.removed_#{type}", {key: key })
          end
        end

        def parse_data_for_create(key, new_value, new_type, type)
          hash = {
            type: new_type,
            key: key
          }
          hash[:value] = new_value if type == 'output'
          @humanized_changes[:sub_contents] << subflow_def_trans("node.added_#{type}", hash)
        end

        def parse_data_for_update(key, type, old_value, new_value, old_type, new_type)
          hash = {
            old_type: old_type,
            new_type: new_type,
            key: key
          }
          hash[:old_value] = old_value if type == 'output'
          hash[:new_value] = new_value if type == 'output'
          if old_type != new_type && (type == 'output' && old_value != new_value)
            @humanized_changes[:sub_contents] << subflow_def_trans('node.modified_type_and_value', hash)
          elsif old_type != new_type
            @humanized_changes[:sub_contents] << subflow_def_trans('node.modified_type', hash)
          elsif type == 'output' && old_value != new_value
            @humanized_changes[:sub_contents] << subflow_def_trans('node.modified_value', hash)
          end
        end

        def parse_data(data, type)
          data.each do |key, mapping|
            if mapping.key?(:type_label)
              old_type = mapping[:type_label][0]
              new_type = mapping[:type_label][1]
            else
              old_type = Workflow::SubflowDef::DATA_TYPES.invert[mapping[:type][0]]&.capitalize
              new_type = Workflow::SubflowDef::DATA_TYPES.invert[mapping[:type][1]]&.capitalize
            end
            if type == 'output'
              old_value = mapping[:value][0]
              new_value = mapping[:value][1]
            end
            if old_type.blank?
              parse_data_for_create(key, new_value, new_type, type)
            else
              parse_data_for_update(key, type, old_value, new_value, old_type, new_type)
            end
          end
        end

        def transform_changes_for_subflow_def
          input_data = @changes[:input_data]
          output_data = @changes[:output_data]
          input_removed_keys = input_data.delete :removed_keys unless input_data.nil?
          output_removed_keys = output_data.delete :removed_keys unless output_data.nil?
          parse_removed_keys(input_removed_keys, 'input') if input_data && input_removed_keys.any?
          parse_removed_keys(output_removed_keys, 'output') if output_data && output_removed_keys.any?
          parse_data(input_data, 'input') unless input_data.nil?
          parse_data(output_data, 'output') unless output_data.nil?
        end
      end
    end
  end
end
