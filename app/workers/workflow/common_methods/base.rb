# frozen_string_literal: true

module Workflow
  module CommonMethods
    module Base
      include Enrichment::ActivityServices::Helper

      def event_type
        additional_config&.[](:type)
      end

      def node_type(curr_node)
        return :subflow_def if Workflow::SubflowDef::TYPES[:subflow] == curr_node.to_i
        Workflow::WORKFLOW_CONSTANTS.each do |key, val_range|
          return key if val_range.cover? curr_node.to_i
        end
        :subflow_def if Workflow::SubflowDef::TYPES.value?(curr_node.to_i)
      end

      %w(approval webrequest orchestration timer).each do |hidden_event_name|
        define_method "#{hidden_event_name}_event?" do
          additional_config&.dig(:type) == Helpdesk::Initializers::WfBase::SPECIAL_NODE_TYPES_BY_VALUE[hidden_event_name]
        end
      end

      def approved_or_rejected_event?(evaluate_on)
        special_type = additional_config[:type]
        field = Workflow::WfBase::SPECIAL_NODE_TYPES_BY_FIELD_NAME[special_type]
        unless Workflow::WorkflowNode::HIDDEN_EVENT_NODES.include?(field.to_sym)
          value = get_approval_status(evaluate_on, field)
          Rails.logger.info "Approval event status: #{value} for workflow: #{workflow_id} for event: #{id}"
          return (field == :approval_status && value.in?(Itil::Approval::APPROVED_OR_REJECTED))
        end
        false
      end

      def next_node(curr_node)
        flow[curr_node]
      end

      def collect_action_changes(act_on, actions_performed, workflow, action_changes, type, assoc_activity = false)
        hsh = {
          automation: {
            type: type,
          },
          rule: {
            id: workflow.id,
            name: workflow.transformed_name,
            workspace_id: workflow.workspace_id,
            properties: {
              current_event_name: label
            },
            changes: parse_system_changes(action_changes, act_on, actions_performed)
          }
        }
        hsh[:rule][:properties].update(waiting_event_names(act_on, workflow)) unless assoc_activity
        hsh
      end

      def waiting_event_names(act_on, workflow)
        event_id = @next_event&.id
        hsh = {}
        if event_id.present?
          label = workflow.events.find(event_id).try(:label)
          hsh.update({ waiting_event_names: [label] })
        end
        hsh
      end

      def set_action_change (key, change)
        @action_changes ||= {}
        @action_changes[key] ||= []
        if change.kind_of?(Array)
          @action_changes[key].concat(change)
        else
          @action_changes[key].push(change)
        end
      end

      def get_approval_status(evaluate_on, field)
        Account.current.parallel_approvals? ? get_approval_sets_resumption_status(evaluate_on) : evaluate_on.safe_send("#{field}")
      end

      def get_approval_sets_resumption_status(evaluate_on)
        # In the context of parallel approvals, when workflow resumes from approval event, then approval_sets_resumption_status will be set
        # But adding the following check to ensure, workflow is halted.
        if approval_sets_resumption_status.nil?
          Rails.logger.error("approval_sets_resumption_status is nil for account_id: #{Account.current.id} wf_jid: #{Current.wf_jid} entity: #{evaluate_on.id}")
          return ::Approval::Record::Base::APPROVAL_STATUS_ID_BY_KEY[:requested]
        end
        approval_sets_resumption_status
      end

      def track_changes?(_object)
        return (_object.taskable_type.eql?('Helpdesk::Ticket') || _object.taskable_type.eql?('Itil::Change') || _object.taskable_type.eql?('Itil::Problem')) if _object.is_a?(Itil::ItTask)
        (_object.is_a?(Helpdesk::Ticket) || _object.is_a?(Itil::Change) || _object.is_a?(Itil::Problem)) || _object.is_a?(Cmdb::ConfigItem)
      end
    end
  end
end
