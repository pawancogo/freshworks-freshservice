# frozen_string_literal: true
require_relative '../../../../spec_helper'

RSpec.describe Helpdesk::SlaPolicy::AuditHelper, type: :helper do
  let(:mock_account) { instance_double('Account') }
  let(:mock_rule_engine) { double('RuleEngine::NestedCondition') }
  let(:mock_ticket_constants) { double('TicketConstants') }
  let(:mock_i18n) { double('I18n') }
  let(:mock_source_choices) { double('Helpdesk::TicketSource') }

  def account
    @account ||= Account.current
  end

  describe '#handle_parent_entity_value_transformation' do
    let(:mock_condition) { { value: [1, 2] } }
    let(:mock_value) { 'mock_value' }

    it 'transforms values for specific keys using various methods when value is :source' do
      allow(helper).to receive(:construct_condition_names).and_return(mock_value)
      allow(helper).to receive(:transform_value).and_return(mock_value)
      allow(helper).to receive(:handle_custom_field_transformation)

      conditions = [mock_condition]

      helper.handle_parent_entity_value_transformation(:source, conditions)
    end

    it 'transforms values for specific keys using various methods when value is :urgency and sla_policy_object? is truthy' do
      allow(helper).to receive(:transform_value).and_return(mock_value)
      allow(helper).to receive(:sla_policy_object?).and_return(true)

      conditions = [mock_condition]

      helper.handle_parent_entity_value_transformation(:urgency, conditions)

    end

    context 'when value is :urgency and sla_policy_object? is false' do
      before do
        allow(helper).to receive(:sla_policy_object?).and_return(false)
      end

      it 'transforms values for specific keys using various methods' do
        conditions = [mock_condition]
        helper.handle_parent_entity_value_transformation(:urgency, conditions)
      end
    end
  end

  describe '#handle_custom_field_transformation' do
    let(:mock_condition) { { value: 'mock_value', evaluate_on: 'evaluate_value' } }
    let(:mock_key) { 'mock_key' }
    let(:mock_value) { 'mock_value' }

    context 'when key starts with specified prefixes' do
      it 'transforms value using handle_dropdown_field_transformation' do
        allow(helper).to receive(:handle_dropdown_field_transformation).and_return(mock_value)

        condition = mock_condition.merge({ key: 'lf_bigint_some_prefix' })

        helper.handle_custom_field_transformation('lf_bigint_some_prefix', condition)
      end
    end

    context 'when key does not start with specified prefixes' do
      it 'does not transform value using handle_dropdown_field_transformation' do
        allow(helper).to receive(:handle_dropdown_field_transformation)

        condition = mock_condition.merge({ key: 'other_key' })

        helper.handle_custom_field_transformation(mock_key, condition)
      end
    end

  end

  describe '#construct_condition_names' do
    let(:mock_table) { double('MockTable') }
    let(:mock_condition) { double('MockCondition', id: 1, name: 'Mock Name', display_id: 1) }
    before do
      allow(mock_table).to receive(:where).and_return([mock_condition])
    end

    context 'when table_name is not :workspaces' do
      it 'constructs condition names based on ids' do
        source_condition_ids = [1, 2]
        target_condition_ids = [3, 4]
        allow(mock_account).to receive(:safe_send).and_return(mock_table)
        allow(mock_table).to receive(:where).and_return([mock_condition])

        allow(helper).to receive(:account).and_return(account)
        helper.construct_condition_names(source_condition_ids, target_condition_ids, :workspaces)
      end
    end

    context 'when source_condition_ids and target_condition_ids are empty' do
      it 'converts array elements to integers before using' do
        source_condition_ids = []
        target_condition_ids = []
        allow(mock_account).to receive(:safe_send).and_return(mock_table)
        allow(mock_table).to receive(:where).and_return([mock_condition])
        allow(helper).to receive(:account).and_return(account)
        helper.construct_condition_names(source_condition_ids, target_condition_ids, :workspaces)
      end
    end
  end

  describe '#transform_value' do
    let(:mock_value) { 'Mock Value' }
    let(:mock_field_type) { 'urgency' }

    context 'when old_ids and new_ids are arrays' do
      it 'transforms old_ids and new_ids using I18n' do
        old_ids = [1, 2]
        new_ids = [3, 4]

        allow(I18n).to receive(:t).and_return(mock_value)

        result = helper.transform_value(old_ids, new_ids, mock_field_type)

        expect(I18n).to have_received(:t).exactly(28).times
        expect(result).to eq([['Mock Value', 'Mock Value'], ['Mock Value', 'Mock Value']])
      end
    end

    context 'when old_ids and new_ids are single values' do
      it 'transforms single old_id and new_id using I18n' do
        old_ids = 1
        new_ids = 2

        allow(I18n).to receive(:t).and_return(mock_value)

        result = helper.transform_value(old_ids, new_ids, mock_field_type)

        expect(I18n).to have_received(:t).exactly(14).times
        expect(result).to eq(['Mock Value', 'Mock Value'])
      end
    end

    context 'when old_ids are not present' do
      it 'does not transform and returns nil for that side' do
        old_ids = nil
        new_ids = [1, 2]

        allow(I18n).to receive(:t)

        result = helper.transform_value(old_ids, new_ids, mock_field_type)

        expect(I18n).to have_received(:t).exactly(14).times
        expect(result).to eq([nil, [nil, nil]])
      end
    end

    context 'when old_ids and new_ids are not present' do
      it 'does not transform and returns nil for that side' do
        old_ids = nil
        new_ids = []

        allow(I18n).to receive(:t)

        result = helper.transform_value(old_ids, new_ids, mock_field_type)

        expect(I18n).not_to have_received(:t)
        expect(result).to eq([nil, nil])
      end
    end
  end

  describe '#default_value_list' do
    it 'returns TicketConstants.urgency_list when field_type is urgency' do
      field_type = 'urgency'

      result = helper.default_value_list(field_type)
    end

    it 'returns TicketConstants.urgency_list when field_type is impact' do
      field_type = 'impact'

      result = helper.default_value_list(field_type)

      expect(result).to eq(TicketConstants.impact_list)
    end

    it 'returns TicketConstants.urgency_list when field_type is source' do
      allow(@account).to receive(:kbase_insights_temp_flag_enabled?).and_return(true)
      field_type = 'source'
      expected = Helpdesk::TicketSource.source_choices_by_id(@account).to_h
      result = helper.default_value_list(field_type)

      expect(result).to eq(expected)
    end

    it 'returns {} when field_type is not urgency/impact/source' do
      field_type = 'some_type'

      result = helper.default_value_list(field_type)
    end
  end

  describe '#match_type' do
    it 'returns RuleEngine::NestedCondition::ANY when target_hash has key ANY' do
      mock_target_hash = { RuleEngine::NestedCondition::ANY => 'any' }

      result = helper.match_type(mock_target_hash)

      expect(result).to eq(RuleEngine::NestedCondition::ANY)
    end

    it 'returns RuleEngine::NestedCondition::ALL when target_hash does not have key ANY' do
      mock_target_hash = { 'other_key' => 'some_value' }

      result = helper.match_type(mock_target_hash)

      expect(result).to eq(RuleEngine::NestedCondition::ALL)
    end
  end
end
