# frozen_string_literal: true
require 'spec_helper'

describe ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer do
  setup :activate_authlogic
  include ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer
  include ActivitiesLog::Transformers::Modules::ConditionNodesTransformer

  before(:each) do
    @account.reload
    @account.make_current
  end

  context 'workflow' do
    it 'should transform renamed Change Type field choice' do
      option_id = 1
      result = get_type_for_module(option_id, :change)
      compare = Itil::ChangeConstants.translate_change_type(option_id)
      expect(result).to eql(compare)
    end

    it 'should transform renamed Risk field choice' do
      option_id = 2
      result = get_risk_hash(option_id)
      compare = Itil::ChangeConstants.translate_risk_type_name(option_id)
      expect(result).to eql(compare)
    end

    it 'should transform renamed Impact field choice' do
      option_id = 3
      result = get_impact_for_module(option_id, :change)
      compare = Itil::ChangeConstants.translate_impact_name(option_id)
      expect(result).to eql(compare)
    end

    it 'should transform customized urgency field options' do
      id = 2
      result = get_dropdown_values('urgency'.to_sym, id)
      compare = TicketConstants.translate_urgency_name(id)
      expect(result).to eq(compare)
    end

    it 'should transform customized priority field options' do
      id = 4
      result = get_priority_for_module(id, 'ticket'.to_sym)
      compare = TicketConstants.translate_priority_name(id)
      expect(result).to eq(compare)
    end

    # Ensures get_dropdown_values hits the :priority / :impact case arm (workflow_nodes_transformer.rb).
    it 'maps priority and impact through get_*_for_module when using get_dropdown_values' do
      pid = 4
      expect(get_dropdown_values(:priority, pid, :ticket)).to eq(get_priority_for_module(pid, :ticket))
      iid = 3
      expect(get_dropdown_values(:impact, iid, :ticket)).to eq(get_impact_for_module(iid, :ticket))
    end

    it 'should transform customized impact field options' do
      id = 3
      result = get_impact_for_module(id, 'ticket'.to_sym)
      compare = TicketConstants.translate_impact_name(id)
      expect(result).to eq(compare)
    end

    it 'should transform author labels' do
      field_name = :author_type
      field_value = 'User'
      result = get_dropdown_values(field_name, field_value)
      compare = Cmdb::CmdbHelper::AUTHORS_LABEL[field_value]
      expect(result).to eq(compare)
    end

    it 'should transform requested item stage labels' do
      r1 = get_dropdown_values(:requested_item_stage, 'requested')
      r2 = get_dropdown_values(:requested_item_stage, '--')
      expect(r1).to eq(I18n.t('catalog.activities.requested_item.stage.requested'))
      expect(r2).to eq(I18n.t('any_val.any'))
    end

    it 'maps approval_status ids through Itil::Approval name keys' do
      key = Itil::Approval::APPROVAL_NAMES_BY_KEY.keys.first
      skip 'no approval keys in fixture' if key.nil?

      result = get_dropdown_values(:approval_status, key)
      expect(result).to eq(I18n.t("itil.ticket.approvals.#{Itil::Approval::APPROVAL_NAMES_BY_KEY[key]}"))
    end

    it 'maps ticket_type through get_type_for_module' do
      id = 1
      expect(get_dropdown_values(:ticket_type, id.to_s, :ticket)).to eq(get_type_for_module(id.to_s, :ticket))
    end

    it 'maps notify_before, due_in, and customer_feedback through hash helpers' do
      expect(get_dropdown_values(:notify_before, 1)).to eq(get_notify_before_hash(1))
      expect(get_dropdown_values(:due_in, 1)).to eq(get_due_in_hash(1))
      expect(get_dropdown_values(:customer_feedback, 1)).to eq(get_customer_feedback_hash(1))
    end

    it 'resolves major_incident_type from ticket_fields picklist' do
      field_name = :"major_incident_type_#{Account.current.id}"
      pv = double('PicklistVal', id: 77, value: 'Major Type Lbl')
      field = double('Field', name: "#{field_name}", picklist_values: [pv])
      allow(Account.current).to receive(:ticket_fields_from_cache).and_return([field])
      expect(get_dropdown_values(:major_incident_type, 77)).to eq('Major Type Lbl')
    end

    it 'enters case in get_dropdown_values and passthroughs string when resolution blank and reader audit is on' do
      allow(Account.current).to receive(:er_wf_reader_audit_log?).and_return(true)
      token = 'R9.unresolved_field'
      expect(get_dropdown_values(:not_a_real_dropdown_key, token)).to eq(token)
    end

    # Targets the case-statement entry on line 27 plus the reader-audit unresolved
    # passthrough on line 46 of workflow_nodes_transformer.rb. We use a value that does
    # NOT match any passthrough rule (must contain a non-[a-z0-9_] char and not start with R+digit)
    # so we enter the case statement and case branch resolves to blank.
    it 'returns raw string when case branch resolves blank, reader audit is on, and value is non-passthrough string' do
      allow(Account.current).to receive_messages(er_wf_reader_audit_log?: true, er_subflow_list?: false)
      raw = 'Invalid Value'
      expect(get_dropdown_values(:urgency, raw)).to eq(raw)
    end
  end

  describe '#node_initialise' do
    it 'remaps ittask module_type from parent target_type' do
      changes = {
        content: {
          changes: { target_type: :parent_ticket },
          properties: { module_type: 'ittask' }
        }
      }
      node_initialise(changes, :update)
      expect(@module_type).to eq(:ticket)
      expect(@workflow_module_type).to eq(:ittask)
    end
  end

  # Happy Scenario: Testing early return for dynamic reference values in get_dropdown_values
  describe '#get_dropdown_values - INPUT_DATA and dot notation handling' do
    before(:each) do
      @module_type = :ticket
    end

    # Happy Scenario: Testing behavior when er_subflow_list flag is ENABLED
    context 'when er_subflow_list flag is enabled' do
      before(:each) do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after(:each) do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      context 'when field_value contains INPUT_DATA constant' do
        it 'returns field_value unchanged' do
          # Happy Scenario: Dynamic input data reference should not be transformed when flag enabled
          field_name = :priority
          field_value = 'Input Data'

          result = get_dropdown_values(field_name, field_value)

          expect(result).to eq('Input Data')
        end

        it 'returns field_value unchanged with additional text' do
          # Happy Scenario: Partial INPUT_DATA match should also return unchanged when flag enabled
          field_name = :urgency
          field_value = 'Use Input Data from form'

          result = get_dropdown_values(field_name, field_value)

          expect(result).to eq('Use Input Data from form')
        end
      end

      context 'when field_value contains dot notation' do
        it 'returns field_value unchanged for simple dot notation' do
          # Happy Scenario: Dot notation reference like "ticket.priority" should not be transformed when flag enabled
          field_name = :priority
          field_value = 'ticket.priority'

          result = get_dropdown_values(field_name, field_value)

          expect(result).to eq('ticket.priority')
        end

        it 'returns field_value unchanged for nested dot notation' do
          # Happy Scenario: Nested dot notation like "parent.ticket.name" should not be transformed when flag enabled
          field_name = :ticket_type
          field_value = 'parent.ticket.name'

          result = get_dropdown_values(field_name, field_value)

          expect(result).to eq('parent.ticket.name')
        end

        it 'returns field_value unchanged with dot at start' do
          # Edge Case: Dot notation starting with dot when flag enabled
          field_name = :impact
          field_value = '.custom_field_value'

          result = get_dropdown_values(field_name, field_value)

          expect(result).to eq('.custom_field_value')
        end
      end

      context 'when field_value contains both INPUT_DATA and dot notation' do
        it 'returns field_value unchanged' do
          # Edge Case: Combined reference types should not be transformed when flag enabled
          field_name = :priority
          field_value = 'Input Data.ticket.priority'

          result = get_dropdown_values(field_name, field_value)

          expect(result).to eq('Input Data.ticket.priority')
        end
      end

      context 'when field_value is an integer (does not have include? method)' do
        it 'proceeds with transformation for urgency field with integer value' do
          # Edge Case: Integer values skip the include? check and proceed to transformation even when flag enabled
          field_name = :urgency
          field_value = 2

          result = get_dropdown_values(field_name, field_value)

          # Should transform via TicketConstants.urgency_list
          expect(result).to eq(TicketConstants.urgency_list[2])
        end

        it 'proceeds with transformation for priority field with integer value' do
          # Edge Case: Integer values skip the include? check and proceed to transformation even when flag enabled
          field_name = :priority
          field_value = 3

          result = get_dropdown_values(field_name, field_value, :ticket)

          # Should call get_priority_for_module and return transformed value
          expect(result).to eq(TicketConstants.priority_list[3])
        end
      end

      context 'when field_value does not contain INPUT_DATA or dot notation' do
        it 'proceeds with normal transformation for urgency field with string value' do
          # Happy Scenario: Regular string values without INPUT_DATA or dot notation should still be transformed
          field_name = :urgency
          field_value = '2'

          result = get_dropdown_values(field_name, field_value)

          # Should transform via TicketConstants.urgency_list
          expect(result).to eq(TicketConstants.urgency_list[2])
        end

        it 'proceeds with normal transformation for priority field with string value' do
          # Happy Scenario: Regular string values without INPUT_DATA or dot notation should still be transformed
          field_name = :priority
          field_value = '3'

          result = get_dropdown_values(field_name, field_value, :ticket)

          # Should call get_priority_for_module and return transformed value
          expect(result).to eq(TicketConstants.priority_list[3])
        end
      end
    end

    # Edge Case: Testing behavior when er_subflow_list flag is DISABLED
    context 'when er_subflow_list flag is disabled' do
      before(:each) do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      context 'when field_value contains INPUT_DATA constant' do
        it 'proceeds with normal transformation instead of early return' do
          # Edge Case: When flag disabled, INPUT_DATA strings should be transformed
          field_name = :urgency
          field_value = 'Input Data'

          result = get_dropdown_values(field_name, field_value)

          # Should attempt to transform, likely resulting in nil or error-free handling
          # The actual transformation depends on the implementation of urgency handling
          expect(result).to be_nil
        end
      end

      context 'when field_value contains dot notation' do
        it 'proceeds with normal transformation instead of early return' do
          # Edge Case: When flag disabled, dot notation strings should be transformed
          field_name = :priority
          field_value = 'ticket.priority'

          result = get_dropdown_values(field_name, field_value, :ticket)

          # Should attempt to transform, likely resulting in nil or error-free handling
          expect(result).to be_nil
        end
      end

      context 'when field_value is a regular string without special notation' do
        it 'proceeds with normal transformation for urgency field' do
          # Happy Scenario: Regular string values should be transformed when flag disabled
          field_name = :urgency
          field_value = '2'

          result = get_dropdown_values(field_name, field_value)

          # Should transform via TicketConstants.urgency_list
          expect(result).to eq(TicketConstants.urgency_list[2])
        end

        it 'proceeds with normal transformation for priority field' do
          # Happy Scenario: Regular string values should be transformed when flag disabled
          field_name = :priority
          field_value = '3'

          result = get_dropdown_values(field_name, field_value, :ticket)

          # Should call get_priority_for_module and return transformed value
          expect(result).to eq(TicketConstants.priority_list[3])
        end
      end

      context 'when field_value is an integer' do
        it 'proceeds with transformation for urgency field with integer value' do
          # Happy Scenario: Integer values should be transformed regardless of flag state
          field_name = :urgency
          field_value = 2

          result = get_dropdown_values(field_name, field_value)

          # Should transform via TicketConstants.urgency_list
          expect(result).to eq(TicketConstants.urgency_list[2])
        end

        it 'proceeds with transformation for priority field with integer value' do
          # Happy Scenario: Integer values should be transformed regardless of flag state
          field_name = :priority
          field_value = 3

          result = get_dropdown_values(field_name, field_value, :ticket)

          # Should call get_priority_for_module and return transformed value
          expect(result).to eq(TicketConstants.priority_list[3])
        end
      end
    end
  end

  # Happy Scenario: Testing get_node_description method for workflow node transformations
  describe '#get_node_description' do
    let(:node_type) { 'action' }

    before(:each) do
      @humanized_changes = { sub_contents: [] }
      # Mock the safe_send method to simulate action_trans behavior
      allow(self).to receive(:safe_send) do |method_name, key, options|
        case method_name
        when 'action_trans'
          case key
          when 'create.action_description'
            "Created action with name: #{options[:value]}"
          when 'update.action_description'
            "Updated action name from '#{options[:old_val]}' to '#{options[:new_val]}'"
          end
        end
      end
    end

    context 'when node_description is nil' do
      it 'returns early without modifying sub_contents' do
        # Happy Scenario: Method handles nil input gracefully
        expect { get_node_description(nil, node_type) }.not_to change { @humanized_changes[:sub_contents] }
      end
    end

    context 'when creating a new node description' do
      it 'adds create translation when old description is blank' do
        # Happy Scenario: Creating new node description
        node_description = [nil, 'New action description']

        get_node_description(node_description, node_type)

        expect(@humanized_changes[:sub_contents]).to include('Created action with name: New action description')
      end

      it 'adds create translation when old description is empty string' do
        # Happy Scenario: Creating node description with empty old value
        node_description = ['', 'New action description']

        get_node_description(node_description, node_type)

        expect(@humanized_changes[:sub_contents]).to include('Created action with name: New action description')
      end

      it 'strips whitespace from new description' do
        # Edge Case: Handling whitespace in new description
        node_description = [nil, '  New action description  ']

        get_node_description(node_description, node_type)

        expect(@humanized_changes[:sub_contents]).to include('Created action with name: New action description')
      end
    end

    context 'when updating an existing node description' do
      it 'adds update translation when both old and new descriptions exist' do
        # Happy Scenario: Updating existing node description
        node_description = ['Old description', 'New description']

        get_node_description(node_description, node_type)

        expect(@humanized_changes[:sub_contents]).to include("Updated action name from 'Old description' to 'New description'")
      end

      it 'strips whitespace from both old and new descriptions' do
        # Edge Case: Handling whitespace in both descriptions
        node_description = ['  Old description  ', '  New description  ']

        get_node_description(node_description, node_type)

        expect(@humanized_changes[:sub_contents]).to include("Updated action name from 'Old description' to 'New description'")
      end
    end

    context 'with different node types' do
      it 'calls the correct translation method for condition nodes' do
        # Happy Scenario: Testing with different node type
        allow(self).to receive(:safe_send).with('condition_trans', 'create.condition_description', { value: 'Test condition' })
                                          .and_return('Created condition with name: Test condition')

        node_description = [nil, 'Test condition']

        get_node_description(node_description, 'condition')

        expect(self).to have_received(:safe_send).with('condition_trans', 'create.condition_description', { value: 'Test condition' })
      end
    end

    context 'when array elements are nil but array exists' do
      it 'handles nil elements gracefully' do
        # Edge Case: Array with nil elements
        node_description = [nil, nil]

        expect { get_node_description(node_description, node_type) }.not_to raise_error
      end
    end

    context 'when only old description exists' do
      it 'treats missing new description as update to blank' do
        # Edge Case: Only old description present
        node_description = ['Old description', nil]

        get_node_description(node_description, node_type)

        expect(@humanized_changes[:sub_contents]).to include("Updated action name from 'Old description' to ''")
      end
    end
  end

  describe '#dropdown_value_passthrough_raw_string? when er_wf_reader_audit_log? is enabled' do
    before(:each) do
      allow(Account.current).to receive(:er_wf_reader_audit_log?).and_return(true)
      allow(Account.current).to receive(:er_subflow_list?).and_return(false)
    end

    it 'returns true for reader slot tokens (R-prefix)' do
      expect(dropdown_value_passthrough_raw_string?('R1')).to be true
      expect(dropdown_value_passthrough_raw_string?('r99_field')).to be true
    end

    it 'returns true for API-like snake_case field tokens' do
      expect(dropdown_value_passthrough_raw_string?('bo_display_id')).to be true
      expect(dropdown_value_passthrough_raw_string?('requested_catalog_items')).to be true
    end

    it 'returns false for numeric-only strings and blank' do
      expect(dropdown_value_passthrough_raw_string?('123')).to be false
      expect(dropdown_value_passthrough_raw_string?('')).to be false
      expect(dropdown_value_passthrough_raw_string?(nil)).to be false
    end
  end

  describe '#get_dropdown_values passthrough when reader audit is on and resolution is blank' do
    before(:each) do
      @module_type = :ticket
      allow(Account.current).to receive(:er_wf_reader_audit_log?).and_return(true)
      allow(Account.current).to receive(:er_subflow_list?).and_return(false)
    end

    it 'returns raw string when no dropdown mapping applies' do
      expect(get_dropdown_values(:priority, 'R2.custom_field')).to eq('R2.custom_field')
    end

    it 'returns raw string when field key has no mapping and reader audit treats value as token' do
      expect(get_dropdown_values(:non_mapped_field_for_spec, 'reader_token_xy')).to eq('reader_token_xy')
    end
  end

  # Branch coverage for the `case field_name` block on line 27 of workflow_nodes_transformer.rb.
  # Exercises every `when` arm so each branch is hit at least once and the case-entry line itself
  # is covered for all dispatch keys.
  describe '#get_dropdown_values case branches (line 27 branch coverage)' do
    before(:each) do
      @module_type = :ticket
      allow(Account.current).to receive(:er_wf_reader_audit_log?).and_return(false)
      allow(Account.current).to receive(:er_subflow_list?).and_return(false)
    end

    it 'dispatches :release_type via get_type_for_module' do
      result = get_dropdown_values(:release_type, '1', :release)
      expect(result).to eq(get_type_for_module('1', :release))
    end

    it 'dispatches :change_type via get_type_for_module' do
      allow(Account.current).to receive(:change_fields_rename?).and_return(false)
      expected = I18n.t(Hash[Itil::ChangeConstants::ALL_TYPES.map { |i| [i[2], i[0]] }][1])
      result = get_dropdown_values(:change_type, 1, :change)
      expect(result).to eq(expected)
    end

    it 'dispatches :risk via get_risk_hash' do
      allow(Account.current).to receive(:change_fields_rename?).and_return(false)
      expected = I18n.t(Itil::ChangeConstants::RISK_NAMES_BY_KEY[1])
      expect(get_dropdown_values(:risk, 1)).to eq(expected)
    end

    it 'returns nil for an unmapped field key (case `else` branch)' do
      expect(get_dropdown_values(:totally_unmapped_key, 'x')).to be_nil
    end
  end
end
