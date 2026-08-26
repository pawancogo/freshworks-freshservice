# frozen_string_literal: true
RSpec.describe Problem::UpdateInBatches do
  include Itil::ProblemHelper

  it 'should update all records in batches for esm account without condition' do

    workspace = @account.workspaces.create(name: 'Workspace2', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it])
    workspace.make_current
    problems = []
    10.times { problems << create_problem({ workspace_id: workspace.display_id }) }
    updates_hash = { is_escalated: true, escalation_level: Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX }
    args = { current_tenant: { class: workspace.class.name, id: workspace.id }, updates_hash: updates_hash }
    described_class.new.perform(args)
    problems.each(&:reload)
    expect(problems.map(&:is_escalated).uniq).to eq([true])
    expect(problems.map(&:escalation_level).uniq).to eq([Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX])
  end

  it 'should update all records in batches for esm account with condition' do

    workspace = @account.workspaces.create(name: 'Workspace2', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it])
    workspace.make_current
    problems = []
    10.times { problems << create_problem({ workspace_id: workspace.display_id }) }
    non_matching_problems = []
    10.times { non_matching_problems << create_problem({ workspace_id: workspace.display_id, priority: Itil::ProblemConstants::PRIORITY_KEYS_BY_TOKEN[:medium] }) }
    updates_hash = { is_escalated: true, escalation_level: Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX }
    conditions = "priority='#{Itil::ProblemConstants::PRIORITY_KEYS_BY_TOKEN[:low]}'"
    args = { current_tenant: { class: workspace.class.name, id: workspace.id }, updates_hash: updates_hash, conditions: conditions }
    described_class.new.perform(args)
    problems.each(&:reload)
    expect(problems.map(&:is_escalated).uniq).to eq([true])
    expect(problems.map(&:escalation_level).uniq).to eq([Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX])
    non_matching_problems.each(&:reload)
    expect(non_matching_problems.map(&:is_escalated).uniq).to eq([false])
    expect(non_matching_problems.map(&:escalation_level).uniq).to eq([nil])
  end

  it 'should update all records in batches for esm account with condition and multiple updates' do

    workspace = @account.workspaces.create(name: 'Workspace2', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it])
    workspace.make_current
    problems = []
    10.times { problems << create_problem({ workspace_id: workspace.display_id }) }
    non_matching_problems = []
    10.times { non_matching_problems << create_problem({ workspace_id: workspace.display_id, priority: Itil::ProblemConstants::PRIORITY_KEYS_BY_TOKEN[:high] }) }
    updates_hash = { is_escalated: true, escalation_level: Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX, status: Itil::ProblemConstants::CLOSED }
    conditions = "priority='#{Itil::ProblemConstants::PRIORITY_KEYS_BY_TOKEN[:low]}'"
    args = { current_tenant: { class: workspace.class.name, id: workspace.id }, updates_hash: updates_hash, conditions: conditions }
    described_class.new.perform(args)
    problems.each(&:reload)
    expect(problems.map(&:is_escalated).uniq).to eq([true])
    expect(problems.map(&:escalation_level).uniq).to eq([Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX])
    expect(problems.map(&:status).uniq).to eq([Itil::ProblemConstants::CLOSED])
    non_matching_problems.each(&:reload)
    expect(non_matching_problems.map(&:is_escalated).uniq).to eq([false])
    expect(non_matching_problems.map(&:escalation_level).uniq).to eq([nil])
    expect(non_matching_problems.map(&:status).uniq).to eq([Itil::ProblemConstants::OPEN])
  end
end
