require 'spec_helper'

RSpec.describe VaRule do
  include TicketHelper
  include AutomationsHelper
  include WorkspaceHelper

  before(:each) do
    @account.reload
    @account.make_current
  end

  def create_sample_rule
    action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}
    filter_rule = [{name: "to_emails", operator: "is", value: 1}]
    create_custom_supervisor_rule(action_data, filter_rule, _based_on = 2)
  end

  it 'should change priority and test supervisor' do
    ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN})
    test_supervisor_rule = create_custom_supervisor_rule({name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, [{name: "to_emails", operator: "is", value: 1}], _based_on = 2)
    test_supervisor_rule.filter_query
    expect(test_supervisor_rule.filter_query).not_to be_empty
    test_supervisor_rule.destroy
    ticket.destroy
  end

  it 'should change priority when status is not resolved' do
    ticket = create_ticket({status: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]})
    test_supervisor_rule = create_custom_supervisor_rule({name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, [{name: "status", operator: "is_not", value: ::Ticket::TicketField::TicketStatus::RESOLVED}])
    test_supervisor_rule.filter_query
    expect(test_supervisor_rule.filter_query).not_to be_empty
    test_supervisor_rule.destroy
    ticket.destroy
  end

  it 'should change priority when incident have pending since time' do
    ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN})
    test_supervisor_rule = create_custom_supervisor_rule({name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, [{name: "pending_since", operator: "greater_than", value: 5}], _based_on = 2)
    test_supervisor_rule.filter_query
    expect(test_supervisor_rule.filter_query).not_to be_empty
    test_supervisor_rule.destroy
    ticket.destroy
  end

  it 'should return multidrop down' do
    ms = create_multiselect_dropdown_field
    field_choices = ms.picklist_values.pluck(:display_id)
    ticket = create_ticket({custom_field: { "#{ms.name}" => field_choices.join(',') }})
    filter_data = [{ name: ms.prefered_ff_col, field_type: ms.field_type , getter: "multi_select_fields", operator: "includes_any", value: field_choices}]
    test_supervisor_rule = create_custom_supervisor_rule({name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, filter_data)
    Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
    expect(ticket.reload.priority).to eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
    test_supervisor_rule.destroy
    ticket.destroy
  end

  it 'should work for dropdown_fields' do
    Account.current.ticket_fields.custom_fields.destroy_all
    cus_tkt_field = create_dropdown_field({field_alias: "custom_dropdown", choices: ['Get Smart', 'Pursuit of Happiness', 'Armaggedon']})
    Account.current.clear_ticket_fields_from_cache
    field_choices = cus_tkt_field.reload.picklist_values.pluck(:display_id)
    ticket = create_ticket({ custom_field: { "#{cus_tkt_field.name}" => field_choices[0]} })
    filter_data = [{ name: cus_tkt_field.name, field_type: cus_tkt_field.field_type , operator: "is", value: field_choices}]
    test_supervisor_rule = create_custom_supervisor_rule({name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, filter_data)
    Admin::SupervisorWorker.new.perform({account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id})
    expect(ticket.reload.priority).to eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
    test_supervisor_rule.destroy
    ticket.destroy
  end

  it 'should return false when custom field not present' do
    Account.current.ticket_fields.custom_fields.destroy_all
    cus_tkt_field = create_dropdown_field({field_alias: "custom_dropdown", choices: ['Get Smart', 'Pursuit of Happiness', 'Armaggedon']})
    field_choices = cus_tkt_field.picklist_values.pluck(:display_id)
    filter_data = [{ name: cus_tkt_field.name, field_type: cus_tkt_field.field_type , operator: "is", value: field_choices[0]}]
    create_custom_supervisor_rule({name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, filter_data)
    cus_tkt_field.destroy!
    condition = Va::SupervisorArcadeCondition.new(filter_data[0].symbolize_keys, :ticket)
    expect(condition.filter_query).to eq(false)
  end

  it 'should return proper config module type for supervisor rule' do
    record = create_sample_rule
    expect(record.safe_send(:config_module_type)).to(eq(:SupervisorRuleConfiguration))
    expect(record.safe_send(:configuration_label)).to(eq(record.name))
    record.destroy
  end

  it 'should return nil for non supervisor rule' do
    sample_rule = create_observer_rule({ account_id: Account.current.id })
    expect(sample_rule.safe_send(:config_module_type)).to(eq(nil))
    expect(sample_rule.safe_send(:configuration_label)).to(eq(sample_rule.name))
    sample_rule.destroy
  end

  it 'should return proper api name for all kind of rule' do
    record = create_sample_rule
    api_name = record.name.parameterize(separator: '_')
    expect(record.safe_send(:api_name)).to(eq(api_name))
    record.destroy

    record = create_observer_rule({ account_id: Account.current.id })
    api_name = record.name.parameterize(separator: '_')
    expect(record.safe_send(:api_name)).to(eq(api_name))
    record.destroy
  end

  describe '#should properly generate sql for negate conditions' do
    it 'does not include case for custom ms dropdown' do
      Account.current.ticket_fields.custom_fields.destroy_all
      cus_tkt_field = create_multiselect_dropdown_field({field_alias: "custom_ms_dropdown"})
      action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}
      last_choice = cus_tkt_field.picklist_values.last.id
      filter_rule = [{name: "status", operator: "is", value: ::Ticket::TicketField::TicketStatus::OPEN}, {name: cus_tkt_field.name, field_type: cus_tkt_field.field_type, getter: "multi_select_fields", operator: "does_not_include", value: "#{last_choice}"}]
      test_supervisor_rule = create_custom_supervisor_rule(action_data, filter_rule, 1)
      query_generated = test_supervisor_rule.filter_query
      expect(query_generated&.first).to eq("helpdesk_tickets.status = ? and (flexifields.ffs_01 is NULL or !(json_contains(flexifields.ffs_01, '{\"msf_custom_ms_dropdown_1\": [#{last_choice}]}')))")
    ensure
      cus_tkt_field&.destroy
      test_supervisor_rule&.destroy
    end

    it 'is empty case for custom ms dropdown' do
      Account.current.ticket_fields.custom_fields.destroy_all
      cus_tkt_field = create_multiselect_dropdown_field({field_alias: "custom_ms_dropdown"})
      action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}
      filter_rule = [{name: "status", operator: "is", value: ::Ticket::TicketField::TicketStatus::OPEN}, {name: cus_tkt_field.name, field_type: cus_tkt_field.field_type, getter: "multi_select_fields", operator: "is_empty"}]
      test_supervisor_rule = create_custom_supervisor_rule(action_data, filter_rule, 1)
      query_generated = test_supervisor_rule.filter_query
      expect(query_generated&.first).to eq("helpdesk_tickets.status = ? and (flexifields.ffs_01 is NULL or JSON_EXTRACT(flexifields.ffs_01,'$.msf_custom_ms_dropdown_1') is null)")
    ensure
      cus_tkt_field&.destroy
      test_supervisor_rule&.destroy
    end

    it 'is not empty case for custom ms dropdown' do
      Account.current.ticket_fields.custom_fields.destroy_all
      cus_tkt_field = create_multiselect_dropdown_field({field_alias: "custom_ms_dropdown"})
      action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}
      filter_rule = [{name: "status", operator: "is", value: ::Ticket::TicketField::TicketStatus::OPEN}, {name: cus_tkt_field.name, field_type: cus_tkt_field.field_type, getter: "multi_select_fields", operator: "is_not_empty"}]
      test_supervisor_rule = create_custom_supervisor_rule(action_data, filter_rule, 1)
      query_generated = test_supervisor_rule.filter_query
      expect(query_generated&.first).to eq("helpdesk_tickets.status = ? and (flexifields.ffs_01 is not NULL or JSON_EXTRACT(flexifields.ffs_01,'$.msf_custom_ms_dropdown_1') is not null)")
    ensure
      cus_tkt_field&.destroy
      test_supervisor_rule&.destroy
    end

    it 'does not include case for lookup field' do
      Account.current.ticket_fields.custom_fields.destroy_all
      cus_lookup_field = create_ticket_lookup_field({field_alias: "custom_lookup"})
      action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}
      filter_rule = [{name: "status", operator: "is", value: ::Ticket::TicketField::TicketStatus::OPEN}, { name: cus_lookup_field.prefered_ff_col, field_type: cus_lookup_field.field_type, getter: 'lookup_fields', operator: 'does_not_include', value: [@account.agents.sample.user_id]}]
      test_supervisor_rule = create_custom_supervisor_rule(action_data, filter_rule, 1)
      @account.supervisor_rules.reload
      query_generated = test_supervisor_rule.filter_query
      expect(query_generated&.first).to eq("helpdesk_tickets.status = ? and helpdesk_ticket_additional_data.#{cus_lookup_field.prefered_ff_col} NOT IN (#{@account.agents.sample.user_id})")
    end

    it 'is empty case for lookup field' do
      Account.current.ticket_fields.custom_fields.destroy_all
      cus_lookup_field = create_ticket_lookup_field({field_alias: "custom_lookup"})
      action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}
      filter_rule = [{name: "status", operator: "is", value: ::Ticket::TicketField::TicketStatus::OPEN}, { name: cus_lookup_field.prefered_ff_col, field_type: cus_lookup_field.field_type, getter: 'lookup_fields', operator: 'is_empty', value: [@account.agents.sample.user_id]}]
      test_supervisor_rule = create_custom_supervisor_rule(action_data, filter_rule, 1)
      @account.supervisor_rules.reload
      query_generated = test_supervisor_rule.filter_query
      expect(query_generated&.first).to eq("helpdesk_tickets.status = ? and helpdesk_ticket_additional_data.#{cus_lookup_field.prefered_ff_col} is NULL")
    end

    it 'is not empty case for lookup field' do
      Account.current.ticket_fields.custom_fields.destroy_all
      cus_lookup_field = create_ticket_lookup_field({field_alias: "custom_lookup"})
      action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}
      filter_rule = [{name: "status", operator: "is", value: ::Ticket::TicketField::TicketStatus::OPEN}, { name: cus_lookup_field.prefered_ff_col, field_type: cus_lookup_field.field_type, getter: 'lookup_fields', operator: 'is_not_empty', value: [@account.agents.sample.user_id]}]
      test_supervisor_rule = create_custom_supervisor_rule(action_data, filter_rule, 1)
      @account.supervisor_rules.reload
      query_generated = test_supervisor_rule.filter_query
      expect(query_generated&.first).to eq("helpdesk_tickets.status = ? and helpdesk_ticket_additional_data.#{cus_lookup_field.prefered_ff_col} is NOT NULL")
    end

    it 'does not include case for multi lookup field' do
      Account.current.ticket_fields.custom_fields.destroy_all
      cus_ml_field = create_multi_lookup_field({field_alias: "custom_ml_dropdown"})
      action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}
      filter_rule = [{name: "status", operator: "is", value: ::Ticket::TicketField::TicketStatus::OPEN}, { name: cus_ml_field.prefered_ff_col, field_type: cus_ml_field.field_type, getter: 'multi_select_fields', operator: 'does_not_include', value: [@account.agents.sample.user_id]}]
      test_supervisor_rule = create_custom_supervisor_rule(action_data, filter_rule, 1)
      @account.supervisor_rules.reload
      query_generated = test_supervisor_rule.filter_query
      expect(query_generated&.first).to eq("helpdesk_tickets.status = ? and (helpdesk_ticket_ms_values.multi_dropdown_data is NULL or !(json_contains(helpdesk_ticket_ms_values.multi_dropdown_data, '{\"mstf_01\": [#{@account.agents.sample.user_id}]}')))")
    end

    it 'is empty case for multi lookup field' do
      Account.current.ticket_fields.custom_fields.destroy_all
      cus_ml_field = create_multi_lookup_field({field_alias: "custom_ml_dropdown"})
      action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}
      filter_rule = [{name: "status", operator: "is", value: ::Ticket::TicketField::TicketStatus::OPEN}, { name: cus_ml_field.prefered_ff_col, field_type: cus_ml_field.field_type, getter: 'multi_select_fields', operator: 'is_empty', value: [@account.agents.sample.user_id]}]
      test_supervisor_rule = create_custom_supervisor_rule(action_data, filter_rule, 1)
      @account.supervisor_rules.reload
      query_generated = test_supervisor_rule.filter_query
      expect(query_generated&.first).to eq("helpdesk_tickets.status = ? and (helpdesk_ticket_ms_values.multi_dropdown_data is NULL or JSON_EXTRACT(helpdesk_ticket_ms_values.multi_dropdown_data,'$.mstf_01') is null)")
    end

    it 'is not empty case for multi lookup field' do
      Account.current.ticket_fields.custom_fields.destroy_all
      cus_ml_field = create_multi_lookup_field({field_alias: "custom_ml_dropdown"})
      action_data = {name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}
      filter_rule = [{name: "status", operator: "is", value: ::Ticket::TicketField::TicketStatus::OPEN}, { name: cus_ml_field.prefered_ff_col, field_type: cus_ml_field.field_type, getter: 'multi_select_fields', operator: 'is_not_empty', value: [@account.agents.sample.user_id]}]
      test_supervisor_rule = create_custom_supervisor_rule(action_data, filter_rule, 1)
      @account.supervisor_rules.reload
      query_generated = test_supervisor_rule.filter_query
      expect(query_generated&.first).to eq("helpdesk_tickets.status = ? and (helpdesk_ticket_ms_values.multi_dropdown_data is not NULL or JSON_EXTRACT(helpdesk_ticket_ms_values.multi_dropdown_data,'$.mstf_01') is not null)")
    end
  end

  it 'should not allow more than one Add Note action in a Supervisor rule' do
    conds = [
      {name: 'subject', operator: 'is', value: Faker::Lorem.characters(number: 10)},
      {based_on: '1'},
    ]
    acts = [
      {name: 'add_comment', comment: "<p>#{Faker::Lorem.sentence(word_count: 10)}</p><br>\r\n"},
      {name: 'add_comment', comment: "<p>#{Faker::Lorem.sentence(word_count: 10)}</p><br>\r\n"},
    ]
    sr = FactoryBot.build(
      :va_rule,
      name: Faker::Lorem.characters(number: 10),
      description: Faker::Lorem.sentence(word_count: 10),
      action_data: acts,
      filter_data: conds,
      account_id: @account.id,
      match_type: 'all',
      rule_type: Va::Config::SUPERVISOR_RULE
    )
    sr.workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID

    r1 = sr.save
    expect(r1).not_to be_truthy
    r2 = sr.errors.full_messages.include?(I18n.t('errors.more_than_one_add_note'))
    expect(r2).to be_truthy
  end

  describe '#filter_query with workspace-scoped archived ticket fields' do

    it 'uses workspace-scoped archived ticket fields for filter query generation' do

      # Setup workspace with archived ticket fields
      workspace = Workspace.current
      archived_fields = { 'test_field' => true }
      archived_fields_by_column = { 'test_column' => true }

      allow(workspace).to receive(:memoized_archived_ticket_fields).and_return(archived_fields)
      allow(workspace).to receive(:memoized_archived_ticket_fields_by_column_name).and_return(archived_fields_by_column)

      # Create supervisor rule with condition that matches archived field
      filter_data = [{ name: "test_field", operator: "is", value: "test_value" }]
      test_sr = create_custom_supervisor_rule(
        { name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium] },
        filter_data,
        2
      )

      # Create mock condition that will trigger archived field check
      mock_condition = double('condition')
      allow(mock_condition).to receive(:evaluate_on_type).and_return(VaRule::MODULE_HASH[test_sr.rule_type])
      allow(mock_condition).to receive(:key).and_return('test_field')
      allow(test_sr).to receive(:supervisor_arcade_conditions).and_return([mock_condition])

      # Test that filter_query handles archived fields correctly
      result = test_sr.filter_query

      # For match_type :any, it should break early when archived field is found
      expect(result).to eq([])

    ensure
      test_sr&.destroy
    end

    it 'processes non-archived fields normally in workspace scope' do
      # Setup workspace with empty archived ticket fields
      workspace = Workspace.current
      allow(workspace).to receive(:memoized_archived_ticket_fields).and_return({})
      allow(workspace).to receive(:memoized_archived_ticket_fields_by_column_name).and_return({})

      # Create supervisor rule with normal condition
      filter_data = [{ name: "status", operator: "is", value: ::Ticket::TicketField::TicketStatus::OPEN }]
      test_sr = create_custom_supervisor_rule(
        { name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium] },
        filter_data,
        2
      )

      # Test that filter_query processes for non-archived fields
      result = test_sr.filter_query
      expect(result).not_to be_empty
      expect(result.first).to include("helpdesk_tickets.status")

    ensure
      test_sr&.destroy
    end

    it 'handles archived ticket fields by column name in workspace scope' do
      # Setup workspace with archived ticket fields by column name
      workspace = Workspace.current
      archived_fields_by_column = { 'test_column' => true }

      allow(workspace).to receive(:memoized_archived_ticket_fields).and_return({})
      allow(workspace).to receive(:memoized_archived_ticket_fields_by_column_name).and_return(archived_fields_by_column)

      # Create supervisor rule with condition that matches archived field by column
      filter_data = [{ name: "test_column", operator: "is", value: "test_value" }]
      test_sr = create_custom_supervisor_rule(
        { name: "priority", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium] },
        filter_data,
        2
      )
      # Create mock condition that will trigger archived field by column check
      mock_condition = double('condition')
      allow(mock_condition).to receive(:evaluate_on_type).and_return(VaRule::MODULE_HASH[test_sr.rule_type])
      allow(mock_condition).to receive(:key).and_return('test_column')
      allow(test_sr).to receive(:supervisor_arcade_conditions).and_return([mock_condition])

      # Test that filter_query handles archived fields by column name correctly
      result = test_sr.filter_query

      expect(result).to eq([])

    ensure
      test_sr&.destroy
    end
  end

  describe 'time based filter and non time based filter execution' do
    it 'should return agent_responded_at filter for time based filter' do
      filter_data = [{name: "agent_responded_at", operator: "greater_than", value: "40"}, {name: "to_emails", operator: "is", value: 1}]
      test_sr = create_custom_supervisor_rule({name: "br_supervisor_rule_validation", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, filter_data, 2)
      expect(test_sr.filter_conditions(:time_filters)).to eq([{name: "agent_responded_at", operator: "greater_than", value: "40"}])
    ensure
      test_sr&.destroy
    end

    it 'should return requester_responded_at filter for time based filter' do
      filter_data = [{name: "requester_responded_at", operator: "greater_than", value: "40"}, {name: "to_emails", operator: "is", value: 1}]
      test_sr = create_custom_supervisor_rule({name: "br_supervisor_rule_validation", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, filter_data, 2)
      expect(test_sr.filter_conditions(:time_filters)).to eq([{name: "requester_responded_at", operator: "greater_than", value: "40"}])
    ensure
      test_sr&.destroy
    end

    it 'should return empty when time based filters are not present' do
      filter_data = [{name: "to_emails", operator: "is", value: 1}]
      test_sr = create_custom_supervisor_rule({name: "br_supervisor_rule_validation", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, filter_data, 2)
      expect(test_sr.filter_conditions(:time_filters)).to eq([])
    ensure
      test_sr&.destroy
    end

    it 'should not return agent_responded_at filter for non time based filter' do
      filter_data = [{name: "agent_responded_at", operator: "greater_than", value: "40"}, {name: "to_emails", operator: "is", value: 1}]
      test_sr = create_custom_supervisor_rule({name: "br_supervisor_rule_validation", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, filter_data, 2)
      expect(test_sr.filter_conditions(:non_time_filters)).to eq([{name: "to_emails", operator: "is", value: 1}])
    ensure
      test_sr&.destroy
    end

    it 'should not return requester_responded_at filter for non time based filter' do
      filter_data = [{name: "requester_responded_at", operator: "greater_than", value: "40"}, {name: "to_emails", operator: "is", value: 1}]
      test_sr = create_custom_supervisor_rule({name: "br_supervisor_rule_validation", value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}, filter_data, 2)
      expect(test_sr.filter_conditions(:non_time_filters)).to eq([{name: "to_emails", operator: "is", value: 1}])
    ensure
      test_sr&.destroy
    end
  end
end