# frozen_string_literal: true

require 'spec_helper'

# FS-300864: ittask action path resolving task-form CF labels via
# `custom_field_type_and_label_for_module`. Kept out of
# `workflow_action_central_methods_spec.rb` (file > 60s threshold).
describe Itil::WorkflowActionCentralMethods, type: :unit do
  setup :activate_authlogic
  include TicketHelper
  include WorkflowsHelper
  include WorkspaceHelper
  include Itil::WorkflowActionCentralMethods
  include Itil::WorkflowNodeCentralMethods
  include Itil::ItilModuleHelper
  include Itil::ChangeHelper
  include Itil::BoLegoHelper

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  def account
    Account.current
  end

  # Same as FS-300864 block in workflow_node_central_methods_spec — TASK_PARENT keys are integers.
  def stub_integer_task_parent_on_workflow!(workflow)
    cfg = workflow.additional_config || {}
    h = cfg.respond_to?(:with_indifferent_access) ? cfg.with_indifferent_access : cfg
    pid = h[:task_parent_id] || h['task_parent_id']
    return workflow if pid.blank?

    allow(workflow).to receive(:additional_config).and_return(h.merge(task_parent_id: pid.to_i))
    workflow
  end

  it 'resolves custom field label for ittask workflow actions on task target' do
    workflow = stub_integer_task_parent_on_workflow!(
      create_workflow({ account_id: @account.id, module_id: 6, additional_config: { task_parent_id: 1 }, name: 'Task wf action cf label' })
    )
    allow_any_instance_of(Itil::WorkflowNodeCentralMethods).to receive(:workflow_id).and_return(workflow.id)
    task_cf = double('ItTaskFormField', name: 'cf_action_audit', column_name: 'cf_action_audit', field_type: :custom_text, label: 'Task CF Action Label')
    allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([task_cf])
    @module_type = :ittask
    instance_variable_set(:@workflow, workflow)
    ft, lbl = custom_field_type_and_label_for_module('cf_action_audit')
    expect(ft.to_s).to eq('custom_text')
    expect(lbl.to_s).to eq('Task CF Action Label')
  end
end
