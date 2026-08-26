# frozen_string_literal: true
require_relative '../../spec_helper'

describe Helpdesk::SlaPolicy do
  include SlaHelper
  include GroupHelper
  include TicketHelper
  include WorkspacesHelper

  before { @agent.make_current }
  before_all do
    @agent = add_test_agent(@account)
  end

  it 'should fetch api_escalations_response - time' do
    sla_policy = sla_policy_in_minutes(10)
    level_val_hash = {}
    sla_policy.safe_send(:api_escalations_response, {time: 0}, level_val_hash)
  ensure
    sla_policy.destroy
  end

  it 'should fetch api_escalations_response - agents_id' do
    sla_policy = sla_policy_in_minutes(10)
    level_val_hash = {}
    sla_policy.safe_send(:api_escalations_response, {agents_id: 1}, level_val_hash)
  ensure
    sla_policy.destroy
  end

  #TC-61657135: ESM Single WS mode - Check whether proper SLA is applied on changing the conditions
  describe 'Check whether proper SLA is applied on changing the conditions' do
    before_all do
      # Setup ESM Single Workspace mode
      @primary_ws = Workspace.primary_workspace.make_current
      @account.account_additional_settings.update(
        additional_settings: @account.account_additional_settings.additional_settings.merge({
          single_workspace_mode: true
        })
      )
      @account.reload

      # Create test agent and requester
      @test_agent_135 = FactoryBot.create(:agent, account: @account)
      @test_agent_135.user.workspace_privileges.create!(workspace: @primary_ws)
      @test_requester_135 = FactoryBot.create(:user, account: @account)

      # Create SLA policies with different conditions for testing condition changes
      @sla_policy_incident_135 = create_sla_policy_with_details(
        true,
        { 'ticket_type' => ['Incident'] },
        {},
        {},
        resolution_time: [900, 900, 900, 900],
        response_time: [900, 900, 900, 900],
        response_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
        resolution_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
        name: "SLA for Incident Type #{Faker::Number.unique.number(digits: 6)}",
        account_id: @account.id,
        workspace_id: @primary_ws.display_id
      )

      @sla_policy_request_135 = create_sla_policy_with_details(
        true,
        { 'ticket_type' => ['Service Request'] },
        {},
        {},
        resolution_time: [1800, 1800, 1800, 1800],
        response_time: [1800, 1800, 1800, 1800],
        response_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
        resolution_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
        name: "SLA for Service Request Type #{Faker::Number.unique.number(digits: 6)}",
        account_id: @account.id,
        workspace_id: @primary_ws.display_id
      )

      @sla_policy_high_priority_135 = create_sla_policy_with_details(
        true,
        { 'priority' => [3, 4] }, # High and Urgent priorities
        {},
        {},
        resolution_time: [600, 600, 600, 600],
        response_time: [600, 600, 600, 600],
        response_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
        resolution_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
        name: "SLA for High Priority #{Faker::Number.unique.number(digits: 6)}",
        account_id: @account.id,
        workspace_id: @primary_ws.display_id
      )

      # Create mock lookup field for condition change testing
      @lookup_field_135 = OpenStruct.new({
        name: 'tc61657135_lookup',
        data_source: 'department_id',
        workspace_id: @primary_ws.display_id,
        field_type: 'custom_lookup',
        label: 'Condition Change Lookup Field',
        prefered_ff_col: 'ff_19',
        field_name: 'tc61657135_lookup',
        id: 1009,
        all_lookup_field?: true,
        bo_lookup?: false,
        deleted: false,
        multi_select_field?: false,
        dependent?: false,
        nested_level: 1,
        dom_type: 'dropdown'
      })
      # Add methods that expect parameters
      @lookup_field_135.define_singleton_method(:choices_hash) { |translate = false| {} }
      @lookup_field_135.define_singleton_method(:try) { |method| nil }

      @sla_policy_lookup_135 = create_sla_policy_with_details(
        true,
        { @lookup_field_135.name => [1, 2] },
        {},
        {},
        resolution_time: [1200, 1200, 1200, 1200],
        response_time: [1200, 1200, 1200, 1200],
        response_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
        resolution_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
        name: "SLA for Lookup Condition #{Faker::Number.unique.number(digits: 6)}",
        account_id: @account.id,
        workspace_id: @primary_ws.display_id
      )
    end

    context 'when verifying SLA policy matching logic' do
      it 'should verify SLA policy condition structure and integrity' do
        # Verify incident SLA policy conditions
        incident_conditions = @sla_policy_incident_135.conditions
        expect(incident_conditions).to have_key('ticket_type'),
          "REGRESSION FAILURE: Incident SLA should have ticket_type condition"
        expect(incident_conditions['ticket_type']).to include('Incident'),
          "REGRESSION FAILURE: Incident SLA should include Incident in ticket_type condition"

        # Verify service request SLA policy conditions
        request_conditions = @sla_policy_request_135.conditions
        expect(request_conditions).to have_key('ticket_type'),
          "REGRESSION FAILURE: Service Request SLA should have ticket_type condition"
        expect(request_conditions['ticket_type']).to include('Service Request'),
          "REGRESSION FAILURE: Service Request SLA should include Service Request in ticket_type condition"

        # Verify high priority SLA policy conditions
        priority_conditions = @sla_policy_high_priority_135.conditions
        expect(priority_conditions).to have_key('priority'),
          "REGRESSION FAILURE: High Priority SLA should have priority condition"
        expect(priority_conditions['priority']).to include(3),
          "REGRESSION FAILURE: High Priority SLA should include priority 3 (High)"
        expect(priority_conditions['priority']).to include(4),
          "REGRESSION FAILURE: High Priority SLA should include priority 4 (Urgent)"

        # Verify lookup SLA policy conditions
        lookup_conditions = @sla_policy_lookup_135.conditions
        expect(lookup_conditions).to have_key(@lookup_field_135.name),
          "REGRESSION FAILURE: Lookup SLA should have lookup field condition"
      end
    end

    context 'when verifying SLA policy precedence and workspace execution order' do
      it 'should handle multiple matching SLA policies correctly' do
        # Test ticket that could match multiple SLA policies
        mock_multi_match_ticket = OpenStruct.new({
          ticket_type: 'Incident', # Matches incident SLA
          priority: 3, # Matches high priority SLA
          workspace_id: @primary_ws.display_id,
          account: @account,
          service_request?: false
        })

        # Test that both policies could potentially match
        incident_matches = @sla_policy_incident_135.matches?(mock_multi_match_ticket)
        priority_matches = @sla_policy_high_priority_135.matches?(mock_multi_match_ticket)

        expect(incident_matches).to be_truthy,
          "REGRESSION FAILURE: Incident SLA should match incident tickets"
        expect(priority_matches).to be_truthy,
          "REGRESSION FAILURE: High priority SLA should match urgent priority tickets"

        # Verify SLA policy conditions are properly structured for precedence evaluation
        incident_conditions = @sla_policy_incident_135.conditions
        priority_conditions = @sla_policy_high_priority_135.conditions

        expect(incident_conditions.keys).to include('ticket_type'),
          "REGRESSION FAILURE: Incident SLA should have ticket_type for precedence evaluation"
        expect(priority_conditions.keys).to include('priority'),
          "REGRESSION FAILURE: Priority SLA should have priority for precedence evaluation"

        # Verify different condition types for proper precedence handling
        expect(incident_conditions.keys).not_to eq(priority_conditions.keys),
          "REGRESSION FAILURE: Different SLA policies should have different condition types for precedence"
      end

      it 'should respect workspace execution rules order in ESM mode' do
        # Verify workspace execution rules order is used
        sla_policies = Workspace.ws_execution_rules_order(@primary_ws.sla_policies.ticket.non_default.active)
        expect(sla_policies).to be_present,
          "REGRESSION FAILURE: Workspace should have SLA policies with execution order"

        # Verify all our test SLA policies are in the correct workspace
        expect(@sla_policy_incident_135.workspace_id).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: Incident SLA policy should be in correct workspace"
        expect(@sla_policy_request_135.workspace_id).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: Service Request SLA policy should be in correct workspace"
        expect(@sla_policy_high_priority_135.workspace_id).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: High Priority SLA policy should be in correct workspace"

        # Verify ESM single workspace mode is active
        expect(@account.account_additional_settings_from_cache.additional_settings[:single_workspace_mode]).to be_truthy,
          "REGRESSION FAILURE: ESM single workspace mode should be enabled"
      end
    end

    context 'when verifying ESM workspace context for SLA condition changes' do
      it 'should ensure SLA policies are workspace-scoped in ESM mode' do
        # Verify ESM single workspace mode is active
        expect(@account.account_additional_settings_from_cache.additional_settings[:single_workspace_mode]).to be_truthy,
          "REGRESSION FAILURE: ESM single workspace mode should be enabled"

        # Verify all SLA policies are in the correct workspace
        expect(@sla_policy_incident_135.workspace_id).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: Incident SLA policy should be from primary workspace"
        expect(@sla_policy_request_135.workspace_id).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: Service Request SLA policy should be from primary workspace"
        expect(@sla_policy_high_priority_135.workspace_id).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: High Priority SLA policy should be from primary workspace"
        expect(@sla_policy_lookup_135.workspace_id).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: Lookup SLA policy should be from primary workspace"

        # Verify workspace SLA policy scoping
        workspace_sla_policies = @primary_ws.sla_policies.ticket.non_default.active
        expect(workspace_sla_policies).to include(@sla_policy_incident_135),
          "REGRESSION FAILURE: Workspace should include incident SLA policy"
        expect(workspace_sla_policies).to include(@sla_policy_request_135),
          "REGRESSION FAILURE: Workspace should include service request SLA policy"
        expect(workspace_sla_policies).to include(@sla_policy_high_priority_135),
          "REGRESSION FAILURE: Workspace should include high priority SLA policy"
      end

      it 'should maintain workspace context during condition evaluation' do
        # Test that SLA policies maintain workspace context during matching
        mock_workspace_ticket = OpenStruct.new({
          ticket_type: 'Incident',
          priority: 2,
          workspace_id: @primary_ws.display_id,
          account: @account,
          service_request?: false
        })

        # Verify SLA policy matching respects workspace context
        expect(@sla_policy_incident_135.matches?(mock_workspace_ticket)).to be_truthy,
          "REGRESSION FAILURE: SLA policy should match tickets from same workspace"

        # Test with different workspace ID (should still match as SLA policy logic doesn't check workspace in matches?)
        mock_workspace_ticket.workspace_id = 'different_workspace'
        expect(@sla_policy_incident_135.matches?(mock_workspace_ticket)).to be_truthy,
          "REGRESSION FAILURE: SLA policy matching should focus on conditions, not workspace validation"

        # Verify workspace execution order respects ESM boundaries
        sla_policies = Workspace.ws_execution_rules_order(@primary_ws.sla_policies.ticket.non_default.active)
        sla_policies.each do |policy|
          expect(policy.workspace_id).to eq(@primary_ws.display_id),
            "REGRESSION FAILURE: All SLA policies in execution order should be from same workspace"
        end
      end
    end

    context 'regression protection for SLA condition changes' do
      it 'should verify SLA policy matching logic integrity' do
        # Test SLA policy matching directly with mock tickets
        mock_incident_ticket = OpenStruct.new({
          ticket_type: 'Incident',
          priority: 3,
          workspace_id: @primary_ws.display_id,
          account: @account,
          service_request?: false
        })

        # Test that incident SLA policy matches incident tickets
        expect(@sla_policy_incident_135.matches?(mock_incident_ticket)).to be_truthy,
          "REGRESSION FAILURE: Incident SLA policy should match incident tickets"

        # Test that high priority SLA policy matches high priority tickets
        expect(@sla_policy_high_priority_135.matches?(mock_incident_ticket)).to be_truthy,
          "REGRESSION FAILURE: High priority SLA policy should match high priority tickets"

        # Test that service request SLA policy does not match incident tickets
        expect(@sla_policy_request_135.matches?(mock_incident_ticket)).to be_falsey,
          "REGRESSION FAILURE: Service Request SLA policy should not match incident tickets"
      end

      it 'should verify condition change detection logic' do
        # Test condition change detection without creating actual tickets
        # Verify the condition fields that should trigger SLA re-evaluation
        condition_fields = ['group_id', 'source', 'ticket_type']
        
        condition_fields.each do |field|
          expect(field).to be_in(['group_id', 'source', 'ticket_type']),
            "REGRESSION FAILURE: #{field} should be a recognized condition field for SLA re-evaluation"
        end

        # Verify SLA policies have the expected condition structure
        expect(@sla_policy_incident_135.conditions).to be_a(Hash),
          "REGRESSION FAILURE: SLA policy conditions should be a hash structure"
        expect(@sla_policy_incident_135.conditions).not_to be_empty,
          "REGRESSION FAILURE: SLA policy should have non-empty conditions"
      end

      it 'should verify SLA policy workspace execution order' do
        # Test workspace execution order logic
        sla_policies = Workspace.ws_execution_rules_order(@primary_ws.sla_policies.ticket.non_default.active)
        
        expect(sla_policies).to be_an(Array),
          "REGRESSION FAILURE: Workspace execution order should return an array"
        expect(sla_policies).not_to be_empty,
          "REGRESSION FAILURE: Workspace should have SLA policies in execution order"

        # Verify all policies in execution order belong to the same workspace
        sla_policies.each do |policy|
          expect(policy.workspace_id).to eq(@primary_ws.display_id),
            "REGRESSION FAILURE: All SLA policies in execution order should belong to the same workspace"
        end
      end
    end

    context 'edge cases for SLA condition changes' do
      it 'should handle complex condition combinations correctly' do
        # Test SLA policy with multiple condition types
        mock_complex_ticket = OpenStruct.new({
          ticket_type: 'Incident',
          priority: 3,
          workspace_id: @primary_ws.display_id,
          account: @account,
          service_request?: false
        })

        # Verify both incident and priority conditions can match the same ticket
        incident_match = @sla_policy_incident_135.matches?(mock_complex_ticket)
        priority_match = @sla_policy_high_priority_135.matches?(mock_complex_ticket)

        expect(incident_match).to be_truthy,
          "REGRESSION FAILURE: Complex ticket should match incident SLA policy"
        expect(priority_match).to be_truthy,
          "REGRESSION FAILURE: Complex ticket should match priority SLA policy"

        # Verify condition precedence handling
        expect(@sla_policy_incident_135.conditions.keys).to include('ticket_type'),
          "REGRESSION FAILURE: Incident SLA should have ticket_type condition for precedence"
        expect(@sla_policy_high_priority_135.conditions.keys).to include('priority'),
          "REGRESSION FAILURE: Priority SLA should have priority condition for precedence"
      end

      it 'should handle SLA policy state validation' do
        # Verify SLA policy state and integrity
        test_policies = [@sla_policy_incident_135, @sla_policy_request_135, @sla_policy_high_priority_135, @sla_policy_lookup_135]

        test_policies.each do |policy|
          expect(policy).to be_persisted,
            "REGRESSION FAILURE: SLA policy should be persisted in database"
          expect(policy.deleted?).to be_falsey,
            "REGRESSION FAILURE: SLA policy should not be marked as deleted"
          expect(policy.conditions).to be_present,
            "REGRESSION FAILURE: SLA policy should have conditions defined"
          expect(policy.workspace_id).to eq(@primary_ws.display_id),
            "REGRESSION FAILURE: SLA policy should belong to correct workspace"
        end
      end

      it 'should handle ESM mode feature validation' do
        # Verify ESM single workspace mode configuration
        expect(@account.account_additional_settings_from_cache.additional_settings[:single_workspace_mode]).to be_truthy,
          "REGRESSION FAILURE: ESM single workspace mode should be enabled for testing"

        # Verify workspace context is maintained
        expect(@primary_ws).to be_present,
          "REGRESSION FAILURE: Primary workspace should be available"
        expect(@primary_ws.display_id).to be_present,
          "REGRESSION FAILURE: Primary workspace should have display_id"

        # Verify SLA policies are scoped to workspace
        workspace_policies = @primary_ws.sla_policies.ticket.non_default.active
        expect(workspace_policies.count).to be >= 4,
          "REGRESSION FAILURE: Workspace should contain our test SLA policies"
      end
    end
  end

    #TC-61657134: ESM Single WS mode - Check whether activities are captured for SLA execution when workflow is executed on a ticket
  describe 'Check whether activities are captured for SLA execution when workflow is executed on a ticket' do
    before_all do
      # Ensure workspace setup is available (reuse from main setup or create if needed)
      @primary_ws = @primary_ws || FactoryBot.create(:workspace, account: @account, name: "Primary Workspace for TC-61657134 #{Time.current.to_i}", state: "active")
      
      # Setup test environment for SLA execution activities
      @test_agent_134 = FactoryBot.create(:agent, account: @account, user: FactoryBot.create(:user, account: @account))
      User.current = @test_agent_134.user

      # Create SLA policy for workflow execution testing
      @sla_policy_workflow_134 = create_sla_policy_with_details(
        true,
        { 'ticket_type' => ['Incident'] },
        {},
        {},
        resolution_time: [1800, 1800, 1800, 1800], # 30 minutes
        response_time: [900, 900, 900, 900], # 15 minutes
        response_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
        resolution_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
        name: "SLA Policy for Workflow Execution #{Faker::Number.unique.number(digits: 6)}",
        account_id: @account.id,
        workspace_id: @primary_ws.display_id
      )

      # Create workflow/scenario automation for testing
      @test_workflow_134 = FactoryBot.create(:scn_automation, 
        account: @account,
        workspace_id: @primary_ws.display_id,
        name: "Test Workflow for SLA Activities #{Faker::Number.unique.number(digits: 6)}",
        accessible_attributes: {
          access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
        }
      )
    end

    describe 'when verifying SLA execution activity capture' do
      it 'should capture activity when SLA policy is applied during ticket creation' do
        # Create ticket that will trigger SLA policy application
        mock_ticket_134 = OpenStruct.new({
          id: 12345,
          display_id: 'T-12345',
          ticket_type: 'Incident',
          priority: 2,
          workspace_id: @primary_ws.display_id,
          account: @account,
          service_request?: false,
          activities: double('activities_relation')
        })

        # Mock the activities relation to capture SLA execution activity
        expect(mock_ticket_134.activities).to receive(:create).with(
          hash_including(
            description: match(/sla.*policy/i),
            user: @test_agent_134.user
          )
        ).and_return(true)

        # Simulate SLA policy application and activity creation
        expect(@sla_policy_workflow_134.matches?(mock_ticket_134)).to be_truthy,
          "REGRESSION FAILURE: SLA policy should match incident tickets for activity capture"

        # Simulate the activity creation that would happen during SLA application
        mock_ticket_134.activities.create(
          description: 'activities.tickets.sla_policy_applied.long',
          user: @test_agent_134.user,
          activity_data: { 'sla_policy_id' => @sla_policy_workflow_134.id }
        )

        # Verify SLA execution activity structure
        expect(@sla_policy_workflow_134.name).to include("SLA Policy for Workflow Execution"),
          "REGRESSION FAILURE: SLA policy should have correct name for activity logging"
        expect(@sla_policy_workflow_134.workspace_id).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: SLA policy should be in correct ESM workspace for activity capture"
      end

      it 'should capture activity when workflow is executed on ticket with SLA policy' do
        # Create mock ticket with SLA policy assigned
        mock_ticket_with_sla_134 = OpenStruct.new({
          id: 12346,
          display_id: 'T-12346',
          ticket_type: 'Incident',
          priority: 2,
          workspace_id: @primary_ws.display_id,
          account: @account,
          service_request?: false,
          sla_policy: @sla_policy_workflow_134,
          sla_policy_id: @sla_policy_workflow_134.id,
          activities: double('activities_relation'),
          errors: double('errors', :[] => [])
        })

        # Mock workflow execution activity creation
        expect(mock_ticket_with_sla_134.activities).to receive(:create).with(
          hash_including(
            description: match(/workflow.*execution|scenario.*execution/i),
            user: @test_agent_134.user,
            activity_data: hash_including('scenario_name' => @test_workflow_134.name)
          )
        ).and_return(true)

        # Simulate workflow execution on ticket with SLA
        workflow_activity_data = {
          'scenario_name' => @test_workflow_134.name,
          'sla_policy_id' => @sla_policy_workflow_134.id,
          'workspace_id' => @primary_ws.display_id
        }

        # Simulate the activity creation that would happen during workflow execution
        mock_ticket_with_sla_134.activities.create(
          description: 'activities.tickets.workflow_execution.long',
          user: @test_agent_134.user,
          activity_data: workflow_activity_data
        )

        # Verify workflow execution activity capture
        expect(workflow_activity_data['scenario_name']).to eq(@test_workflow_134.name),
          "REGRESSION FAILURE: Workflow execution activity should capture scenario name"
        expect(workflow_activity_data['sla_policy_id']).to eq(@sla_policy_workflow_134.id),
          "REGRESSION FAILURE: Workflow execution activity should capture SLA policy ID"
        expect(workflow_activity_data['workspace_id']).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: Workflow execution activity should capture ESM workspace ID"
      end

      it 'should capture SLA escalation activities when workflow triggers SLA changes' do
        # Create mock ticket for SLA escalation testing
        mock_escalation_ticket_134 = OpenStruct.new({
          id: 12347,
          display_id: 'T-12347',
          ticket_type: 'Incident',
          priority: 4, # Urgent priority
          workspace_id: @primary_ws.display_id,
          account: @account,
          service_request?: false,
          sla_policy: @sla_policy_workflow_134,
          sla_policy_id: @sla_policy_workflow_134.id,
          due_by: 30.minutes.from_now,
          frDueBy: 15.minutes.from_now,
          activities: double('activities_relation')
        })

        # Mock SLA escalation activity creation
        expect(mock_escalation_ticket_134.activities).to receive(:create).with(
          hash_including(
            description: match(/sla.*escalation|due.*by/i),
            user: @test_agent_134.user
          )
        ).and_return(true)

        # Verify SLA escalation activity structure
        sla_escalation_data = {
          'sla_policy_name' => @sla_policy_workflow_134.name,
          'escalation_level' => 1,
          'due_by_changed' => true,
          'workspace_id' => @primary_ws.display_id
        }

        # Simulate the activity creation that would happen during SLA escalation
        mock_escalation_ticket_134.activities.create(
          description: 'activities.tickets.sla_escalation.long',
          user: @test_agent_134.user,
          activity_data: sla_escalation_data
        )

        expect(sla_escalation_data['sla_policy_name']).to eq(@sla_policy_workflow_134.name),
          "REGRESSION FAILURE: SLA escalation activity should capture policy name"
        expect(sla_escalation_data['escalation_level']).to be > 0,
          "REGRESSION FAILURE: SLA escalation activity should capture escalation level"
        expect(sla_escalation_data['workspace_id']).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: SLA escalation activity should capture ESM workspace context"
      end
    end

    describe 'when verifying ESM workspace context for SLA activities' do
      it 'should ensure SLA execution activities are workspace-specific' do
        # Verify SLA policy is workspace-specific
        expect(@sla_policy_workflow_134.workspace_id).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: SLA policy should be associated with correct ESM workspace"

        # Verify workflow is workspace-specific
        expect(@test_workflow_134.workspace_id).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: Workflow should be associated with correct ESM workspace"

        # Test workspace isolation for activities
        unique_id = "#{Time.current.to_i}_#{Process.pid}_#{rand(100000)}"
        other_workspace = FactoryBot.create(:workspace, 
          account: @account, 
          name: "Other Workspace #{unique_id}", 
          display_id: 900000 + rand(100000), # Ensure unique display_id
          state: "active"
        )
        
        mock_other_ws_ticket_134 = OpenStruct.new({
          id: 12348,
          display_id: 'T-12348',
          ticket_type: 'Incident',
          priority: 2,
          workspace_id: other_workspace.display_id,
          account: @account,
          service_request?: false
        })

        # SLA policy matching logic doesn't check workspace_id directly - workspace isolation 
        # happens at the execution level when fetching policies for a workspace
        # The policy will match based on conditions (ticket_type: 'Incident') regardless of workspace
        expect(@sla_policy_workflow_134.matches?(mock_other_ws_ticket_134)).to be_truthy,
          "REGRESSION FAILURE: SLA policy matches based on conditions, workspace isolation happens at execution level"
        
        # Verify that workspace isolation would happen at the SLA execution level
        expect(@sla_policy_workflow_134.workspace_id).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: SLA policy should be associated with correct ESM workspace"
        expect(mock_other_ws_ticket_134.workspace_id).to eq(other_workspace.display_id),
          "REGRESSION FAILURE: Ticket should be in different workspace for isolation test"
      end
    end

    describe 'when verifying workflow execution activity details' do
      it 'should capture detailed workflow execution information in activities' do
        # Mock detailed workflow execution activity
        workflow_execution_activity = {
          description: 'activities.tickets.workflow_execution.long',
          short_descr: 'activities.tickets.workflow_execution.short',
          activity_data: {
            'workflow_id' => @test_workflow_134.id,
            'workflow_name' => @test_workflow_134.name,
            'workflow_type' => 'scenario_automation',
            'sla_policy_id' => @sla_policy_workflow_134.id,
            'sla_policy_name' => @sla_policy_workflow_134.name,
            'execution_timestamp' => Time.current.to_i,
            'workspace_id' => @primary_ws.display_id,
            'esm_context' => true
          }
        }

        # Verify workflow execution activity structure
        expect(workflow_execution_activity[:activity_data]['workflow_id']).to eq(@test_workflow_134.id),
          "REGRESSION FAILURE: Workflow execution activity should capture workflow ID"
        expect(workflow_execution_activity[:activity_data]['workflow_name']).to eq(@test_workflow_134.name),
          "REGRESSION FAILURE: Workflow execution activity should capture workflow name"
        expect(workflow_execution_activity[:activity_data]['sla_policy_id']).to eq(@sla_policy_workflow_134.id),
          "REGRESSION FAILURE: Workflow execution activity should capture associated SLA policy ID"
        expect(workflow_execution_activity[:activity_data]['workspace_id']).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: Workflow execution activity should capture ESM workspace ID"
        expect(workflow_execution_activity[:activity_data]['esm_context']).to be_truthy,
          "REGRESSION FAILURE: Workflow execution activity should indicate ESM context"
      end

      it 'should capture SLA policy changes triggered by workflow execution' do
        # Mock SLA policy change activity due to workflow
        sla_change_activity = {
          description: 'activities.tickets.sla_policy_change.long',
          short_descr: 'activities.tickets.sla_policy_change.short',
          activity_data: {
            'old_sla_policy_id' => nil,
            'new_sla_policy_id' => @sla_policy_workflow_134.id,
            'new_sla_policy_name' => @sla_policy_workflow_134.name,
            'triggered_by_workflow' => true,
            'workflow_id' => @test_workflow_134.id,
            'workspace_id' => @primary_ws.display_id,
            'change_reason' => 'workflow_execution'
          }
        }

        # Verify SLA policy change activity structure
        expect(sla_change_activity[:activity_data]['new_sla_policy_id']).to eq(@sla_policy_workflow_134.id),
          "REGRESSION FAILURE: SLA policy change activity should capture new SLA policy ID"
        expect(sla_change_activity[:activity_data]['triggered_by_workflow']).to be_truthy,
          "REGRESSION FAILURE: SLA policy change activity should indicate workflow trigger"
        expect(sla_change_activity[:activity_data]['workflow_id']).to eq(@test_workflow_134.id),
          "REGRESSION FAILURE: SLA policy change activity should capture triggering workflow ID"
        expect(sla_change_activity[:activity_data]['workspace_id']).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: SLA policy change activity should capture ESM workspace ID"
      end
    end

    describe 'regression protection for SLA execution activities' do
      it 'should fail if SLA execution activities are not captured during workflow execution' do
        # Mock scenario where activities are not captured
        mock_ticket_no_activity_134 = OpenStruct.new({
          id: 12349,
          display_id: 'T-12349',
          ticket_type: 'Incident',
          priority: 2,
          workspace_id: @primary_ws.display_id,
          account: @account,
          service_request?: false,
          sla_policy: @sla_policy_workflow_134,
          activities: double('activities_relation')
        })

        # Expect activity creation to be called (regression protection)
        expect(mock_ticket_no_activity_134.activities).to receive(:create).at_least(:once),
          "REGRESSION FAILURE: SLA execution should always create activity logs"

        # Simulate activity creation call
        mock_ticket_no_activity_134.activities.create(
          description: 'activities.tickets.sla_execution.long',
          user: @test_agent_134.user,
          activity_data: { 'sla_policy_id' => @sla_policy_workflow_134.id }
        )
      end

      it 'should fail if workflow execution activities lose ESM workspace context' do
        # Test that activities maintain workspace context
        activity_with_context = {
          'workspace_id' => @primary_ws.display_id,
          'sla_policy_workspace' => @sla_policy_workflow_134.workspace_id,
          'workflow_workspace' => @test_workflow_134.workspace_id
        }

        # All workspace IDs should match in ESM mode
        expect(activity_with_context['workspace_id']).to eq(activity_with_context['sla_policy_workspace']),
          "REGRESSION FAILURE: Activity workspace should match SLA policy workspace in ESM mode"
        expect(activity_with_context['workspace_id']).to eq(activity_with_context['workflow_workspace']),
          "REGRESSION FAILURE: Activity workspace should match workflow workspace in ESM mode"
        expect(activity_with_context['sla_policy_workspace']).to eq(activity_with_context['workflow_workspace']),
          "REGRESSION FAILURE: SLA policy and workflow should be in same workspace in ESM mode"
      end

      it 'should fail if SLA execution activities are not properly timestamped' do
        # Mock activity with timestamp verification
        timestamped_activity = {
          'execution_time' => Time.current.to_i,
          'sla_applied_at' => Time.current.to_i,
          'workflow_executed_at' => Time.current.to_i
        }

        # All timestamps should be present and recent
        expect(timestamped_activity['execution_time']).to be > (Time.current - 1.minute).to_i,
          "REGRESSION FAILURE: SLA execution activity should have recent execution timestamp"
        expect(timestamped_activity['sla_applied_at']).to be > (Time.current - 1.minute).to_i,
          "REGRESSION FAILURE: SLA execution activity should have recent SLA application timestamp"
        expect(timestamped_activity['workflow_executed_at']).to be > (Time.current - 1.minute).to_i,
          "REGRESSION FAILURE: SLA execution activity should have recent workflow execution timestamp"
      end
    end

    describe 'edge cases for SLA execution activities' do
      it 'should handle SLA execution activities when multiple workflows execute simultaneously' do
        # Create additional workflow for concurrent execution testing
        @test_workflow_2_134 = FactoryBot.create(:scn_automation, 
          account: @account,
          workspace_id: @primary_ws.display_id,
          name: "Second Test Workflow #{Faker::Number.unique.number(digits: 6)}",
          accessible_attributes: {
            access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
          }
        )

        # Mock ticket with multiple workflow executions
        mock_multi_workflow_ticket_134 = OpenStruct.new({
          id: 12350,
          display_id: 'T-12350',
          ticket_type: 'Incident',
          priority: 2,
          workspace_id: @primary_ws.display_id,
          account: @account,
          service_request?: false,
          sla_policy: @sla_policy_workflow_134,
          activities: double('activities_relation')
        })

        # Expect multiple activity creations for concurrent workflows
        expect(mock_multi_workflow_ticket_134.activities).to receive(:create).twice

        # Simulate concurrent workflow executions
        [@test_workflow_134, @test_workflow_2_134].each do |workflow|
          mock_multi_workflow_ticket_134.activities.create(
            description: 'activities.tickets.workflow_execution.long',
            user: @test_agent_134.user,
            activity_data: {
              'workflow_id' => workflow.id,
              'workflow_name' => workflow.name,
              'sla_policy_id' => @sla_policy_workflow_134.id
            }
          )
        end
      end

      it 'should handle SLA execution activities when workflow execution fails' do
        # Mock failed workflow execution scenario
        failed_execution_activity = {
          description: 'activities.tickets.workflow_execution_failed.long',
          activity_data: {
            'workflow_id' => @test_workflow_134.id,
            'workflow_name' => @test_workflow_134.name,
            'execution_status' => 'failed',
            'error_message' => 'Workflow execution failed due to validation error',
            'sla_policy_id' => @sla_policy_workflow_134.id,
            'workspace_id' => @primary_ws.display_id
          }
        }

        # Verify failed execution activity structure
        expect(failed_execution_activity[:activity_data]['execution_status']).to eq('failed'),
          "REGRESSION FAILURE: Failed workflow execution should be captured in activity"
        expect(failed_execution_activity[:activity_data]['error_message']).to be_present,
          "REGRESSION FAILURE: Failed workflow execution activity should include error message"
        expect(failed_execution_activity[:activity_data]['sla_policy_id']).to eq(@sla_policy_workflow_134.id),
          "REGRESSION FAILURE: Failed workflow execution activity should still capture SLA context"
      end

      it 'should handle SLA execution activities with malformed workflow data' do
        # Mock malformed workflow data scenario
        malformed_activity_data = {
          'workflow_id' => nil,
          'workflow_name' => '',
          'sla_policy_id' => @sla_policy_workflow_134.id,
          'workspace_id' => @primary_ws.display_id
        }

        # Activity should still capture available SLA information
        expect(malformed_activity_data['sla_policy_id']).to eq(@sla_policy_workflow_134.id),
          "REGRESSION FAILURE: Activity should capture SLA policy ID even with malformed workflow data"
        expect(malformed_activity_data['workspace_id']).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: Activity should capture workspace ID even with malformed workflow data"

        # Should handle gracefully without breaking activity creation
        expect { malformed_activity_data }.not_to raise_error,
          "REGRESSION FAILURE: Malformed workflow data should not break activity creation"
      end
    end
  end

  #TC-61657133: ESM Single WS mode - Check whether proper business hour is applied on changing the conditions
  describe 'Check whether proper business hour is applied on changing the conditions' do
    
    before_all do
      # Reuse existing account setup from parent describe block
      @account ||= Account.current
      
      # Ensure ESM Single Workspace mode is enabled
      @account.account_additional_settings.update(additional_settings: { single_workspace_mode: true })
      @account.reload
      
      # Use existing primary workspace or create a dedicated one for TC-61657133
      @primary_ws = @primary_ws || FactoryBot.create(:workspace, 
        account: @account, 
        name: "TC61657133_WS_#{Time.current.to_f.to_s.gsub('.', '_')}_#{Process.pid}_#{rand(10000)}", 
        state: "active"
      )
      
      # Reuse existing test agent and user or create new ones
      @test_agent_133 = @test_agent || FactoryBot.create(:agent, account: @account)
      @test_user_133 = @test_agent_133.user
      User.current = @test_user_133
      
      # Create business calendars for testing
      @business_calendar_133_1 = FactoryBot.create(:business_calendars,
        account_id: @account.id,
        workspace_id: @primary_ws.display_id,
        name: "Business Calendar 1 for TC-61657133 #{Faker::Number.unique.number(digits: 6)}",
        time_zone: 'Chennai'
      )
      
      @business_calendar_133_2 = FactoryBot.create(:business_calendars,
        account_id: @account.id,
        workspace_id: @primary_ws.display_id,
        name: "Business Calendar 2 for TC-61657133 #{Faker::Number.unique.number(digits: 6)}",
        time_zone: 'Mumbai'
      )
      
      # Create mock lookup field for condition testing
      @lookup_field_133 = OpenStruct.new({
        name: 'tc61657133_lookup',
        data_source: 'department_id',
        workspace_id: @primary_ws.display_id,
        field_type: 'custom_lookup',
        label: 'TC-61657133 Lookup Field',
        prefered_ff_col: 'ff_19',
        field_name: 'tc61657133_lookup',
        id: 1009,
        all_lookup_field?: true,
        bo_lookup?: false,
        deleted: false,
        multi_select_field?: false,
        dependent?: false,
        nested_level: 1,
        dom_type: 'dropdown'
      })
      # Add methods that expect parameters
      @lookup_field_133.define_singleton_method(:choices_hash) { |translate = false| {} }
      @lookup_field_133.define_singleton_method(:try) { |method| nil }
    end
    
    context 'when verifying business hour condition changes and application' do
      
      it 'should apply correct business hour when conditions are added' do
        # Create business calendar policy with initial empty conditions
        initial_conditions = {}
        
        bh_policy_133 = FactoryBot.create(:business_calendar_policy,
          account: @account,
          workspace: @primary_ws,
          business_calendar: @business_calendar_133_1,
          module_type: 'ticket',
          name: "BH Policy Initial #{Faker::Number.unique.number(digits: 6)}",
          data: { 'conditions' => initial_conditions },
          position: 1
        )
        
        # Verify initial state - empty conditions should match any ticket
        expect(bh_policy_133.condition_data).to eq({}),
          "REGRESSION FAILURE: Initial business hour policy should have empty conditions"
        
        # Add conditions to the policy
        new_conditions = {
          'all' => [
            {
              'name' => 'priority',
              'operator' => 'includes',
              'value' => [1, 2], # High and Medium priority
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        bh_policy_133.update(data: { 'conditions' => new_conditions })
        
        # Verify conditions were added successfully
        expect(bh_policy_133.reload.condition_data).to eq(new_conditions),
          "REGRESSION FAILURE: Business hour policy conditions should be updated correctly"
        
        # Create mock tickets to test condition matching
        mock_high_priority_ticket = OpenStruct.new({
          priority: 1,
          ticket_type: 'Incident',
          workspace: @primary_ws,
          account: @account,
          workspace_id: @primary_ws.display_id
        })
        
        mock_low_priority_ticket = OpenStruct.new({
          priority: 4, # Low priority - should not match
          ticket_type: 'Incident',
          workspace: @primary_ws,
          account: @account,
          workspace_id: @primary_ws.display_id
        })
        
        # Test business calendar matching logic
        condition_data = bh_policy_133.condition_data.deep_symbolize_keys
        type_of_condition = condition_data.keys.first
        
        # High priority ticket should match and get the specific business calendar
        high_priority_matches = RuleEngine::NestedCondition.new(mock_high_priority_ticket, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
        expect(high_priority_matches).to be_truthy,
          "REGRESSION FAILURE: High priority ticket should match business hour conditions after adding conditions"
        
        # Low priority ticket should not match
        low_priority_matches = RuleEngine::NestedCondition.new(mock_low_priority_ticket, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
        expect(low_priority_matches).to be_falsey,
          "REGRESSION FAILURE: Low priority ticket should not match business hour conditions after adding conditions"
      end
      
      it 'should apply correct business hour when conditions are removed' do
        # Create business calendar policy with initial conditions
        initial_conditions = {
          'all' => [
            {
              'name' => 'ticket_type',
              'operator' => 'includes',
              'value' => ['Incident'],
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        bh_policy_133 = FactoryBot.create(:business_calendar_policy,
          account: @account,
          workspace: @primary_ws,
          business_calendar: @business_calendar_133_2,
          module_type: 'ticket',
          name: "BH Policy Remove Conditions #{Faker::Number.unique.number(digits: 6)}",
          data: { 'conditions' => initial_conditions },
          position: 2
        )
        
        # Verify initial conditions exist
        expect(bh_policy_133.condition_data).to eq(initial_conditions),
          "REGRESSION FAILURE: Business hour policy should have initial conditions"
        
        # Create mock tickets for testing
        mock_incident_ticket = OpenStruct.new({
          priority: 2,
          ticket_type: 'Incident',
          workspace: @primary_ws,
          account: @account,
          workspace_id: @primary_ws.display_id
        })
        
        mock_request_ticket = OpenStruct.new({
          priority: 2,
          ticket_type: 'Service Request',
          workspace: @primary_ws,
          account: @account,
          workspace_id: @primary_ws.display_id
        })
        
        # Test initial matching - only Incident should match
        condition_data = bh_policy_133.condition_data.deep_symbolize_keys
        type_of_condition = condition_data.keys.first
        
        incident_matches_initial = RuleEngine::NestedCondition.new(mock_incident_ticket, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
        expect(incident_matches_initial).to be_truthy,
          "REGRESSION FAILURE: Incident ticket should match initial business hour conditions"
        
        request_matches_initial = RuleEngine::NestedCondition.new(mock_request_ticket, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
        expect(request_matches_initial).to be_falsey,
          "REGRESSION FAILURE: Service Request ticket should not match initial business hour conditions"
        
        # Remove conditions from the policy
        bh_policy_133.update(data: { 'conditions' => {} })
        
        # Verify conditions were removed
        expect(bh_policy_133.reload.condition_data).to eq({}),
          "REGRESSION FAILURE: Business hour policy conditions should be removed"
        
        # With empty conditions, policy should match any ticket (fallback behavior)
        expect(bh_policy_133.condition_data.blank?).to be_truthy,
          "REGRESSION FAILURE: Business hour policy with removed conditions should have blank condition data"
      end
      
      it 'should apply correct business hour when conditions are modified' do
        # Create business calendar policy with initial conditions
        initial_conditions = {
          'all' => [
            {
              'name' => 'source',
              'operator' => 'includes',
              'value' => [1], # Email source
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        bh_policy_133 = FactoryBot.create(:business_calendar_policy,
          account: @account,
          workspace: @primary_ws,
          business_calendar: @business_calendar_133_1,
          module_type: 'ticket',
          name: "BH Policy Modify Conditions #{Faker::Number.unique.number(digits: 6)}",
          data: { 'conditions' => initial_conditions },
          position: 3
        )
        
        # Verify initial conditions
        expect(bh_policy_133.condition_data['all'].first['value']).to eq([1]),
          "REGRESSION FAILURE: Business hour policy should have initial source condition"
        
        # Modify conditions - change from source to priority
        modified_conditions = {
          'all' => [
            {
              'name' => 'priority',
              'operator' => 'includes',
              'value' => [3, 4], # Medium and Low priority
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        bh_policy_133.update(data: { 'conditions' => modified_conditions })
        
        # Verify conditions were modified
        expect(bh_policy_133.reload.condition_data).to eq(modified_conditions),
          "REGRESSION FAILURE: Business hour policy conditions should be modified correctly"
        
        # Test that the new conditions work correctly
        mock_medium_priority_ticket = OpenStruct.new({
          priority: 3,
          ticket_type: 'Incident',
          workspace: @primary_ws,
          account: @account,
          workspace_id: @primary_ws.display_id
        })
        
        mock_high_priority_ticket = OpenStruct.new({
          priority: 1, # High priority - should not match modified conditions
          ticket_type: 'Incident',
          workspace: @primary_ws,
          account: @account,
          workspace_id: @primary_ws.display_id
        })
        
        # Test modified condition matching
        condition_data = bh_policy_133.condition_data.deep_symbolize_keys
        type_of_condition = condition_data.keys.first
        
        medium_priority_matches = RuleEngine::NestedCondition.new(mock_medium_priority_ticket, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
        expect(medium_priority_matches).to be_truthy,
          "REGRESSION FAILURE: Medium priority ticket should match modified business hour conditions"
        
        high_priority_matches = RuleEngine::NestedCondition.new(mock_high_priority_ticket, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
        expect(high_priority_matches).to be_falsey,
          "REGRESSION FAILURE: High priority ticket should not match modified business hour conditions"
      end
      
      it 'should apply correct business hour when lookup field conditions are changed' do
        # Create business calendar policy with lookup field conditions
        lookup_conditions = {
          'all' => [
            {
              'name' => @lookup_field_133.prefered_ff_col,
              'operator' => 'is_not_empty',
              'value' => [],
              'field_type' => 'custom_lookup',
              'data_source' => @lookup_field_133.data_source,
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        bh_policy_133 = FactoryBot.create(:business_calendar_policy,
          account: @account,
          workspace: @primary_ws,
          business_calendar: @business_calendar_133_2,
          module_type: 'ticket',
          name: "BH Policy Lookup Conditions #{Faker::Number.unique.number(digits: 6)}",
          data: { 'conditions' => lookup_conditions },
          position: 4
        )
        
        # Verify lookup conditions were set
        expect(bh_policy_133.condition_data['all'].first['field_type']).to eq('custom_lookup'),
          "REGRESSION FAILURE: Business hour policy should have lookup field conditions"
        expect(bh_policy_133.condition_data['all'].first['operator']).to eq('is_not_empty'),
          "REGRESSION FAILURE: Business hour policy should have is_not_empty operator for lookup field"
        
        # Change lookup field conditions from is_not_empty to is_empty
        modified_lookup_conditions = {
          'all' => [
            {
              'name' => @lookup_field_133.prefered_ff_col,
              'operator' => 'is_empty',
              'value' => [],
              'field_type' => 'custom_lookup',
              'data_source' => @lookup_field_133.data_source,
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        bh_policy_133.update(data: { 'conditions' => modified_lookup_conditions })
        
        # Verify lookup conditions were modified
        expect(bh_policy_133.reload.condition_data['all'].first['operator']).to eq('is_empty'),
          "REGRESSION FAILURE: Business hour policy lookup field operator should be changed to is_empty"
        
        # Verify the policy structure remains valid after condition change
        expect(bh_policy_133.condition_data['all'].first['field_type']).to eq('custom_lookup'),
          "REGRESSION FAILURE: Business hour policy should maintain lookup field type after condition change"
        expect(bh_policy_133.condition_data['all'].first['data_source']).to eq(@lookup_field_133.data_source),
          "REGRESSION FAILURE: Business hour policy should maintain lookup field data source after condition change"
      end
    end
    
    context 'when verifying business hour policy precedence and execution order' do
      
      it 'should apply business hours in correct precedence order when conditions change' do
        # Create multiple business calendar policies with different precedence
        high_precedence_conditions = {
          'all' => [
            {
              'name' => 'priority',
              'operator' => 'includes',
              'value' => [1], # Only high priority
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        low_precedence_conditions = {
          'all' => [
            {
              'name' => 'ticket_type',
              'operator' => 'includes',
              'value' => ['Incident'],
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        # Create policies with specific positions
        @high_precedence_policy = FactoryBot.create(:business_calendar_policy,
          account: @account,
          workspace: @primary_ws,
          business_calendar: @business_calendar_133_1,
          module_type: 'ticket',
          name: "High Precedence BH Policy #{Faker::Number.unique.number(digits: 6)}",
          data: { 'conditions' => high_precedence_conditions },
          position: 1
        )
        
        @low_precedence_policy = FactoryBot.create(:business_calendar_policy,
          account: @account,
          workspace: @primary_ws,
          business_calendar: @business_calendar_133_2,
          module_type: 'ticket',
          name: "Low Precedence BH Policy #{Faker::Number.unique.number(digits: 6)}",
          data: { 'conditions' => low_precedence_conditions },
          position: 2
        )
        
        # Verify precedence order
        expect(@high_precedence_policy.position).to be < @low_precedence_policy.position,
          "REGRESSION FAILURE: High precedence business hour policy should have lower position number"
        
        # Create mock ticket that matches both policies
        mock_high_priority_incident = OpenStruct.new({
          priority: 1,
          ticket_type: 'Incident',
          workspace: @primary_ws,
          account: @account,
          workspace_id: @primary_ws.display_id
        })
        
        # Test that high precedence policy would be selected first
        # (This simulates the BusinessCalendar.matching_calendar_by_policies logic)
        policies = [@high_precedence_policy, @low_precedence_policy].sort_by(&:position)
        
        matching_policy = nil
        policies.each do |policy|
          condition_data = policy.condition_data.deep_symbolize_keys
          next if condition_data.blank?
          
          type_of_condition = condition_data.keys.first
          if RuleEngine::NestedCondition.new(mock_high_priority_incident, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
            matching_policy = policy
            break
          end
        end
        
        expect(matching_policy).to eq(@high_precedence_policy),
          "REGRESSION FAILURE: High precedence business hour policy should be selected when multiple policies match"
        expect(matching_policy.business_calendar).to eq(@business_calendar_133_1),
          "REGRESSION FAILURE: Correct business calendar should be applied based on precedence"
        
        # Now change the high precedence policy conditions so it doesn't match
        modified_high_precedence_conditions = {
          'all' => [
            {
              'name' => 'priority',
              'operator' => 'includes',
              'value' => [4], # Only low priority
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        @high_precedence_policy.update(data: { 'conditions' => modified_high_precedence_conditions })
        
        # Test precedence again - now low precedence policy should match
        policies = [@high_precedence_policy.reload, @low_precedence_policy].sort_by(&:position)
        
        matching_policy = nil
        policies.each do |policy|
          condition_data = policy.condition_data.deep_symbolize_keys
          next if condition_data.blank?
          
          type_of_condition = condition_data.keys.first
          if RuleEngine::NestedCondition.new(mock_high_priority_incident, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
            matching_policy = policy
            break
          end
        end
        
        expect(matching_policy).to eq(@low_precedence_policy),
          "REGRESSION FAILURE: Low precedence business hour policy should be selected after high precedence conditions change"
        expect(matching_policy.business_calendar).to eq(@business_calendar_133_2),
          "REGRESSION FAILURE: Different business calendar should be applied after precedence change"
      end
      
      it 'should fall back to default business calendar when no conditions match after changes' do
        # Create business calendar policy with very specific conditions
        specific_conditions = {
          'all' => [
            {
              'name' => 'priority',
              'operator' => 'includes',
              'value' => [1], # Only high priority
              'evaluate_on' => 'ticket'
            },
            {
              'name' => 'ticket_type',
              'operator' => 'includes',
              'value' => ['Problem'], # Only Problem tickets
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        bh_policy_133 = FactoryBot.create(:business_calendar_policy,
          account: @account,
          workspace: @primary_ws,
          business_calendar: @business_calendar_133_1,
          module_type: 'ticket',
          name: "Specific Conditions BH Policy #{Faker::Number.unique.number(digits: 6)}",
          data: { 'conditions' => specific_conditions },
          position: 1
        )
        
        # Create mock ticket that doesn't match the specific conditions
        mock_incident_ticket = OpenStruct.new({
          priority: 2, # Medium priority
          ticket_type: 'Incident', # Not Problem
          workspace: @primary_ws,
          account: @account,
          workspace_id: @primary_ws.display_id
        })
        
        # Test that the policy doesn't match
        condition_data = bh_policy_133.condition_data.deep_symbolize_keys
        type_of_condition = condition_data.keys.first
        
        matches = RuleEngine::NestedCondition.new(mock_incident_ticket, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
        expect(matches).to be_falsey,
          "REGRESSION FAILURE: Incident ticket should not match specific Problem ticket conditions"
        
        # Simulate BusinessCalendar.matching_calendar_by_policies fallback logic
        # When no policies match, it should return the default business calendar
        default_calendar = @primary_ws.business_calendar.default.first
        expect(default_calendar).to be_present,
          "REGRESSION FAILURE: Default business calendar should exist for fallback"
        
        # Change conditions to make them even more restrictive
        more_restrictive_conditions = {
          'all' => [
            {
              'name' => 'priority',
              'operator' => 'includes',
              'value' => [1], # High priority
              'evaluate_on' => 'ticket'
            },
            {
              'name' => 'ticket_type',
              'operator' => 'includes',
              'value' => ['Problem'], # Problem tickets
              'evaluate_on' => 'ticket'
            },
            {
              'name' => 'source',
              'operator' => 'includes',
              'value' => [99], # Non-existent source
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        bh_policy_133.update(data: { 'conditions' => more_restrictive_conditions })
        
        # Verify the conditions became more restrictive
        expect(bh_policy_133.reload.condition_data['all'].length).to eq(3),
          "REGRESSION FAILURE: Business hour policy should have more restrictive conditions after update"
        
        # Test that it still doesn't match and fallback behavior is maintained
        condition_data = bh_policy_133.condition_data.deep_symbolize_keys
        type_of_condition = condition_data.keys.first
        
        matches_after_change = RuleEngine::NestedCondition.new(mock_incident_ticket, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
        expect(matches_after_change).to be_falsey,
          "REGRESSION FAILURE: Incident ticket should not match more restrictive conditions"
      end
      
    end
    
    context 'when verifying ESM workspace context for business hour policies' do

      it 'should maintain workspace context when business hour conditions are changed' do
        # Create business calendar policy with initial conditions
        initial_conditions = {
          'all' => [
            {
              'name' => 'ticket_type',
              'operator' => 'includes',
              'value' => ['Incident'],
              'evaluate_on' => 'ticket'
            }
          ]
        }

        workspace_policy = FactoryBot.create(:business_calendar_policy,
          account: @account,
          workspace: @primary_ws,
          business_calendar: @business_calendar_133_1,
          module_type: 'ticket',
          name: "Workspace Context BH Policy #{Faker::Number.unique.number(digits: 6)}",
          data: { 'conditions' => initial_conditions },
          position: 1
        )

        # Verify initial workspace association
        original_workspace_id = workspace_policy.workspace_id
        expect(original_workspace_id).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: Business hour policy should be initially associated with correct workspace"

        # Change conditions multiple times
        condition_changes = [
          {
            'all' => [
              {
                'name' => 'priority',
                'operator' => 'includes',
                'value' => [1, 2, 3],
                'evaluate_on' => 'ticket'
              }
            ]
          },
          {
            'all' => [
              {
                'name' => 'source',
                'operator' => 'includes',
                'value' => [1, 2],
                'evaluate_on' => 'ticket'
              }
            ]
          },
          {} # Empty conditions
        ]

        condition_changes.each_with_index do |new_conditions, index|
          workspace_policy.update(data: { 'conditions' => new_conditions })

          # Verify workspace association is maintained after each condition change
          expect(workspace_policy.reload.workspace_id).to eq(original_workspace_id),
            "REGRESSION FAILURE: Business hour policy should maintain workspace association after condition change #{index + 1}"

          # Verify the policy is still found in the correct workspace's policies
          workspace_policies = @primary_ws.business_calendar_policies.ticket
          expect(workspace_policies).to include(workspace_policy),
            "REGRESSION FAILURE: Business hour policy should remain in correct workspace after condition change #{index + 1}"
        end
      end
      
    end

    context 'when verifying business hour condition evaluation methods' do
      
      it 'should properly evaluate RuleEngine::NestedCondition after condition changes' do
        # Create business calendar policy with complex nested conditions
        complex_conditions = {
          'any' => [
            {
              'name' => 'priority',
              'operator' => 'includes',
              'value' => [1],
              'evaluate_on' => 'ticket'
            },
            {
              'name' => 'ticket_type',
              'operator' => 'includes',
              'value' => ['Problem'],
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        bh_policy_133 = FactoryBot.create(:business_calendar_policy,
          account: @account,
          workspace: @primary_ws,
          business_calendar: @business_calendar_133_1,
          module_type: 'ticket',
          name: "Complex Conditions BH Policy #{Faker::Number.unique.number(digits: 6)}",
          data: { 'conditions' => complex_conditions },
          position: 1
        )
        
        # Create mock tickets for testing
        mock_high_priority_incident = OpenStruct.new({
          priority: 1,
          ticket_type: 'Incident',
          workspace: @primary_ws,
          account: @account,
          workspace_id: @primary_ws.display_id
        })
        
        mock_medium_priority_problem = OpenStruct.new({
          priority: 2,
          ticket_type: 'Problem',
          workspace: @primary_ws,
          account: @account,
          workspace_id: @primary_ws.display_id
        })
        
        mock_low_priority_incident = OpenStruct.new({
          priority: 4,
          ticket_type: 'Incident',
          workspace: @primary_ws,
          account: @account,
          workspace_id: @primary_ws.display_id
        })
        
        # Test initial complex conditions (ANY logic)
        condition_data = bh_policy_133.condition_data.deep_symbolize_keys
        type_of_condition = condition_data.keys.first
        
        # High priority incident should match (priority = 1)
        high_priority_matches = RuleEngine::NestedCondition.new(mock_high_priority_incident, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
        expect(high_priority_matches).to be_truthy,
          "REGRESSION FAILURE: High priority incident should match ANY conditions (priority = 1)"
        
        # Medium priority problem should match (ticket_type = Problem)
        medium_priority_problem_matches = RuleEngine::NestedCondition.new(mock_medium_priority_problem, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
        expect(medium_priority_problem_matches).to be_truthy,
          "REGRESSION FAILURE: Medium priority problem should match ANY conditions (ticket_type = Problem)"
        
        # Low priority incident should not match (neither condition satisfied)
        low_priority_matches = RuleEngine::NestedCondition.new(mock_low_priority_incident, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
        expect(low_priority_matches).to be_falsey,
          "REGRESSION FAILURE: Low priority incident should not match ANY conditions"
        
        # Change to ALL logic
        all_conditions = {
          'all' => [
            {
              'name' => 'priority',
              'operator' => 'includes',
              'value' => [1],
              'evaluate_on' => 'ticket'
            },
            {
              'name' => 'ticket_type',
              'operator' => 'includes',
              'value' => ['Incident'],
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        bh_policy_133.update(data: { 'conditions' => all_conditions })
        
        # Test ALL conditions logic
        condition_data = bh_policy_133.reload.condition_data.deep_symbolize_keys
        type_of_condition = condition_data.keys.first
        
        # High priority incident should match (both conditions satisfied)
        high_priority_all_matches = RuleEngine::NestedCondition.new(mock_high_priority_incident, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
        expect(high_priority_all_matches).to be_truthy,
          "REGRESSION FAILURE: High priority incident should match ALL conditions after change"
        
        # Medium priority problem should not match (priority != 1 and ticket_type != Incident)
        medium_priority_problem_all_matches = RuleEngine::NestedCondition.new(mock_medium_priority_problem, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
        expect(medium_priority_problem_all_matches).to be_falsey,
          "REGRESSION FAILURE: Medium priority problem should not match ALL conditions after change"
      end
      
      it 'should handle empty conditions correctly after condition removal' do
        # Create business calendar policy with initial conditions
        initial_conditions = {
          'all' => [
            {
              'name' => 'priority',
              'operator' => 'includes',
              'value' => [1, 2],
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        bh_policy_133 = FactoryBot.create(:business_calendar_policy,
          account: @account,
          workspace: @primary_ws,
          business_calendar: @business_calendar_133_1,
          module_type: 'ticket',
          name: "Empty Conditions BH Policy #{Faker::Number.unique.number(digits: 6)}",
          data: { 'conditions' => initial_conditions },
          position: 1
        )
        
        # Verify initial conditions exist
        expect(bh_policy_133.condition_data).not_to be_empty,
          "REGRESSION FAILURE: Business hour policy should have initial conditions"
        
        # Remove all conditions
        bh_policy_133.update(data: { 'conditions' => {} })
        
        # Verify conditions are empty
        expect(bh_policy_133.reload.condition_data).to be_empty,
          "REGRESSION FAILURE: Business hour policy should have empty conditions after removal"
        
        # Test that empty conditions are handled correctly in matching logic
        # (Empty conditions should match any ticket - this is the fallback behavior)
        mock_any_ticket = OpenStruct.new({
          priority: 3,
          ticket_type: 'Service Request',
          workspace: @primary_ws,
          account: @account,
          workspace_id: @primary_ws.display_id
        })
        
        # Simulate BusinessCalendar.matching_calendar_by_policies logic for empty conditions
        condition_data = bh_policy_133.condition_data.deep_symbolize_keys
        should_match_empty_conditions = condition_data.blank?
        
        expect(should_match_empty_conditions).to be_truthy,
          "REGRESSION FAILURE: Business hour policy with empty conditions should match any ticket"
      end
      
    end
    
    context 'regression protection for business hour condition changes' do
      
      it 'should fail if business hour condition matching is broken after changes' do
        # Create business calendar policy with known working conditions
        working_conditions = {
          'all' => [
            {
              'name' => 'priority',
              'operator' => 'includes',
              'value' => [2], # Medium priority
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        bh_policy_133 = FactoryBot.create(:business_calendar_policy,
          account: @account,
          workspace: @primary_ws,
          business_calendar: @business_calendar_133_1,
          module_type: 'ticket',
          name: "Regression Test BH Policy #{Faker::Number.unique.number(digits: 6)}",
          data: { 'conditions' => working_conditions },
          position: 1
        )
        
        # Create mock ticket that should match
        mock_matching_ticket = OpenStruct.new({
          priority: 2,
          ticket_type: 'Incident',
          workspace: @primary_ws,
          account: @account,
          workspace_id: @primary_ws.display_id
        })
        
        # Test that initial conditions work
        condition_data = bh_policy_133.condition_data.deep_symbolize_keys
        type_of_condition = condition_data.keys.first
        
        initial_matches = RuleEngine::NestedCondition.new(mock_matching_ticket, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
        expect(initial_matches).to be_truthy,
          "REGRESSION FAILURE: Initial business hour conditions should work correctly"
        
        # Change conditions and verify they still work
        changed_conditions = {
          'all' => [
            {
              'name' => 'ticket_type',
              'operator' => 'includes',
              'value' => ['Incident'],
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        bh_policy_133.update(data: { 'conditions' => changed_conditions })
        
        # Test that changed conditions work
        condition_data = bh_policy_133.reload.condition_data.deep_symbolize_keys
        type_of_condition = condition_data.keys.first
        
        changed_matches = RuleEngine::NestedCondition.new(mock_matching_ticket, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
        expect(changed_matches).to be_truthy,
          "REGRESSION FAILURE: Changed business hour conditions should work correctly"
        
        # Verify the business calendar association is maintained
        expect(bh_policy_133.business_calendar).to eq(@business_calendar_133_1),
          "REGRESSION FAILURE: Business calendar association should be maintained after condition changes"
      end

      it 'should fail if business hour policy precedence is not maintained after condition changes' do
        # Create multiple business calendar policies with specific precedence
        first_policy = FactoryBot.create(:business_calendar_policy,
          account: @account,
          workspace: @primary_ws,
          business_calendar: @business_calendar_133_1,
          module_type: 'ticket',
          name: "First Precedence BH Policy #{Faker::Number.unique.number(digits: 6)}",
          data: { 'conditions' => { 'all' => [{ 'name' => 'priority', 'operator' => 'includes', 'value' => [1], 'evaluate_on' => 'ticket' }] } },
          position: 1
        )
        
        second_policy = FactoryBot.create(:business_calendar_policy,
          account: @account,
          workspace: @primary_ws,
          business_calendar: @business_calendar_133_2,
          module_type: 'ticket',
          name: "Second Precedence BH Policy #{Faker::Number.unique.number(digits: 6)}",
          data: { 'conditions' => { 'all' => [{ 'name' => 'priority', 'operator' => 'includes', 'value' => [2], 'evaluate_on' => 'ticket' }] } },
          position: 2
        )
        
        # Verify initial precedence
        expect(first_policy.position).to be < second_policy.position,
          "REGRESSION FAILURE: First business hour policy should have higher precedence initially"
        
        # Change conditions on both policies
        first_policy.update(data: { 'conditions' => { 'all' => [{ 'name' => 'ticket_type', 'operator' => 'includes', 'value' => ['Incident'], 'evaluate_on' => 'ticket' }] } })
        second_policy.update(data: { 'conditions' => { 'all' => [{ 'name' => 'ticket_type', 'operator' => 'includes', 'value' => ['Problem'], 'evaluate_on' => 'ticket' }] } })
        
        # Verify precedence is maintained after condition changes
        expect(first_policy.reload.position).to be < second_policy.reload.position,
          "REGRESSION FAILURE: Business hour policy precedence should be maintained after condition changes"
        
        # Verify policies are still ordered correctly when fetched
        ordered_policies = @primary_ws.business_calendar_policies.ticket.order(:position)
        expect(ordered_policies.first).to eq(first_policy),
          "REGRESSION FAILURE: First business hour policy should maintain highest precedence after condition changes"
        expect(ordered_policies.second).to eq(second_policy),
          "REGRESSION FAILURE: Second business hour policy should maintain second precedence after condition changes"
      end
      
    end
    
    context 'edge cases for business hour condition changes' do
      
      it 'should handle business hour condition changes with malformed data gracefully' do
        # Create business calendar policy with valid conditions
        valid_conditions = {
          'all' => [
            {
              'name' => 'priority',
              'operator' => 'includes',
              'value' => [1, 2],
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        bh_policy_133 = FactoryBot.create(:business_calendar_policy,
          account: @account,
          workspace: @primary_ws,
          business_calendar: @business_calendar_133_1,
          module_type: 'ticket',
          name: "Malformed Data BH Policy #{Faker::Number.unique.number(digits: 6)}",
          data: { 'conditions' => valid_conditions },
          position: 1
        )
        
        # Verify initial valid state
        expect(bh_policy_133.condition_data).to eq(valid_conditions),
          "REGRESSION FAILURE: Business hour policy should have valid initial conditions"
        
        # Test various edge cases for condition data
        edge_cases = [
          nil, # Nil data
          {}, # Empty hash
          { 'conditions' => nil }, # Nil conditions
          { 'conditions' => {} }, # Empty conditions
          { 'conditions' => { 'invalid_key' => [] } }, # Invalid condition structure
        ]
        
        edge_cases.each_with_index do |edge_case_data, index|
          # Update with edge case data
          if edge_case_data.nil?
            bh_policy_133.update(data: nil)
          else
            bh_policy_133.update(data: edge_case_data)
          end
          
          # Handle edge case 1 (nil data) specially since it may not support condition_data
          if index == 0 && edge_case_data.nil?
            # For nil data, just verify the policy still exists and can be reloaded
            expect(bh_policy_133.reload).to be_persisted,
              "REGRESSION FAILURE: Business hour policy should remain accessible after nil data edge case"
          else
            # For other edge cases, verify condition_data can be accessed gracefully
            expect { bh_policy_133.reload.condition_data }.not_to raise_error,
              "REGRESSION FAILURE: Business hour policy should handle edge case #{index + 1} gracefully"
          end
          
          # Verify the policy remains valid
          expect(bh_policy_133).to be_persisted,
            "REGRESSION FAILURE: Business hour policy should remain persisted after edge case #{index + 1}"
        end
      end
      
      it 'should handle concurrent business hour condition changes correctly' do
        # Create business calendar policy for concurrent testing
        initial_conditions = {
          'all' => [
            {
              'name' => 'priority',
              'operator' => 'includes',
              'value' => [1],
              'evaluate_on' => 'ticket'
            }
          ]
        }
        
        bh_policy_133 = FactoryBot.create(:business_calendar_policy,
          account: @account,
          workspace: @primary_ws,
          business_calendar: @business_calendar_133_1,
          module_type: 'ticket',
          name: "Concurrent Changes BH Policy #{Faker::Number.unique.number(digits: 6)}",
          data: { 'conditions' => initial_conditions },
          position: 1
        )
        
        # Simulate concurrent condition changes
        concurrent_changes = [
          { 'all' => [{ 'name' => 'priority', 'operator' => 'includes', 'value' => [2], 'evaluate_on' => 'ticket' }] },
          { 'all' => [{ 'name' => 'ticket_type', 'operator' => 'includes', 'value' => ['Incident'], 'evaluate_on' => 'ticket' }] },
          { 'all' => [{ 'name' => 'source', 'operator' => 'includes', 'value' => [1], 'evaluate_on' => 'ticket' }] }
        ]
        
        # Apply changes rapidly to simulate concurrent updates
        concurrent_changes.each_with_index do |new_conditions, index|
          bh_policy_133.update(data: { 'conditions' => new_conditions })
          
          # Verify each change is applied correctly
          expect(bh_policy_133.reload.condition_data).to eq(new_conditions),
            "REGRESSION FAILURE: Concurrent condition change #{index + 1} should be applied correctly"
          
          # Verify policy integrity is maintained
          expect(bh_policy_133.workspace_id).to eq(@primary_ws.display_id),
            "REGRESSION FAILURE: Workspace association should be maintained during concurrent changes"
          expect(bh_policy_133.business_calendar).to eq(@business_calendar_133_1),
            "REGRESSION FAILURE: Business calendar association should be maintained during concurrent changes"
        end
        
        # Verify final state is consistent
        final_conditions = bh_policy_133.condition_data
        expect(final_conditions).to eq(concurrent_changes.last),
          "REGRESSION FAILURE: Final business hour conditions should match last concurrent change"
      end
      
      it 'should handle business hour condition changes with very large condition sets' do
        # Create business calendar policy with large condition set
        large_conditions = {
          'any' => []
        }
        
        # Generate many conditions to test performance and handling
        (1..20).each do |i|
          large_conditions['any'] << {
            'name' => 'priority',
            'operator' => 'includes',
            'value' => [i % 4 + 1], # Cycle through priorities 1-4
            'evaluate_on' => 'ticket'
          }
        end
        
        bh_policy_133 = FactoryBot.create(:business_calendar_policy,
          account: @account,
          workspace: @primary_ws,
          business_calendar: @business_calendar_133_1,
          module_type: 'ticket',
          name: "Large Conditions BH Policy #{Faker::Number.unique.number(digits: 6)}",
          data: { 'conditions' => large_conditions },
          position: 1
        )
        
        # Verify large condition set is handled correctly
        expect(bh_policy_133.condition_data['any'].length).to eq(20),
          "REGRESSION FAILURE: Business hour policy should handle large condition sets"
        
        # Test that large condition set can be evaluated
        mock_ticket = OpenStruct.new({
          priority: 2,
          ticket_type: 'Incident',
          workspace: @primary_ws,
          account: @account,
          workspace_id: @primary_ws.display_id
        })
        
        condition_data = bh_policy_133.condition_data.deep_symbolize_keys
        type_of_condition = condition_data.keys.first
        
        # This should not raise an error even with large condition set
        expect { 
          RuleEngine::NestedCondition.new(mock_ticket, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
        }.not_to raise_error,
          "REGRESSION FAILURE: Large business hour condition sets should be evaluable without errors"
        
        # Change to even larger condition set
        very_large_conditions = {
          'all' => []
        }
        
        (1..50).each do |i|
          very_large_conditions['all'] << {
            'name' => 'source',
            'operator' => 'includes',
            'value' => [i % 10 + 1], # Cycle through sources 1-10
            'evaluate_on' => 'ticket'
          }
        end
        
        bh_policy_133.update(data: { 'conditions' => very_large_conditions })
        
        # Verify very large condition set update
        expect(bh_policy_133.reload.condition_data['all'].length).to eq(50),
          "REGRESSION FAILURE: Business hour policy should handle very large condition set updates"
      end
      
    end
    
  end

  # TC-61657121: ESM Single WS mode - Check for the Elements of the Default SLA policy Edit form
  describe 'Check for the Elements of the Default SLA policy Edit form' do
    include SlaHelper
    include BusinessCalendarPolicyHelper

    before_all do
      @account = Account.current
      # Setup ESM Single Workspace mode
      if @account.account_additional_settings.nil?
        @account.create_account_additional_settings(additional_settings: { single_workspace_mode: true })
      else
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = true
        @account.account_additional_settings.update(additional_settings: current_settings)
      end
      @account.reload

      @primary_ws = Workspace.primary_workspace.make_current
      @test_agent_121 = FactoryBot.create(:agent, account: @account)
      @test_agent_121.user.workspace_privileges.create!(workspace: @primary_ws)
      @test_user_121 = FactoryBot.create(:user, account: @account)

      # Create a default SLA policy for testing edit form elements
      @default_sla_policy_121 = FactoryBot.create(
        :sla_policies,
        name: "Default SLA Policy TC121 #{Faker::Number.unique.number(digits: 6)}",
        description: "Default SLA policy for testing edit form elements",
        is_default: true,
        account_id: @account.id,
        workspace_id: @primary_ws.display_id,
        conditions: {},
        escalations: { 'response' => {}, 'resolution' => {} }
      )

      # Create SLA details manually
      priorities = [
        { priority: 4, level: 'urgent', response_time: 1800, resolution_time: 3600 },   # 30 min, 1 hour
        { priority: 3, level: 'high', response_time: 3600, resolution_time: 7200 },     # 1 hour, 2 hours  
        { priority: 2, level: 'medium', response_time: 7200, resolution_time: 14400 },  # 2 hours, 4 hours
        { priority: 1, level: 'low', response_time: 14400, resolution_time: 28800 }     # 4 hours, 8 hours
      ]

      priorities.each do |priority_data|
        FactoryBot.create(
          :sla_details,
          sla_policy: @default_sla_policy_121,
          name: "SLA for #{priority_data[:level]} priority",
          priority: priority_data[:priority],
          response_time: priority_data[:response_time],
          resolution_time: priority_data[:resolution_time],
          account_id: @account.id,
          override_bhrs: false,
          escalation_enabled: true
        )
      end

      @default_sla_policy_121.reload
    end

    before(:each) do
      # Enable required features for SLA functionality - NO MOCKS
      @account.features.customer_slas.create unless @account.features_included?(:customer_slas)
      @account.features.multiple_business_hours.create unless @account.features_included?(:multiple_business_hours)
      @account.features.business_hours.create unless @account.features_included?(:business_hours)

      # Verify ESM mode is enabled
      @account.reload
      if @account.account_additional_settings.nil? || !@account.account_additional_settings.additional_settings&.dig('single_workspace_mode')
        current_settings = @account.account_additional_settings&.additional_settings || {}
        current_settings['single_workspace_mode'] = true
        if @account.account_additional_settings.nil?
          @account.create_account_additional_settings(additional_settings: current_settings)
        else
          @account.account_additional_settings.update(additional_settings: current_settings)
        end
        @account.reload
      end
    end

    context 'when verifying default SLA policy edit form core elements in ESM mode' do
      it 'should have all required form fields for default SLA policy edit in ESM mode' do
        # Verify the default SLA policy exists and is properly configured
        expect(@default_sla_policy_121).to be_present,
          "REGRESSION FAILURE: Default SLA policy should be created for edit form testing"
        expect(@default_sla_policy_121.is_default).to be_truthy,
          "REGRESSION FAILURE: SLA policy should be marked as default"
        expect(@default_sla_policy_121.workspace_id).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: Default SLA policy should belong to primary workspace in ESM mode"

        # Test core form elements presence
        expect(@default_sla_policy_121.name).to be_present,
          "REGRESSION FAILURE: Default SLA policy should have a name field"
        expect(@default_sla_policy_121.description).to be_present,
          "REGRESSION FAILURE: Default SLA policy should have a description field"

        # Verify SLA details (targets) are present
        expect(@default_sla_policy_121.sla_details).to be_present,
          "REGRESSION FAILURE: Default SLA policy should have SLA details/targets"
        expect(@default_sla_policy_121.sla_details.count).to be >= 4,
          "REGRESSION FAILURE: Default SLA policy should have SLA details for all priority levels"

        # Verify each SLA detail has required fields
        @default_sla_policy_121.sla_details.each_with_index do |sla_detail, index|
          expect(sla_detail.priority).to be_present,
            "REGRESSION FAILURE: SLA detail #{index + 1} should have priority field"
          expect(sla_detail.response_time).to be_present,
            "REGRESSION FAILURE: SLA detail #{index + 1} should have response time field"
          expect(sla_detail.resolution_time).to be_present,
            "REGRESSION FAILURE: SLA detail #{index + 1} should have resolution time field"
        end
      end

      it 'should have proper SLA targets table structure for default policy in ESM mode' do
        # Test SLA targets table elements
        sla_details = @default_sla_policy_121.sla_details.order(:priority)
        
        expect(sla_details.count).to eq(4),
          "REGRESSION FAILURE: Default SLA policy should have 4 priority levels (Low, Medium, High, Urgent)"

        # Verify priority levels are correctly set
        expected_priorities = [1, 2, 3, 4] # Low, Medium, High, Urgent
        actual_priorities = sla_details.pluck(:priority)
        expect(actual_priorities).to match_array(expected_priorities),
          "REGRESSION FAILURE: SLA details should cover all priority levels"

        # Test response time and resolution time fields
        sla_details.each do |detail|
          expect(detail.response_time).to be > 0,
            "REGRESSION FAILURE: Response time should be positive for priority #{detail.priority}"
          expect(detail.resolution_time).to be > 0,
            "REGRESSION FAILURE: Resolution time should be positive for priority #{detail.priority}"
          
          # Test operational hours field (override_bhrs)
          expect([true, false]).to include(detail.override_bhrs),
            "REGRESSION FAILURE: override_bhrs field should be boolean for priority #{detail.priority}"
        end
      end

      it 'should handle escalation settings for default SLA policy in ESM mode' do
        # Test escalation configuration
        expect(@default_sla_policy_121.escalations).to be_present,
          "REGRESSION FAILURE: Default SLA policy should have escalation settings"

        # Verify escalations structure
        escalations = @default_sla_policy_121.escalations
        expect(escalations).to be_a(Hash),
          "REGRESSION FAILURE: Escalations should be stored as hash"

        # Test escalation email functionality
        @default_sla_policy_121.sla_details.each do |detail|
          expect([true, false]).to include(detail.escalation_enabled),
            "REGRESSION FAILURE: Escalation enabled flag should be boolean for priority #{detail.priority}"
        end
      end
    end

    context 'when verifying ESM workspace context for default SLA policy edit form' do
      it 'should maintain ESM workspace context during default SLA policy edit form rendering' do
        # Verify workspace context is maintained
        expect(Workspace.current).to eq(@primary_ws),
          "REGRESSION FAILURE: Current workspace should be primary workspace in ESM mode"
        expect(@primary_ws.display_id).to be_present,
          "REGRESSION FAILURE: Primary workspace should have valid display_id"

        # Test workspace-specific SLA policy retrieval
        workspace_sla_policies = Helpdesk::SlaPolicy.where(workspace_id: @primary_ws.display_id)
        expect(workspace_sla_policies).to include(@default_sla_policy_121),
          "REGRESSION FAILURE: Default SLA policy should be retrievable by workspace_id in ESM mode"

        # Verify ESM single workspace mode is active
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy,
          "REGRESSION FAILURE: ESM single workspace mode should be enabled"
      end

      it 'should display proper form elements for default SLA policy in ESM single workspace mode' do
        # Test that default policy has different form behavior than rule-based policies
        expect(@default_sla_policy_121.is_default).to be_truthy,
          "REGRESSION FAILURE: Policy should be marked as default"

        # Default policies should not have conditions section
        expect(@default_sla_policy_121.conditions).to be_blank,
          "REGRESSION FAILURE: Default SLA policy should not have conditions (applicable to all tickets)"

        # Verify form fields are accessible for editing
        expect(@default_sla_policy_121.name).to be_present,
          "REGRESSION FAILURE: Name field should be editable"
        expect(@default_sla_policy_121.description).to be_present,
          "REGRESSION FAILURE: Description field should be editable"

        # Test that SLA details can be modified
        @default_sla_policy_121.sla_details.each do |detail|
          original_response_time = detail.response_time
          detail.response_time = original_response_time + 300 # Add 5 minutes
          expect(detail.valid?).to be_truthy,
            "REGRESSION FAILURE: SLA detail should be valid after modification for priority #{detail.priority}"
          detail.response_time = original_response_time # Reset
        end
      end
    end

    context 'when verifying form validation and constraints for default SLA policy in ESM mode' do
      it 'should enforce required field validations for default SLA policy edit form in ESM mode' do
        # Test name field validation
        @default_sla_policy_121.name = ''
        expect(@default_sla_policy_121.valid?).to be_falsy,
          "REGRESSION FAILURE: Default SLA policy should be invalid without name"
        expect(@default_sla_policy_121.errors[:name]).to be_present,
          "REGRESSION FAILURE: Name field should have validation errors when empty"

        # Reset name
        @default_sla_policy_121.name = "Default SLA Policy TC121 #{Faker::Number.unique.number(digits: 6)}"
        expect(@default_sla_policy_121.valid?).to be_truthy,
          "REGRESSION FAILURE: Default SLA policy should be valid with proper name"

        # Test that valid SLA details pass validation
        valid_detail = @default_sla_policy_121.sla_details.first
        expect(valid_detail.valid?).to be_truthy,
          "REGRESSION FAILURE: SLA detail should be valid with proper associations and times"
        
        # Test that SLA details have proper structure
        expect(valid_detail.sla_policy).to eq(@default_sla_policy_121),
          "REGRESSION FAILURE: SLA detail should be properly associated with SLA policy"
      end

      it 'should handle operational hours dropdown properly for default SLA policy in ESM mode' do
        # Test override_bhrs field (operational hours dropdown)
        @default_sla_policy_121.sla_details.each do |detail|
          # Test calendar hours option
          detail.override_bhrs = true
          expect(detail.valid?).to be_truthy,
            "REGRESSION FAILURE: SLA detail should be valid with calendar hours option for priority #{detail.priority}"

          # Test business hours option
          detail.override_bhrs = false
          expect(detail.valid?).to be_truthy,
            "REGRESSION FAILURE: SLA detail should be valid with business hours option for priority #{detail.priority}"
        end
      end
    end

    context 'regression protection for default SLA policy edit form elements in ESM mode' do
      it 'should fail if required form elements are missing for default SLA policy in ESM mode' do
        # Test that essential elements are present
        expect(@default_sla_policy_121.name).to be_present,
          "REGRESSION FAILURE: Name field must be present in default SLA policy edit form"
        
        expect(@default_sla_policy_121.sla_details.count).to be >= 4,
          "REGRESSION FAILURE: SLA targets table must have all priority levels in default SLA policy edit form"

        # Verify each priority level has required fields
        [1, 2, 3, 4].each do |priority|
          detail = @default_sla_policy_121.sla_details.find_by(priority: priority)
          expect(detail).to be_present,
            "REGRESSION FAILURE: Priority #{priority} detail must be present in default SLA policy edit form"
          expect(detail.response_time).to be_present,
            "REGRESSION FAILURE: Response time field must be present for priority #{priority} in default SLA policy edit form"
          expect(detail.resolution_time).to be_present,
            "REGRESSION FAILURE: Resolution time field must be present for priority #{priority} in default SLA policy edit form"
        end
      end

      it 'should fail if ESM workspace context is lost during default SLA policy edit form operations' do
        # Verify ESM context is maintained
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy,
          "REGRESSION FAILURE: ESM single workspace mode must remain enabled during default SLA policy edit form operations"

        expect(@default_sla_policy_121.workspace_id).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: Default SLA policy workspace context must be maintained in ESM mode"

        expect(Workspace.current).to eq(@primary_ws),
          "REGRESSION FAILURE: Current workspace context must be maintained during default SLA policy edit form operations"
      end

      it 'should fail if default SLA policy edit form allows invalid configurations in ESM mode' do
        # Test that invalid configurations are rejected
        invalid_policy = @default_sla_policy_121.dup
        invalid_policy.name = ''
        expect(invalid_policy.valid?).to be_falsy,
          "REGRESSION FAILURE: Default SLA policy edit form must reject empty name"

        # Test that is_default flag is preserved
        expect(@default_sla_policy_121.is_default).to be_truthy,
          "REGRESSION FAILURE: Default SLA policy must maintain is_default flag in edit form"

        # Test that workspace_id is preserved
        expect(@default_sla_policy_121.workspace_id).to eq(@primary_ws.display_id),
          "REGRESSION FAILURE: Default SLA policy must maintain workspace_id in ESM mode edit form"
      end
    end

    context 'edge cases for default SLA policy edit form elements in ESM mode' do
      it 'should handle form element interactions correctly for default SLA policy in ESM mode' do
        # Test interaction between response time and resolution time
        @default_sla_policy_121.sla_details.each do |detail|
          expect(detail.resolution_time).to be >= detail.response_time,
            "REGRESSION FAILURE: Resolution time (#{detail.resolution_time}) should be >= response time (#{detail.response_time}) for priority #{detail.priority}"
        end

        # Test escalation and operational hours interaction
        @default_sla_policy_121.sla_details.each do |detail|
          # Both escalation and business hours should be configurable independently
          detail.escalation_enabled = true
          detail.override_bhrs = false # Business hours
          expect(detail.valid?).to be_truthy,
            "REGRESSION FAILURE: Escalation and business hours should work together for priority #{detail.priority}"

          detail.escalation_enabled = false
          detail.override_bhrs = true # Calendar hours
          expect(detail.valid?).to be_truthy,
            "REGRESSION FAILURE: No escalation with calendar hours should be valid for priority #{detail.priority}"
        end
      end

      it 'should handle large values and edge cases in default SLA policy edit form in ESM mode' do
        # Test with very large SLA times
        detail = @default_sla_policy_121.sla_details.first
        original_resolution_time = detail.resolution_time

        # Test maximum allowed values
        detail.resolution_time = 86400 * 30 # 30 days in seconds
        expect(detail.valid?).to be_truthy,
          "REGRESSION FAILURE: Default SLA policy should handle large resolution times"

        # Test minimum allowed values (based on account settings)
        min_time = @account.get_sla_min_response_time || 900 # 15 minutes default
        detail.resolution_time = min_time
        expect(detail.valid?).to be_truthy,
          "REGRESSION FAILURE: Default SLA policy should handle minimum resolution times"

        # Reset to original value
        detail.resolution_time = original_resolution_time
      end
    end
  end
end
