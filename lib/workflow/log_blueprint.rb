# frozen_string_literal: true
class Workflow::LogBlueprint < ApplicationBlueprint
  view :skeleton do
    excludes :created_at, :updated_at
    fields :id, :workflow_id, :workflow_title, :workflow_type, :node_id, :node_details, :node_label,
           :node_context_data, :timestamp, :source, :source_type, :seq, :message, :status, :node_type
    field :workspace_id
    field :subflow, if: -> (_obj, _item) { Account.current.er_subflows? }
    field :subflow_id, if: -> (_obj, _item) { Account.current.er_subflows? }
    field :subflow_title, if: -> (_obj, _item) { Account.current.er_subflows? }

    field :loop_block, if: -> (_obj, _item) { Account.current.er_wf_loop_node? }
    field :loop_block_id, if: -> (_obj, _item) { Account.current.er_wf_loop_node? }
    field :loop_block_title, if: -> (_obj, _item) { Account.current.er_wf_loop_node? }
  end
end
