# frozen_string_literal: true

require 'rspec'

RSpec.describe 'Admin::VaRulesWsConditionEvaluator', type: :helper, account_mode: :msp do
  include Admin::VaRulesWsConditionEvaluator
  include AutomationsHelper
  include WorkspaceHelper
  include FormFieldTestHelper

  before do
    allow_any_instance_of(WorkspaceFormFieldChoice).to receive(:push_to_central_v2)
    workspace_form_setup
    workspace = create_workspaces
    create_custom_field(:boolean)
    @client = build_client(workspace)
    allow(Client).to receive(:find_by).and_return(@client)
  end

  after do
    @account.workspace_form&.destroy
    @account.clear_workspace_form_from_cache
    Workspace.reset_current
  end

  def workspace_form_setup
    @account.workspace_form.destroy if @account.workspace_form
    workspace_form = @account.build_workspace_form(name: 'Workspace Form'.freeze, fields: FormService::ClientFields.get_default_fields)
    workspace_form.save!
  end

  def form
    @account.workspace_form_from_cache
  end

  def field_class
    WorkspaceFormField
  end

  it 'returns true and preserves filter_data when no workspace conditions exist' do
    filter_data = [{name: 'subject', operator: 'is', value: 'test', evaluate_on:'ticket'}]
    action_data = {name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}
    rule = create_custom_supervisor_rule(action_data, filter_data)
    result = evaluate_workspace_conditions!(rule)
    expect(result).to be(true)
    expect(rule.filter_data).to eq(filter_data)
  end

  it 'returns true and sets workspace ID filter when workspace condition MATCHES and match_type="any"' do
    filter_data = [{name: 'subject', operator: 'is', value: 'test', evaluate_on:'ticket'},
                   {name: 'cf_custom_boolean', field_type: 'custom_checkbox', operator: 'selected', evaluate_on:'workspace'}]
    action_data = {name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}
    rule = create_custom_supervisor_rule(action_data, filter_data, 1, 'any')
    result = evaluate_workspace_conditions!(rule)

    expect(result).to be(true)
    expect(rule.filter_data).to eq([{ name: 'workspace_id', operator: 'includes_any', value: [Workspace.current.display_id], evaluate_on: 'ticket' }])
  end

  it 'returns true and removes workspace conditions when workspace conditions MATCH and match_type="all"' do
    filter_data = [{name: 'subject', operator: 'is', value: 'test', evaluate_on:'ticket'},
                   {name: 'cf_custom_boolean', field_type: 'custom_checkbox', operator: 'selected', evaluate_on:'workspace'}]
    action_data = {name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}
    rule = create_custom_supervisor_rule(action_data, filter_data, 1, 'all')
    result = evaluate_workspace_conditions!(rule)

    expect(result).to be(true)
    expect(rule.filter_data).to eq([{name: 'subject', operator: 'is', value: 'test', evaluate_on:'ticket'}, {based_on: 1}])
  end

  it 'returns true and replaces filter with current workspace ID when workspace conditions MATCH and match_type="all", and no other conditions exist' do
    filter_data = [{name: 'cf_custom_boolean', field_type: 'custom_checkbox', operator: 'selected', evaluate_on:'workspace'}]
    action_data = {name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}
    rule = create_custom_supervisor_rule(action_data, filter_data, 1, 'all')
    result = evaluate_workspace_conditions!(rule)

    expect(result).to be(true)
    expect(rule.filter_data).to eq([{ name: 'workspace_id', operator: 'includes_any', value: [Workspace.current.display_id], evaluate_on: 'ticket' }])
  end

  it 'returns true and removes workspace conditions when workspace conditions DO NOT MATCH and match_type="any"' do
    filter_data = [{name: 'subject', operator: 'is', value: 'test', evaluate_on:'ticket'},
                   {name: 'cf_custom_boolean', field_type: 'custom_checkbox', operator: 'not_selected', evaluate_on:'workspace'}]
    action_data = {name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}
    rule = create_custom_supervisor_rule(action_data, filter_data, 1, 'any')
    result = evaluate_workspace_conditions!(rule)

    expect(result).to be(true)
    expect(rule.filter_data).to eq([{name: 'subject', operator: 'is', value: 'test', evaluate_on:'ticket'}, {based_on: 1}])
  end

  it 'returns true and replaces filter with current workspace ID when workspace conditions DO NOT MATCH and match_type="any", and no other conditions exist' do
    filter_data = [{name: 'cf_custom_boolean', field_type: 'custom_checkbox', operator: 'not_selected', evaluate_on:'workspace'}]
    action_data = {name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}
    rule = create_custom_supervisor_rule(action_data, filter_data, 1, 'any')
    result = evaluate_workspace_conditions!(rule)

    expect(result).to be(true)
    expect(rule.filter_data).to eq([{ name: 'workspace_id', operator: 'includes_any', value: [Workspace.current.display_id], evaluate_on: 'ticket' }])
  end

  it 'returns false when workspace conditions DO NOT MATCH and match_type="all"' do
    filter_data = [{name: 'subject', operator: 'is', value: 'test', evaluate_on:'ticket'},
                   {name: 'cf_custom_boolean', field_type: 'custom_checkbox', operator: 'not_selected', evaluate_on:'workspace'}]
    action_data = {name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}
    rule = create_custom_supervisor_rule(action_data, filter_data, 1, 'all')
    result = evaluate_workspace_conditions!(rule)

    expect(result).to be(false)
  end
end
