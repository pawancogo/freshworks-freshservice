# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Va::Evaluators::TicketFieldEvaluator, type: :unit do
  let(:evaluator) { described_class.new }
  let(:field_names) { %w[status priority] }
  let(:evaluate_on) { double('Ticket', id: 1) }
  let(:filter_condition) { [{ name: 'status', operator: 'is', value: 'open' }] }
  let(:sort_order) { { sort_by: 'id', order_by: 'asc' } }
  let(:account) { double('Account') }
  let(:workspace) { double('Workspace') }
  let(:scoper) { double('Scoper') }
  let(:cached_fields) { double('CachedFields') }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Workspace).to receive(:current).and_return(workspace)
    allow(evaluator).to receive(:get_current_scoper).and_return(scoper)
    allow(scoper).to receive(:ticket_fields).and_return(cached_fields)
  end

  describe 'constants' do
    it 'defines ticket-specific field type constants' do
      expect(described_class::DEFAULT_TICKET_TYPE).to eq('default_ticket_type')
    end

    it 'defines ticket-specific field mappings' do
      expect(described_class::DEFAULT_FIELD_MAPPINGS).to eq({
        described_class::DEFAULT_URGENCY => 'urgency',
        described_class::DEFAULT_IMPACT => 'impact',
        described_class::DEFAULT_PRIORITY => 'priority'
      })
    end
  end

  describe 'protected methods' do
    describe '#field_collection_name' do
      it 'returns ticket' do
        result = evaluator.send(:field_collection_name)
        expect(result).to eq('ticket')
      end
    end

    describe '#default_entity_type' do
      it 'returns ticket' do
        result = evaluator.send(:default_entity_type)
        expect(result).to eq('ticket')
      end
    end
  end

  describe '#get_field_options' do
    let(:ticket_field) { double('TicketField', field_type: 'custom_dropdown') }
    let(:picklist_values) { [double('PicklistValue', value: 'Open', id: 1), double('PicklistValue', value: 'Closed', id: 2)] }

    before do
      allow(ticket_field).to receive(:picklist_values).and_return(picklist_values)
    end

    context 'when field_type is a picklist field type' do
      it 'calls get_picklist_values for custom_dropdown' do
        expect(evaluator).to receive(:get_picklist_values).with(ticket_field).and_return([['Open', 1], ['Closed', 2]])
        evaluator.send(:get_field_options, ticket_field, account, workspace)
      end

      it 'calls get_picklist_values for custom_multi_select_dropdown' do
        allow(ticket_field).to receive(:field_type).and_return('custom_multi_select_dropdown')
        expect(evaluator).to receive(:get_picklist_values).with(ticket_field).and_return([['Open', 1], ['Closed', 2]])
        evaluator.send(:get_field_options, ticket_field, account, workspace)
      end

      it 'calls get_common_field_options for nested_field' do
        allow(ticket_field).to receive(:field_type).and_return('nested_field')
        allow(ticket_field).to receive(:category_field?).and_return(false)
        expect(evaluator).to receive(:get_common_field_options).with('nested_field', ticket_field, account, workspace, 'ticket').and_return([['Open', 1], ['Closed', 2]])
        evaluator.send(:get_field_options, ticket_field, account, workspace)
      end
    end

    context 'when field_type has a default field mapping' do
      before do
        allow(ticket_field).to receive(:field_type).and_return('default_urgency')
        allow(evaluator).to receive(:get_ticket_customizable_choices).with('urgency').and_return([['Low', 1], ['High', 2]])
      end

      it 'calls get_ticket_customizable_choices for default_urgency' do
        result = evaluator.send(:get_field_options, ticket_field, account, workspace)
        expect(result).to eq([['Low', 1], ['High', 2]])
      end

      it 'calls get_ticket_customizable_choices for default_impact' do
        allow(ticket_field).to receive(:field_type).and_return('default_impact')
        allow(evaluator).to receive(:get_ticket_customizable_choices).with('impact').and_return([['Low', 1], ['High', 2]])
        result = evaluator.send(:get_field_options, ticket_field, account, workspace)
        expect(result).to eq([['Low', 1], ['High', 2]])
      end

      it 'calls get_ticket_customizable_choices for default_priority' do
        allow(ticket_field).to receive(:field_type).and_return('default_priority')
        allow(evaluator).to receive(:get_ticket_customizable_choices).with('priority').and_return([['Low', 1], ['High', 2]])
        result = evaluator.send(:get_field_options, ticket_field, account, workspace)
        expect(result).to eq([['Low', 1], ['High', 2]])
      end
    end

    context 'when field_type has common field options' do
      before do
        allow(ticket_field).to receive(:field_type).and_return('default_source')
        allow(evaluator).to receive(:get_common_field_options).with('default_source', ticket_field, account, workspace, 'ticket').and_return([['Email', 1], ['Phone', 2]])
      end

      it 'calls get_common_field_options and returns result' do
        result = evaluator.send(:get_field_options, ticket_field, account, workspace)
        expect(result).to eq([['Email', 1], ['Phone', 2]])
      end
    end

    context 'when common field options are not present' do
      before do
        allow(ticket_field).to receive(:field_type).and_return('default_ticket_type')
        allow(evaluator).to receive(:get_common_field_options).and_return(nil)
        allow(evaluator).to receive(:handle_ticket_specific_field).with('default_ticket_type', account).and_return([['Bug', 1], ['Feature', 2]])
      end

      it 'falls back to handle_ticket_specific_field when common_options is nil' do
        result = evaluator.send(:get_field_options, ticket_field, account, workspace)
        expect(evaluator).to have_received(:get_common_field_options).with('default_ticket_type', ticket_field, account, workspace, 'ticket')
        expect(evaluator).to have_received(:handle_ticket_specific_field).with('default_ticket_type', account)
        expect(result).to eq([['Bug', 1], ['Feature', 2]])
      end

      it 'falls back to handle_ticket_specific_field when common_options is empty' do
        allow(evaluator).to receive(:get_common_field_options).and_return([])
        result = evaluator.send(:get_field_options, ticket_field, account, workspace)
        expect(evaluator).to have_received(:get_common_field_options).with('default_ticket_type', ticket_field, account, workspace, 'ticket')
        expect(evaluator).to have_received(:handle_ticket_specific_field).with('default_ticket_type', account)
        expect(result).to eq([['Bug', 1], ['Feature', 2]])
      end
    end

    context 'when field_type is ticket-specific' do
      before do
        allow(ticket_field).to receive(:field_type).and_return('default_ticket_type')
        allow(account).to receive(:ticket_types_from_cache).and_return([
          double('TicketType', id: 1, value: 'Bug'),
          double('TicketType', id: 2, value: 'Feature')
        ])
        # Mock other methods that might be called first
        allow(evaluator).to receive(:get_common_field_options).and_return(nil)
      end

      it 'calls handle_ticket_specific_field' do
        result = evaluator.send(:get_field_options, ticket_field, account, workspace)
        expect(result).to eq([['Bug', 1], ['Feature', 2]])
      end
    end

    context 'when field_type has no handler' do
      before do
        allow(ticket_field).to receive(:field_type).and_return('unknown_type')
        allow(evaluator).to receive(:get_common_field_options).and_return(nil)
      end

      it 'returns empty array' do
        result = evaluator.send(:get_field_options, ticket_field, account, workspace)
        expect(result).to eq([])
      end
    end
  end

  describe '#handle_ticket_specific_field' do
    context 'when field_type is default_ticket_type' do
      before do
        allow(evaluator).to receive(:get_ticket_type_options).with(account).and_return([[1, 'Bug'], [2, 'Feature']])
      end

      it 'calls get_ticket_type_options' do
        result = evaluator.send(:handle_ticket_specific_field, 'default_ticket_type', account)
        expect(result).to eq([[1, 'Bug'], [2, 'Feature']])
      end
    end

    context 'when field_type is unknown' do
      it 'returns empty array' do
        result = evaluator.send(:handle_ticket_specific_field, 'unknown_type', account)
        expect(result).to eq([])
      end
    end
  end

  describe '#get_ticket_customizable_choices' do
    context 'when field_mapping is stubbed to nil' do
      it 'returns empty array when field_mapping is nil' do
        result = evaluator.send(:get_ticket_customizable_choices, nil)
        expect(result).to eq([])
      end

      it 'returns empty array when field_mapping is blank' do
        result = evaluator.send(:get_ticket_customizable_choices, '')
        expect(result).to eq([])
      end

      it 'returns empty array when field_mapping is whitespace' do
        result = evaluator.send(:get_ticket_customizable_choices, '   ')
        expect(result).to eq([])
      end
    end

    context 'when field_mapping is stubbed to a value' do
      before do
        stub_const('TicketConstants', double)
        allow(TicketConstants).to receive(:respond_to?).with(:ticket_customizable_choices).and_return(true)
      end

      it 'returns customizable choices when field_mapping is valid' do
        choices = [['Low', 1], ['Medium', 2], ['High', 3]]
        allow(TicketConstants).to receive(:ticket_customizable_choices).with(described_class::AGENT_CHOICES, 'priority').and_return(choices)

        result = evaluator.send(:get_ticket_customizable_choices, 'priority')

        expect(TicketConstants).to have_received(:ticket_customizable_choices).with(described_class::AGENT_CHOICES, 'priority')
        expect(result).to eq(choices)
      end

      it 'handles different field_mapping values' do
        urgency_choices = [['Low', 1], ['High', 2]]
        allow(TicketConstants).to receive(:ticket_customizable_choices).with(described_class::AGENT_CHOICES, 'urgency').and_return(urgency_choices)

        result = evaluator.send(:get_ticket_customizable_choices, 'urgency')

        expect(result).to eq(urgency_choices)
      end

      it 'handles impact field_mapping' do
        impact_choices = [['Low', 1], ['Medium', 2], ['High', 3]]
        allow(TicketConstants).to receive(:ticket_customizable_choices).with(described_class::AGENT_CHOICES, 'impact').and_return(impact_choices)

        result = evaluator.send(:get_ticket_customizable_choices, 'impact')

        expect(result).to eq(impact_choices)
      end
    end

    context 'when field_mapping is stubbed to empty array' do
      before do
        stub_const('TicketConstants', double)
        allow(TicketConstants).to receive(:respond_to?).with(:ticket_customizable_choices).and_return(true)
      end

      it 'returns empty array when TicketConstants.ticket_customizable_choices returns empty array' do
        allow(TicketConstants).to receive(:ticket_customizable_choices).with(described_class::AGENT_CHOICES, 'priority').and_return([])

        result = evaluator.send(:get_ticket_customizable_choices, 'priority')

        expect(result).to eq([])
      end
    end

    context 'when field_mapping is stubbed to raise error' do
      before do
        stub_const('TicketConstants', double)
        allow(TicketConstants).to receive(:respond_to?).with(:ticket_customizable_choices).and_return(true)
        allow(Rails.logger).to receive(:warn)
      end

      it 'logs warning and returns empty array when TicketConstants is not defined' do
        hide_const('TicketConstants')

        result = evaluator.send(:get_ticket_customizable_choices, 'priority')

        expect(Rails.logger).to have_received(:warn).with('Failed to get ticket customizable choices for priority: uninitialized constant TicketConstants')
        expect(result).to eq([])
      end

      it 'logs warning and returns empty array when TicketConstants does not respond to ticket_customizable_choices' do
        allow(TicketConstants).to receive(:respond_to?).with(:ticket_customizable_choices).and_return(false)

        result = evaluator.send(:get_ticket_customizable_choices, 'priority')

        expect(result).to eq([])
      end

      it 'logs warning and returns empty array when ticket_customizable_choices raises an error' do
        error_message = 'Test error message'
        allow(TicketConstants).to receive(:ticket_customizable_choices).with(described_class::AGENT_CHOICES, 'priority').and_raise(StandardError.new(error_message))

        result = evaluator.send(:get_ticket_customizable_choices, 'priority')

        expect(Rails.logger).to have_received(:warn).with("Failed to get ticket customizable choices for priority: #{error_message}")
        expect(result).to eq([])
      end

      it 'handles different types of errors' do
        allow(TicketConstants).to receive(:ticket_customizable_choices).with(described_class::AGENT_CHOICES, 'priority').and_raise(RuntimeError.new('Runtime error'))

        result = evaluator.send(:get_ticket_customizable_choices, 'priority')

        expect(Rails.logger).to have_received(:warn).with('Failed to get ticket customizable choices for priority: Runtime error')
        expect(result).to eq([])
      end
    end
  end

  describe '#get_ticket_type_options' do
    let(:ticket_types) { [double('TicketType', id: 1, value: 'Bug'), double('TicketType', id: 2, value: 'Feature')] }

    context 'when account responds to ticket_types_from_cache' do
      before do
        allow(account).to receive(:ticket_types_from_cache).and_return(ticket_types)
      end

      it 'returns ticket type options' do
        result = evaluator.send(:get_ticket_type_options, account)
        expect(result).to eq([['Bug', 1], ['Feature', 2]])
      end
    end

    context 'when account does not respond to ticket_types_from_cache' do
      it 'returns empty array' do
        result = evaluator.send(:get_ticket_type_options, account)
        expect(result).to eq([])
      end
    end

    context 'when an error occurs' do
      before do
        allow(account).to receive(:ticket_types_from_cache).and_raise(StandardError, 'Test error')
        allow(Rails.logger).to receive(:warn)
      end

      it 'logs warning and returns empty array' do
        expect(Rails.logger).to receive(:warn).with('Failed to get ticket type options: Test error')
        result = evaluator.send(:get_ticket_type_options, account)
        expect(result).to eq([])
      end
    end

    context 'when no account is provided' do
      before do
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:ticket_types_from_cache).and_return(ticket_types)
      end

      it 'uses current account' do
        result = evaluator.send(:get_ticket_type_options)
        expect(result).to eq([['Bug', 1], ['Feature', 2]])
      end
    end

    # NEW SPEC CASES FOR REQUIREMENT 1
    context 'when account is stubbed as nil' do
      before do
        allow(Account).to receive(:current).and_return(nil)
      end

      it 'returns empty array when account is nil' do
        result = evaluator.send(:get_ticket_type_options, nil)
        expect(result).to eq([])
      end

      it 'returns empty array when no account parameter is provided and Account.current is nil' do
        result = evaluator.send(:get_ticket_type_options)
        expect(result).to eq([])
      end
    end

    context 'when account is nil and does not respond to ticket_types_from_cache' do
      before do
        allow(Account).to receive(:current).and_return(nil)
      end

      it 'returns empty array when account is nil' do
        result = evaluator.send(:get_ticket_type_options, nil)
        expect(result).to eq([])
      end
    end

    context 'when account is nil and ticket_types_from_cache returns nil' do
      let(:nil_account) { double('Account') }

      before do
        allow(Account).to receive(:current).and_return(nil_account)
        allow(nil_account).to receive(:ticket_types_from_cache).and_return(nil)
      end

      it 'returns empty array when ticket_types_from_cache is nil' do
        result = evaluator.send(:get_ticket_type_options, nil_account)
        expect(result).to eq([])
      end
    end
  end

  describe 'integration with FieldEvaluatorBase' do
    it 'inherits from FieldEvaluatorBase' do
      expect(described_class).to be < Va::Evaluators::FieldEvaluatorBase
    end

    it 'implements all required abstract methods' do
      expect(evaluator.send(:field_collection_name)).to eq('ticket')
      expect(evaluator.send(:default_entity_type)).to eq('ticket')
    end

    it 'can be used in evaluation workflows' do
      field = double('Field', name: 'status', field_type: 'custom_dropdown')
      picklist_value = double('PicklistValue')
      allow(picklist_value).to receive(:[]).with(:value).and_return('Open')
      allow(picklist_value).to receive(:[]).with(:id).and_return(1)
      allow(picklist_value).to receive(:[]).with(:display_id).and_return(1)
      allow(cached_fields).to receive(:find_by).with(name: 'status').and_return(field)
      allow(cached_fields).to receive(:index_by).and_return({ 'status' => field })
      allow(field).to receive(:picklist_values).and_return([picklist_value])
      allow(evaluator).to receive(:filter_single_field).and_return([['Open', 1]])
      allow(evaluator).to receive(:extract_field_values).and_return({ status: 'Open' })

      result = evaluator.evaluate(['status'], filter_condition, sort_order)
      expect(result).to eq([{ status: 'Open' }])
    end
  end

  describe 'performance characteristics' do
    it 'processes large field arrays efficiently' do
      large_field_names = Array.new(1000) { |i| "field_#{i}" }

      allow(evaluator).to receive(:fetch_fields).and_return([])
      allow(evaluator).to receive(:filter_fields).and_return([])
      allow(evaluator).to receive(:get_values).and_return([])

      start_time = Time.current
      evaluator.evaluate(large_field_names, filter_condition, sort_order)
      end_time = Time.current

      expect(end_time - start_time).to be < 1.0 # Should complete within 1 second
    end

    it 'handles memory efficiently with large datasets' do
      allow(evaluator).to receive(:fetch_fields).and_return([])
      allow(evaluator).to receive(:filter_fields).and_return([])
      allow(evaluator).to receive(:get_values).and_return([])

      initial_memory = GC.stat[:total_allocated_objects]
      evaluator.evaluate(field_names, filter_condition, sort_order)
      final_memory = GC.stat[:total_allocated_objects]

      # Memory increase should be reasonable
      expect(final_memory - initial_memory).to be < 10000
    end
  end

  describe 'end-to-end scenarios' do
    it 'successfully evaluates a complete ticket field evaluation workflow' do
      field = double('Field', name: 'status', field_type: 'custom_dropdown')
      picklist_value = double('PicklistValue')
      allow(picklist_value).to receive(:[]).with(:value).and_return('Open')
      allow(picklist_value).to receive(:[]).with(:id).and_return(1)
      allow(picklist_value).to receive(:[]).with(:display_id).and_return(1)
      allow(cached_fields).to receive(:find_by).with(name: 'status').and_return(field)
      allow(cached_fields).to receive(:index_by).and_return({ 'status' => field })
      allow(field).to receive(:picklist_values).and_return([picklist_value])
      allow(evaluator).to receive(:filter_single_field).and_return([['Open', 1]])
      allow(evaluator).to receive(:extract_field_values).and_return({ status: 'Open' })

      result = evaluator.evaluate(['status'], filter_condition, sort_order)
      expect(result).to eq([{ status: 'Open' }])
    end

    it 'handles different field types correctly' do
      # Test with picklist field
      picklist_field = double('PicklistField', name: 'status', field_type: 'custom_dropdown')
      picklist_value = double('PicklistValue')
      allow(picklist_value).to receive(:[]).with(:value).and_return('Open')
      allow(picklist_value).to receive(:[]).with(:id).and_return(1)
      allow(picklist_value).to receive(:[]).with(:display_id).and_return(1)
      allow(cached_fields).to receive(:find_by).with(name: 'status').and_return(picklist_field)
      allow(cached_fields).to receive(:index_by).and_return({ 'status' => picklist_field })
      allow(picklist_field).to receive(:picklist_values).and_return([picklist_value])
      allow(evaluator).to receive(:filter_single_field).and_return([['Open', 1]])
      allow(evaluator).to receive(:extract_field_values).and_return({ status: 'Open' })

      result = evaluator.evaluate(['status'], filter_condition, sort_order)
      expect(result).to eq([{ status: 'Open' }])

      # Test with default field mapping
      default_field = double('DefaultField', name: 'urgency', field_type: 'default_urgency')
      allow(cached_fields).to receive(:find_by).with(name: 'urgency').and_return(default_field)
      allow(cached_fields).to receive(:index_by).and_return({ 'urgency' => default_field })
      allow(evaluator).to receive(:get_ticket_customizable_choices).with('urgency').and_return([['Low', 1], ['High', 2]])
      allow(evaluator).to receive(:filter_single_field).and_return([['Low', 1]])
      allow(evaluator).to receive(:extract_field_values).and_return({ urgency: 'Low' })

      result = evaluator.evaluate(['urgency'], filter_condition, sort_order)
      expect(result).to eq([{ urgency: 'Low' }])
    end

    it 'gracefully handles evaluation errors and provides meaningful error messages' do
      allow(evaluator).to receive(:fetch_fields).and_raise(StandardError, 'Database connection failed')
      allow(Rails.logger).to receive(:error)

      expect { evaluator.evaluate(field_names, filter_condition, sort_order) }
        .to raise_error(Va::Evaluators::FieldEvaluatorBase::EvaluationError, 'Invalid Configuration')
    end

    it 'handles edge cases gracefully' do
      # Test with empty field_names
      result = evaluator.evaluate([], filter_condition, sort_order)
      expect(result).to eq([])

      # Test with nil field_names
      result = evaluator.evaluate(nil, filter_condition, sort_order)
      expect(result).to eq([])

      # Test with field not found
      allow(cached_fields).to receive(:find_by).with(name: 'nonexistent').and_return(nil)
      allow(cached_fields).to receive(:index_by).and_return({})
      result = evaluator.evaluate(['nonexistent'], filter_condition, sort_order)
      expect(result).to eq([])
    end
  end

  describe 'error handling' do
    it 'handles field_hash errors gracefully' do
      allow(evaluator).to receive(:fetch_fields).and_raise(StandardError, 'Field hash error')
      allow(Rails.logger).to receive(:error)

      expect { evaluator.evaluate(field_names, filter_condition, sort_order) }
        .to raise_error(Va::Evaluators::FieldEvaluatorBase::EvaluationError, 'Invalid Configuration')
    end

    it 'handles get_field_options errors gracefully' do
      field = double('Field', name: 'status', field_type: 'custom_dropdown')
      allow(cached_fields).to receive(:find_by).with(name: 'status').and_return(field)
      allow(cached_fields).to receive(:index_by).and_return({ 'status' => field })
      allow(evaluator).to receive(:get_field_options).and_raise(StandardError, 'Field options error')
      allow(Rails.logger).to receive(:error)

      expect { evaluator.evaluate(['status'], filter_condition, sort_order) }
        .to raise_error(Va::Evaluators::FieldEvaluatorBase::EvaluationError, 'Invalid Configuration')
    end
  end

  describe 'documentation examples' do
    it 'works as documented in the usage examples' do
      # Test the documented usage examples
      field = double('Field', name: 'category', field_type: 'custom_dropdown')
      picklist_value1 = double('PicklistValue')
      allow(picklist_value1).to receive(:[]).with(:value).and_return('Technical')
      allow(picklist_value1).to receive(:[]).with(:id).and_return(1)
      allow(picklist_value1).to receive(:[]).with(:display_id).and_return(1)
      allow(cached_fields).to receive(:find_by).with(name: 'category').and_return(field)
      allow(cached_fields).to receive(:index_by).and_return({ 'category' => field })
      allow(field).to receive(:picklist_values).and_return([picklist_value1])
      allow(evaluator).to receive(:filter_single_field).and_return([['Technical', 1]])
      allow(evaluator).to receive(:extract_field_values).and_return({ category: 'Technical' })

      # Usage example 1: Va::Evaluators::TicketFieldEvaluator.new.evaluate(["category"], Helpdesk::Ticket.find(326), [{"parent_value": "ticket_fields","value": "category"}], {})
      result = evaluator.evaluate(['category'], [{'parent_value' => 'ticket_fields', 'value' => 'category'}], {})
      expect(result).to eq([{ category: 'Technical' }])

      # Usage example 2: Va::Evaluators::TicketFieldEvaluator.new.evaluate(["msf_untitled_1"], Helpdesk::Ticket.find(373), [{"parent_value": "ticket_fields","value": "msf_untitled_1"}], {})
      custom_field = double('CustomField', name: 'msf_untitled_1', field_type: 'custom_dropdown')
      picklist_value2 = double('PicklistValue')
      allow(picklist_value2).to receive(:[]).with(:value).and_return('CustomValue')
      allow(picklist_value2).to receive(:[]).with(:id).and_return(1)
      allow(picklist_value2).to receive(:[]).with(:display_id).and_return(1)
      allow(cached_fields).to receive(:find_by).with(name: 'msf_untitled_1').and_return(custom_field)
      allow(cached_fields).to receive(:index_by).and_return({ 'msf_untitled_1' => custom_field })
      allow(custom_field).to receive(:picklist_values).and_return([picklist_value2])
      allow(evaluator).to receive(:filter_single_field).and_return([['CustomValue', 1]])
      allow(evaluator).to receive(:extract_field_values).and_return({ msf_untitled_one: 'CustomValue' })

      result = evaluator.evaluate(['msf_untitled_1'], [{'parent_value' => 'ticket_fields', 'value' => 'msf_untitled_1'}], {})
      expect(result).to eq([{ msf_untitled_one: 'CustomValue' }])
    end
  end
end
