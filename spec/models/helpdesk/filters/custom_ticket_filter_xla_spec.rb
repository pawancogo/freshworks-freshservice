# frozen_string_literal: true

require 'spec_helper'

# Focused coverage for the XLA-specific helpers on
# Helpdesk::Filters::CustomTicketFilter introduced with FS-328676/FS-338881.
# The legacy class has no pre-existing spec file; this spec intentionally
# targets only the deterministic XLA branches so the new code paths are
# verified without pulling in the full DB / search surface of the class.
RSpec.describe Helpdesk::Filters::CustomTicketFilter, type: :model do
  subject(:filter) { described_class.new }

  before { @account.make_current }

  describe '#transform_xla_condition' do
    context 'when condition is xla_score' do
      let(:input) do
        { 'condition' => 'xla_score', 'operator' => 'is', 'value' => '50', 'type' => 'default' }
      end

      it 'remaps condition to the joined table column and keeps value intact' do
        result = filter.transform_xla_condition(input)
        expect(result['condition']).to eq('xla_details.xla_score')
        expect(result['value']).to eq('50')
      end
    end

    context 'when condition is xla_score_level' do
      it 'maps symbolic level names to tinyint enum values as a csv string' do
        input = { 'condition' => 'xla_score_level', 'operator' => 'is_in', 'value' => %w[poor good], 'type' => 'default' }
        result = filter.transform_xla_condition(input)
        expect(result['condition']).to eq('xla_details.xla_score_level')
        # poor=0, good=2 per XlaConstants::SCORE_LEVEL_ENUM
        expect(result['value'].split(',')).to match_array(%w[0 2])
      end

      it 'accepts csv string values and still maps them correctly' do
        input = { 'condition' => 'xla_score_level', 'operator' => 'is_in', 'value' => 'average,excellent', 'type' => 'default' }
        result = filter.transform_xla_condition(input)
        expect(result['condition']).to eq('xla_details.xla_score_level')
        expect(result['value'].split(',')).to match_array(%w[1 3])
      end

      it 'drops values that are not valid level names' do
        input = { 'condition' => 'xla_score_level', 'operator' => 'is_in', 'value' => %w[poor unknown], 'type' => 'default' }
        result = filter.transform_xla_condition(input)
        expect(result['value'].split(',')).to eq(%w[0])
      end
    end

    context 'when condition is neither xla_score nor xla_score_level' do
      it 'returns the filter hash unchanged' do
        input = { 'condition' => 'status', 'operator' => 'is_in', 'value' => [2] }
        expect(filter.transform_xla_condition(input)).to equal(input)
      end
    end
  end

  describe '#xla_details_join' do
    it 'returns a LEFT JOIN on xla_details scoped by entity, type and account' do
      sql = filter.send(:xla_details_join)
      expect(sql).to include('LEFT JOIN xla_details')
      expect(sql).to include('xla_details.xla_entity_id = helpdesk_tickets.id')
      expect(sql).to include("xla_details.xla_entity_type = 'Helpdesk::Ticket'")
      expect(sql).to include('xla_details.account_id = helpdesk_tickets.account_id')
    end
  end

  describe '#include_xla_details_join' do
    # `all_conditions[0]` is the raw SQL where-clause string (see #get_joins call
    # sites in the model), so these specs pass a [sql_string] array - not a
    # nested array - to mirror production invocation.
    it 'returns true when the sql string references xla_details' do
      expect(filter.send(:include_xla_details_join, ['xla_details.xla_score = 50'])).to be(true)
    end

    it 'returns true when order is xla_score even without xla_details in conditions' do
      filter.instance_variable_set(:@order, 'xla_score')
      expect(filter.send(:include_xla_details_join, ['helpdesk_tickets.status = 2'])).to be(true)
    end

    it 'returns false when neither conditions nor order mention xla_details / xla_score' do
      filter.instance_variable_set(:@order, 'created_at')
      expect(filter.send(:include_xla_details_join, ['helpdesk_tickets.status = 2'])).to be(false)
    end
  end

  describe '#order_clause' do
    it 'orders by xla_details.xla_score when @order is xla_score' do
      filter.instance_variable_set(:@order, 'xla_score')
      filter.instance_variable_set(:@order_type, 'desc')
      expect(filter.order_clause).to eq({ 'xla_details.xla_score' => 'desc' })
    end
  end

  # Covers line 274 in custom_ticket_filter.rb:
  #   @preload_associations << :xla_detail if params[:include].include?('xla_score')
  #                                           && Account.current.itsm_ticket_xla_policy?
  # All four permutations of the guard are exercised here so coverage is deterministic.
  describe '#deserialize_from_params xla_detail preload' do
    def build_params(include_xla_score:)
      {
        wf_model: 'Helpdesk::Ticket',
        include: include_xla_score ? %w[stats xla_score] : %w[stats]
      }.with_indifferent_access
    end

    context 'when xla_score is in include and itsm_ticket_xla_policy? is true (1,1)' do
      before { allow(Account.current).to receive(:itsm_ticket_xla_policy?).and_return(true) }

      it 'adds :xla_detail to preload associations' do
        filter.deserialize_from_params(build_params(include_xla_score: true))
        expect(filter.instance_variable_get(:@preload_associations)).to include(:xla_detail)
      end
    end

    context 'when xla_score is NOT in include but itsm_ticket_xla_policy? is true (0,1)' do
      before { allow(Account.current).to receive(:itsm_ticket_xla_policy?).and_return(true) }

      it 'does not add :xla_detail to preload associations' do
        filter.deserialize_from_params(build_params(include_xla_score: false))
        expect(filter.instance_variable_get(:@preload_associations)).not_to include(:xla_detail)
      end
    end

    context 'when xla_score is in include but itsm_ticket_xla_policy? is false (1,0)' do
      before { allow(Account.current).to receive(:itsm_ticket_xla_policy?).and_return(false) }

      it 'does not add :xla_detail to preload associations' do
        filter.deserialize_from_params(build_params(include_xla_score: true))
        expect(filter.instance_variable_get(:@preload_associations)).not_to include(:xla_detail)
      end
    end

    context 'when xla_score is NOT in include and itsm_ticket_xla_policy? is false (0,0)' do
      before { allow(Account.current).to receive(:itsm_ticket_xla_policy?).and_return(false) }

      it 'does not add :xla_detail to preload associations' do
        filter.deserialize_from_params(build_params(include_xla_score: false))
        expect(filter.instance_variable_get(:@preload_associations)).not_to include(:xla_detail)
      end
    end
  end

  # Covers line 519 in custom_ticket_filter.rb:
  #   all_joins[0].concat(xla_details_join) if include_xla_details_join(all_conditions)
  # The goal is to assert the concat happens (or is skipped) based on the guard,
  # not to exercise every other join branch inside #get_joins.
  describe '#get_joins xla_details concatenation' do
    before { filter.instance_variable_set(:@name, '') }

    it 'concatenates xla_details_join when conditions SQL references xla_details' do
      filter.instance_variable_set(:@order, 'created_at')
      joins = filter.get_joins(['xla_details.xla_score = 50'])
      expect(joins[0]).to include('LEFT JOIN xla_details')
    end

    it 'concatenates xla_details_join when order is xla_score' do
      filter.instance_variable_set(:@order, 'xla_score')
      joins = filter.get_joins(['helpdesk_tickets.status = 2'])
      expect(joins[0]).to include('LEFT JOIN xla_details')
    end

    it 'does not concatenate xla_details_join when guard fails' do
      filter.instance_variable_set(:@order, 'created_at')
      joins = filter.get_joins(['helpdesk_tickets.status = 2'])
      expect(joins[0]).not_to include('LEFT JOIN xla_details')
    end
  end
end
