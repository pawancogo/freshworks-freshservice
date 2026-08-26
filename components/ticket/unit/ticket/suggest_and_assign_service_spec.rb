# frozen_string_literal: true

# Create mock parent class to avoid loading issues
module Ticket
  class AgentSuggestionService
    attr_reader :workspace, :entity, :skip_suggestion_update, :options

    def initialize(workspace:, entity:, skip_suggestion_update: false, options: {})
      @workspace = workspace
      @entity = entity
      @skip_suggestion_update = skip_suggestion_update
      @options = options
    end

    def call
      { status: :mock_response }
    end
  end

  class UpdateAgentService
    attr_reader :ticket, :agent_id, :assigned_via_route_service

    def initialize(ticket:, agent_id:, assigned_via_route_service:)
      @ticket = ticket
      @agent_id = agent_id
      @assigned_via_route_service = assigned_via_route_service
    end

    def call
      # Mock implementation
      true
    end
  end
end

WorkspaceStrategies = Module.new
require "#{ROOT}/components/ticket/app/services/ticket/suggest_and_assign_service"

RSpec.describe Ticket::SuggestAndAssignService, type: :unit do
  let(:workspace) { double('Workspace') }
  let(:entity) { double('Helpdesk::Ticket') }
  let(:account) { instance_double('Account') }
  let(:agent_groups) { instance_double('AgentGroups') }
  let(:agents_from_cache) { [double('Agent', user_id: 123), double('Agent', user_id: 456)] }

  subject { described_class.new(workspace: workspace, entity: entity) }

  before do
    allow_any_instance_of(Ticket::AgentSuggestionService).to receive(:call).and_return({ status: :mock_response })
    allow(entity).to receive(:account).and_return(account)
    allow(entity).to receive(:workspace).and_return(workspace)
    allow(entity).to receive(:group_id).and_return(nil)
    allow(Ticket::UpdateAgentService).to receive(:new).and_return(double('UpdateAgentService', call: true))
    allow_any_instance_of(Ticket::SuggestAndAssignService).to receive(:log_response).and_return(nil)
  end

  describe '#initialize' do
    it 'assigns workspace and entity' do
      expect(subject.workspace).to eq(workspace)
      expect(subject.entity).to eq(entity)
    end

  end

  describe '#call' do
    context 'when parent service returns no_response suggestion states' do
      let(:parent_result) { { suggestion_state: :no_response } }

      before do
        allow_any_instance_of(Ticket::AgentSuggestionService).to receive(:call).and_return(parent_result)
      end

      it 'returns early without processing' do
        result = subject.call
        expect(result).to be false
      end
    end

    context 'when parent service returns valid suggestion' do
      let(:parent_result) do
        {
          suggestion_state: :suggestion_applied,
          agent_id: 123,
          lease_time: 1724590200.0
        }
      end

      before do
        allow_any_instance_of(Ticket::AgentSuggestionService).to receive(:call).and_return(parent_result)
        allow(subject).to receive(:lease_time_expired?).and_return(false)
        allow(subject).to receive(:assign_agent).and_return(true)
      end

      it 'processes the suggestion and assigns agent' do
        expect(subject).to receive(:assign_agent).with(parent_result)
        subject.call
      end

      it 'does not retry suggestion when lease time is not expired' do
        expect(subject).not_to receive(:retry_suggestion_from_service)
        subject.call
      end
    end

    context 'when lease time is expired' do
      let(:parent_result) do
        {
          suggestion_state: :suggestion_applied,
          agent_id: 123,
          lease_time: 1724590200.0
        }
      end

      before do
        allow_any_instance_of(Ticket::AgentSuggestionService).to receive(:call).and_return(parent_result)
        allow(subject).to receive(:lease_time_expired?).and_return(true)
      end

      it 'raises error for expired lease time' do
        expect { subject.call }.to raise_error(StandardError, 'Lease Time expired before assigning to ticket')
      end
    end
  end

  describe '#assign_agent' do
    let(:result) { { agent_id: 123, lease_time: 1724590200.0 } }

    before do
      allow(subject).to receive(:fetch_agent_id).and_return(123)
    end

    it 'creates UpdateAgentService with correct parameters' do
      expect(Ticket::UpdateAgentService).to receive(:new).with(
        ticket: entity,
        agent_id: 123,
        assigned_via_route_service: true
      ).and_return(double('UpdateAgentService', call: true))

      subject.send(:assign_agent, result)
    end

    it 'calls the UpdateAgentService' do
      mock_service = double('UpdateAgentService', call: true)
      allow(Ticket::UpdateAgentService).to receive(:new).and_return(mock_service)
      expect(mock_service).to receive(:call)

      subject.send(:assign_agent, result)
    end
  end

  describe '#retry_suggestion_from_service' do
    it 'raises StandardError with correct message' do
      expect { subject.send(:retry_suggestion_from_service) }.to raise_error(
        StandardError, 'Lease Time expired before assigning to ticket'
      )
    end
  end

  describe '#lease_time_expired?' do
    context 'lease_time_expired?' do
      it 'should return false when lease time is in the future' do
        current_time = 1724590132.0
        future_lease_time = 1724590200.0
        result = { lease_time: future_lease_time }

        allow(Time).to receive_message_chain(:now, :utc, :to_f).and_return(current_time)

        result_value = subject.send(:lease_time_expired?, result)
        expect(result_value).to be false
      end

      it 'should return true when lease time is in the past' do
        current_time = 1724590200.0
        past_lease_time = 1724590132.0
        result = { lease_time: past_lease_time }

        allow(Time).to receive_message_chain(:now, :utc, :to_f).and_return(current_time)

        result_value = subject.send(:lease_time_expired?, result)
        expect(result_value).to be true
      end

      it 'should return false when lease time equals current time' do
        current_time = 1724590132.0
        result = { lease_time: current_time }

        allow(Time).to receive_message_chain(:now, :utc, :to_f).and_return(current_time)

        result_value = subject.send(:lease_time_expired?, result)
        expect(result_value).to be false
      end

      it 'should return false when lease_time is nil' do
        current_time = 1724590132.0
        result = { lease_time: nil }

        allow(Time).to receive_message_chain(:now, :utc, :to_f).and_return(current_time)

        result_value = subject.send(:lease_time_expired?, result)
        expect(result_value).to be false
      end

      it 'should return true when lease_time is 0' do
        current_time = 1724590132.0
        result = { lease_time: 0 }

        allow(Time).to receive_message_chain(:now, :utc, :to_f).and_return(current_time)

        result_value = subject.send(:lease_time_expired?, result)
        expect(result_value).to be true
      end

      it 'should return false when lease_time key is missing' do
        current_time = 1724590132.0
        result = {}

        allow(Time).to receive_message_chain(:now, :utc, :to_f).and_return(current_time)

        result_value = subject.send(:lease_time_expired?, result)
        expect(result_value).to be false
      end
    end
  end

  describe '#fetch_agent_id' do
    let(:result) { { agent_id: agent_id_value } }

    context 'when agent_id is present and valid' do
      let(:agent_id_value) { double('AgentId', present?: true, to_i: 123) }

      before do
        allow(subject).to receive(:valid_agent_id?).with(workspace, 123).and_return(true)
      end

      it 'returns the agent_id as integer' do
        result_value = subject.send(:fetch_agent_id, result)
        expect(result_value).to eq(123)
      end
    end

    context 'when agent_id is present but invalid' do
      let(:agent_id_value) { double('AgentId', present?: true, to_i: 999) }

      before do
        allow(subject).to receive(:valid_agent_id?).with(workspace, 999).and_return(false)
      end

      it 'returns nil' do
        result_value = subject.send(:fetch_agent_id, result)
        expect(result_value).to be_nil
      end
    end

    context 'when agent_id is not present' do
      let(:agent_id_value) { double('AgentId', present?: false) }

      it 'returns nil' do
        result_value = subject.send(:fetch_agent_id, result)
        expect(result_value).to be_nil
      end
    end
  end

  describe '#valid_agent_id?' do
    let(:agent_id) { 123 }

    context 'when agent exists in cache and belongs to group' do
      before do
        allow(workspace).to receive(:agent_exists?).with(agent_id).and_return(true)
        allow(subject).to receive(:agent_belongs_to_group?).with(workspace, agent_id).and_return(true)
      end

      it 'returns true' do
        result = subject.send(:valid_agent_id?, workspace, agent_id)
        expect(result).to be true
      end
    end

    context 'when agent exists in cache but does not belong to group' do
      before do
        allow(workspace).to receive(:agent_exists?).with(agent_id).and_return(true)
        allow(workspace).to receive(:agent_group_exists?).with(agent_id, entity.group_id).and_return(false)
        allow(subject).to receive(:agent_belongs_to_group?).with(workspace, agent_id).and_return(false)
      end

      it 'returns false' do
        result = subject.send(:valid_agent_id?, workspace, agent_id)
        expect(result).to be false
      end
    end

    context 'when agent does not exist in cache' do
      let(:non_existent_agents) { [double('Agent', user_id: 999)] }

      before do
        allow(workspace).to receive(:agent_exists?).with(agent_id).and_return(false)
      end

      it 'returns false' do
        result = subject.send(:valid_agent_id?, workspace, agent_id)
        expect(result).to be false
      end
    end
  end

  describe '#agent_belongs_to_group?' do
    let(:agent_id) { 123 }

    context 'when entity has no group_id' do
      before do
        allow(workspace).to receive(:agent_group_exists?).with(agent_id, entity.group_id).and_return(true)
        allow(entity).to receive(:group_id).and_return(nil)
        allow(nil).to receive(:blank?).and_return(true)
      end

      it 'returns true' do
        result = subject.send(:agent_belongs_to_group?, workspace, agent_id)
        expect(result).to be true
      end
    end

    context 'when entity has group_id and agent belongs to group' do
      let(:group_id) { double('GroupId', blank?: false) }
      let(:mock_scoped_result) { double('ScopedResult') }

      before do
        allow(entity).to receive(:group_id).and_return(group_id)
        allow(workspace).to receive(:agent_group_exists?).with(agent_id, group_id).and_return(true)
      end

      it 'returns true' do
        result = subject.send(:agent_belongs_to_group?, workspace, agent_id)
        expect(result).to be true
      end
    end

    context 'when entity has group_id but agent does not belong to group' do
      let(:group_id) { double('GroupId', blank?: false) }
      let(:mock_scoped_result) { double('ScopedResult') }

      before do
        allow(entity).to receive(:group_id).and_return(group_id)
        allow(workspace).to receive(:agent_group_exists?).with(agent_id, entity.group_id).and_return(false)
      end

      it 'returns false' do
        result = subject.send(:agent_belongs_to_group?, workspace, agent_id)
        expect(result).to be false
      end
    end
  end

  describe 'constants' do
    it 'defines AGENT_ID_KEY as :agent_id' do
      expect(described_class::AGENT_ID_KEY).to eq(:agent_id)
    end

    it 'defines LEASE_TIME_KEY as :lease_time' do
      expect(described_class::LEASE_TIME_KEY).to eq(:lease_time)
    end

    it 'defines SUGGESTION_STATE_KEY as :suggestion_state' do
      expect(described_class::SUGGESTION_STATE_KEY).to eq(:suggestion_state)
    end

    it 'defines NO_RESPONSE_SUGGESTION_STATES correctly' do
      expect(described_class::NO_RESPONSE_SUGGESTION_STATES).to eq(
        %i(no_response no_matching_policy no_active_policy_present sync_in_progress)
      )
    end
  end
end
