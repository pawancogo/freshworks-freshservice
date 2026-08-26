# frozen_string_literal: true

module ActivitiesLog
  module Transformers
    module Modules
      module SubflowNodesTransformer
        def workflow_subflow_create(changes)
          node_initialise(changes, :create)
          get_subflow_title
          @humanized_changes[:sub_contents] ||= []
          get_linkage_info(:create, :subflow)
          transform_changes_for_subflow
          get_next_node_linkage_on_create(:subflow)
          @humanized_changes
        end

        def get_subflow_title
          @humanized_changes[:content] = subflow_trans("#{@operation}.subflow_title", {subflow_name: @properties[:node_name]&.strip })
        end

        def subflow_trans(key, options = {})
          I18n.t("audit_log.workflow.subflow.#{key}", **options)
        end

        def workflow_subflow_update(changes)
          node_initialise(changes, :update)
          get_subflow_title
          @humanized_changes[:sub_contents] ||= []
          transform_changes_for_subflow
          @humanized_changes
        end

        def workflow_subflow_destroy(changes)
          node_initialise(changes, :destroy)
          @humanized_changes[:sub_contents] ||= []
          get_linkage_info(:delete, :subflow)
          get_subflow_title
          @humanized_changes
        end

        def transform_changes_for_subflow
          @changes[:mappings].each do |key, mapping|
            old_value = mapping[:value][0]
            new_value = mapping[:value][1]
            if old_value.nil? && new_value != ''
              @humanized_changes[:sub_contents] << subflow_trans('create.mapped_value', {key: key, value: new_value})
            elsif old_value != new_value
              @humanized_changes[:sub_contents] << subflow_trans('update.mapped_value', {key: key, new_value: new_value, old_value: old_value})
            end
          end
        end
      end
    end
  end
end
