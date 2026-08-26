# frozen_string_literal: true

# Stub the parent class before requiring the service
module IntelligentAssignment
  AgentSuggestService = Class.new do
    attr_reader :workspace, :entity, :preview, :blueprint, :filters, :options

    def initialize(workspace:, entity:, preview: false, blueprint: nil, filters:, validator: nil, options: {})
      @workspace = workspace
      @entity = entity
      @preview = preview
      @blueprint = blueprint
      @filters = filters
      @options = options
    end

    def call
      { status: :mock_response }
    end
  end
end

require "#{ROOT}/components/intelligent_assignment/app/services/intelligent_assignment/public/agent_suggestion_service"

RSpec.describe IntelligentAssignment::Public::AgentSuggestionService, type: :unit do
  let(:workspace) { double('Workspace') }
  let(:entity) { double('Helpdesk::Ticket') }
  let(:blueprint) { instance_double('TicketBlueprint') }
  let(:suggestion_update_service) { instance_double('Ticket::SuggestionUpdateService') }
  let(:filters) { %w[sla_in_business_hour workspace_id group_id] }
  let(:skip_suggestion_update) { false }
  let(:sync_status_service) { instance_double('IntelligentAssignment::Public::SyncStatusService') }

  let(:mock_assignment_policies) { instance_double('ActiveRecord::Associations::CollectionProxy') }

  subject do
    described_class.new(
      workspace: workspace,
      entity: entity,
      skip_suggestion_update: skip_suggestion_update,
      blueprint: blueprint,
      suggestion_update_service: suggestion_update_service,
      filters: filters,
      sync_status_service: sync_status_service
    )
  end

  before do
    allow_any_instance_of(IntelligentAssignment::AgentSuggestService).to receive(:call).and_return({ status: :mock_response })
    allow(suggestion_update_service).to receive(:call).and_return(true)
    allow(workspace).to receive(:assignment_policies).and_return(mock_assignment_policies)
    allow(mock_assignment_policies).to receive(:active).and_return(mock_assignment_policies)
    allow(mock_assignment_policies).to receive(:any?).and_return(true)
    allow(entity).to receive(:account_id).and_return(123)
    allow(nil).to receive(:present?).and_return(false)
    allow_any_instance_of(Hash).to receive(:present?).and_return(true)
  end

  describe '#initialize' do
    it 'assigns all the required attributes' do
      expect(subject.workspace).to eq(workspace)
      expect(subject.entity).to eq(entity)
      expect(subject.skip_suggestion_update).to eq(skip_suggestion_update)
      expect(subject.blueprint).to eq(blueprint)
      expect(subject.suggestion_update_service).to eq(suggestion_update_service)
      expect(subject.filters).to eq(filters)
      expect(subject.sync_status_service).to eq(sync_status_service)
    end

    it 'calls parent class with correct parameters' do
      expect(subject.workspace).to eq(workspace)
      expect(subject.entity).to eq(entity)
      expect(subject.blueprint).to eq(blueprint)
      expect(subject.filters).to eq(filters)
    end
  end

  describe '#call' do
    context 'when active policies are present' do
      before do
        allow(mock_assignment_policies).to receive(:any?).and_return(true)
      end

      context 'when parent service returns suggestion_response' do
        let(:agent_id) { double('AgentId', present?: true) }
        let(:parent_result) do
          {
            status: :suggestion_response,
            response: { agent_id: agent_id, lease_time: '2025-08-25T13:08:52Z' },
            policy_id: 456
          }
        end

        before do
          allow_any_instance_of(IntelligentAssignment::AgentSuggestService).to receive(:call).and_return(parent_result)
          allow(sync_status_service).to receive(:call).with(any_args).and_return(false)
        end

        it 'calls parent service and processes suggestion response' do
          result = subject.call
          expect(result[:agent_id]).to eq(agent_id)
          expect(result[:lease_time]).to eq('2025-08-25T13:08:52Z')
          expect(result[:suggestion_state]).to eq(:suggestion_applied)
        end

        it 'calls suggestion update service with correct parameters' do
          subject.call
          expect(suggestion_update_service).to have_received(:call).with(
            entity: entity,
            policy_id: 456,
            suggestion_applied: true,
            skip_suggestion_update: false
          )
        end

        context 'when agent_id is not present' do
          let(:agent_id) { double('AgentId', present?: false) }
          let(:parent_result) do
            {
              status: :suggestion_response,
              response: { agent_id: agent_id, lease_time: '2025-08-25T13:08:52Z' },
              policy_id: 456
            }
          end

          it 'sets suggestion_state to suggestion_not_received' do
            result = subject.call
            expect(result[:suggestion_state]).to eq(:suggestion_not_received)
          end

          it 'calls suggestion update service with suggestion_applied as false' do
            subject.call
            expect(suggestion_update_service).to have_received(:call).with(
              entity: entity,
              policy_id: 456,
              suggestion_applied: false,
              skip_suggestion_update: false
            )
          end
        end
      end

      context 'when parent service returns no_matching_policy' do
        let(:parent_result) do
          {
            status: :no_matching_policy
          }
        end

        before do
          allow_any_instance_of(IntelligentAssignment::AgentSuggestService).to receive(:call).and_return(parent_result)
          allow(sync_status_service).to receive(:call).with(any_args).and_return(false)
        end

        it 'returns no_matching_policy suggestion state' do
          result = subject.call
          expect(result[:suggestion_state]).to eq(:no_matching_policy)
        end

        it 'does not call suggestion update service' do
          subject.call
          expect(suggestion_update_service).not_to have_received(:call)
        end
      end

      context 'when parent service returns no_response' do
        let(:parent_result) do
          {
            status: :no_response
          }
        end

        before do
          allow_any_instance_of(IntelligentAssignment::AgentSuggestService).to receive(:call).and_return(parent_result)
          allow(sync_status_service).to receive(:call).with(any_args).and_return(false)
        end

        it 'returns no_response suggestion state' do
          result = subject.call
          expect(result[:suggestion_state]).to eq(:no_response)
        end

        it 'does not call suggestion update service' do
          subject.call
          expect(suggestion_update_service).not_to have_received(:call)
        end
      end

      context 'when parent service raises an error' do
        let(:error) { StandardError.new('Something went wrong') }
        before do
          allow_any_instance_of(IntelligentAssignment::AgentSuggestService).to receive(:call).and_raise(error)
          allow(sync_status_service).to receive(:call).with(any_args).and_return(false)
        end

        it 're-raises the original error' do
          expect { subject.call }.to raise_error(StandardError, 'Something went wrong')
        end
      end
    end

    context 'when no active policies are present' do
      before do
        allow(mock_assignment_policies).to receive(:any?).and_return(false)
        allow(sync_status_service).to receive(:call).with(any_args).and_return(false)
      end

      it 'returns no_active_policy_present suggestion state' do
        result = subject.call
        expect(result[:suggestion_state]).to eq(:no_active_policy_present)
      end

      it 'does not call parent service' do
        parent_service_called = false
        allow_any_instance_of(IntelligentAssignment::AgentSuggestService).to receive(:call) do
          parent_service_called = true
          { status: :mock_response }
        end
        subject.call
        expect(parent_service_called).to be false
      end

      it 'does not call suggestion update service' do
        subject.call
        expect(suggestion_update_service).not_to have_received(:call)
      end
    end
  end

  describe '#active_policies_present?' do
    it 'checks if workspace has active assignment policies' do
      expect(workspace).to receive(:assignment_policies).and_return(mock_assignment_policies)
      expect(mock_assignment_policies).to receive(:active).and_return(mock_assignment_policies)
      expect(mock_assignment_policies).to receive(:any?).and_return(true)
      result = subject.send(:active_policies_present?)
      expect(result).to be true
    end
  end

  describe '#update_suggestion_response' do
    let(:policy_id) { 123 }
    let(:suggestion_applied) { true }

    before do
      allow(suggestion_update_service).to receive(:call).and_return(true)
    end

    it 'calls suggestion update service with correct parameters' do
      subject.send(:update_suggestion_response, policy_id, suggestion_applied)
      expect(suggestion_update_service).to have_received(:call).with(
        entity: entity,
        policy_id: policy_id,
        suggestion_applied: suggestion_applied,
        skip_suggestion_update: skip_suggestion_update
      )
    end
  end

  describe '#handle_suggestion_response' do
    context 'when result status is suggestion_response' do
      let(:agent_id) { double('AgentId', present?: true) }
      let(:result) do
        {
          status: :suggestion_response,
          response: { agent_id: agent_id, lease_time: '2025-08-25T13:08:52Z' },
          policy_id: 456
        }
      end

      before do
        allow(suggestion_update_service).to receive(:call).and_return(true)
      end

      it 'processes suggestion response and adds suggestion_state' do
        response = subject.send(:handle_suggestion_response, result)
        expect(response[:agent_id]).to eq(agent_id)
        expect(response[:lease_time]).to eq('2025-08-25T13:08:52Z')
        expect(response[:suggestion_state]).to eq(:suggestion_applied)
      end

      it 'calls update_suggestion_response' do
        expect(subject).to receive(:update_suggestion_response).with(456, true)
        subject.send(:handle_suggestion_response, result)
      end
    end

    context 'when result status is no_matching_policy' do
      let(:result) { { status: :no_matching_policy } }
      it 'returns no_matching_policy suggestion state' do
        response = subject.send(:handle_suggestion_response, result)
        expect(response[:suggestion_state]).to eq(:no_matching_policy)
      end
    end

    context 'when result status is no_response' do
      let(:result) { { status: :no_response } }

      it 'returns no_response suggestion state' do
        response = subject.send(:handle_suggestion_response, result)
        expect(response[:suggestion_state]).to eq(:no_response)
      end
    end

    context 'when result status is unknown' do
      let(:result) { { status: :unknown_status } }

      it 'returns empty response hash' do
        response = subject.send(:handle_suggestion_response, result)
        expect(response).to eq({})
      end
    end
  end
end
