# frozen_string_literal: true

module ActivitiesLog
  module Transformers
    module Modules
      module LoopBlockNodesTransformer
        def workflow_loop_block_create(changes)
          node_initialise(changes, :create)
          get_loop_block_title
          @humanized_changes[:sub_contents] ||= []
          transform_changes_for_loop_block
          get_linkage_info(:create, :loop_block)
          get_next_node_linkage_on_create(:loop_block)
          node_name = @changes.delete(:name)
          get_node_name(node_name, 'loop_block')
          node_description = @changes.dig("workflow_changes", "description")
          get_node_description(node_description, 'loop_block')
          @humanized_changes
        end

        def get_loop_block_title
          @humanized_changes[:content] = loop_block_trans("#{@operation}.title", {loop_block_name: @properties[:node_name]&.strip })
        end

        def loop_block_trans(key, options = {})
          I18n.t("audit_log.workflow.loop_block.#{key}", **options)
        end

        def workflow_loop_block_update(changes)
          node_initialise(changes, :update)
          get_loop_block_title
          @humanized_changes[:sub_contents] ||= []
          node_name = @changes.delete(:name)
          get_node_name(node_name, 'loop_block')
          node_description = @changes.dig("workflow_changes", "description")
          get_node_description(node_description, 'loop_block')
          @humanized_changes
        end

        def workflow_loop_block_destroy(changes)
          node_initialise(changes, :destroy)
          @humanized_changes[:sub_contents] ||= []
          get_linkage_info(:delete, :loop_block)
          get_loop_block_title
          @humanized_changes
        end

        def transform_changes_for_loop_block
          @humanized_changes[:sub_contents] << loop_block_trans('create.loop_type', { loop_type: loop_block_trans("create.#{@properties.dig(:loop_block, :type)}") })
          @humanized_changes[:sub_contents] << loop_block_trans("create.#{@properties.dig(:loop_block, :type)}_content.data_source", { loop_data_source: @properties.dig(:loop_block, :data_source) }) if @properties.dig(:loop_block, :type) == "for_loop"
          @humanized_changes[:sub_contents] << loop_block_trans("create.#{@properties.dig(:loop_block, :type)}_content.number_of_iteration", { loop_iteration_count: @properties.dig(:loop_block, :attempts) }) if @properties.dig(:loop_block, :type) == "do_while_loop"
          @humanized_changes[:sub_contents] << loop_block_trans("create.#{@properties.dig(:loop_block, :type)}_content.execution_interval", { loop_execution_interval: @properties.dig(:loop_block, :interval) }) if @properties.dig(:loop_block, :type) == "do_while_loop"
        end
      end
    end
  end
end
