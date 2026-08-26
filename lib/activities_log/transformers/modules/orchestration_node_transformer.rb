# frozen_string_literal: true
module ActivitiesLog
  module Transformers
    module Modules
      module OrchestrationNodeTransformer
        def workflow_orchestration_create(changes)
          node_initialise(changes, :create)
          get_orchestration_title
          @humanized_changes[:sub_contents] ||= []
          get_linkage_info(:create, :orchestration)
          app_name = @changes.delete(:name)
          tranform_orch_changes
          get_node_name(app_name, 'orchestration')
          get_next_node_linkage_on_create(:orchestration)
          @humanized_changes
        end

        def workflow_orchestration_update(changes)
          node_initialise(changes, :update)
          return {} if @changes.blank?
          get_orchestration_title
          @humanized_changes[:sub_contents] ||= []
          app_name = @changes.delete(:name)
          tranform_orch_changes
          get_node_name(app_name, 'orchestration')
          @humanized_changes
        end

        def workflow_orchestration_destroy(changes)
          node_initialise(changes, :destroy)
          @humanized_changes[:sub_contents] ||= []
          get_linkage_info(:delete, :orchestration)
          @humanized_changes
        end

        def tranform_orch_changes
          @changes = @changes.symbolize_keys
          @changes.each do |attribute, value|
            if @operation == :create && value[1].present?
              trans_hsh = { value: value[1] }
            elsif @operation == :update && value[0] != value[1]
              trans_hsh = {old_value: value[0], new_value: value[1]}
            end
            next if trans_hsh.blank?
            @humanized_changes[:sub_contents] << I18n.t("audit_log.workflow.orchestration.node.#{@operation}.#{attribute}", **trans_hsh)
          end
        end

        def get_orchestration_title
          @humanized_changes[:content] = orchestration_trans("#{@operation}.orchestration_title", {orchestration_title: @properties[:node_name]&.strip })
        end

        def orchestration_trans(key, options = {})
          I18n.t("audit_log.workflow.orchestration.#{key}", **options)
        end
      end
    end
  end
end
