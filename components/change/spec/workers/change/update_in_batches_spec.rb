# frozen_string_literal: true
RSpec.describe Change::UpdateInBatches do
  include Itil::ChangeHelper

  it 'should update all records in batches for esm account without condition' do
    workspace = @account.workspaces.create(name: 'Workspace2', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it])
    workspace.make_current
    changes = []
    10.times { changes << create_change({ workspace_id: workspace.display_id }) }
    updates_hash = { is_escalated: true, escalation_level: Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX }
    args = { current_tenant: { class: workspace.class.name, id: workspace.id }, updates_hash: updates_hash }
    described_class.new.perform(args)
    changes.each(&:reload)
    expect(changes.map(&:is_escalated).uniq).to eq([true])
    expect(changes.map(&:escalation_level).uniq).to eq([Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX])
  end

  it 'should update all records in batches for esm account with condition' do
    workspace = @account.workspaces.create(name: 'Workspace2', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it])
    workspace.make_current
    changes = []
    10.times { changes << create_change({ workspace_id: workspace.display_id }) }
    non_matching_changes = []
    10.times { non_matching_changes << create_change({ workspace_id: workspace.display_id, change_type: Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:standard] }) }
    updates_hash = { is_escalated: true, escalation_level: Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX }
    conditions = "change_type='#{Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:minor]}'"
    args = { current_tenant: { class: workspace.class.name, id: workspace.id }, updates_hash: updates_hash, conditions: conditions }
    described_class.new.perform(args)
    changes.each(&:reload)
    expect(changes.map(&:is_escalated).uniq).to eq([true])
    expect(changes.map(&:escalation_level).uniq).to eq([Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX])
    non_matching_changes.each(&:reload)
    expect(non_matching_changes.map(&:is_escalated).uniq).to eq([false])
    expect(non_matching_changes.map(&:escalation_level).uniq).to eq([nil])
  end
end
