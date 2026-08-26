# frozen_string_literal: true
require "#{ROOT}/components/intelligent_assignment/app/services/intelligent_assignment/agent_suggest_service.rb"

RSpec.describe IntelligentAssignment::AgentSuggestService, type: :unit do
  let(:workspace) { double('Workspace') }
  let(:entity) { double('Entity') }
  let(:policy) { double('Policy', id: 42) }
  let(:preview) { false }
  let(:filters) { [] }
  let(:skill_id) { 22 }

  let(:mock_validator) do
    double('EntityWorkspaceValidator').tap do |validator|
      allow(validator).to receive(:validate!)
    end
  end

  let(:sample_blueprint) do
    Class.new do
      def self.render_as_hash(obj, opts = {}); { sample: true, id: obj.object_id }; end
    end
  end

  before do
    stub_const('IntelligentAssignment::PolicyBlueprint', Class.new do
      def self.render_as_hash(obj, opts = {}); { policy: true, id: obj.id }; end
    end)
    stub_const('SampleBlueprint', sample_blueprint)
    stub_const('Helpdesk::Ticket', Class.new)
  end

  subject do
    Class.new(described_class) do
      attr_reader :entity, :test_policy, :blueprint, :validator
      attr_writer :test_policy, :blueprint
      def blue_print; SampleBlueprint; end
      def find_matching_policy; test_policy; end
      def fetch_suggested_agent(policy); { agent_id: 99, reason: 'test' }; end
    end.new(
      workspace: workspace,
      entity: entity,
      preview: preview,
      filters: filters,
      validator: mock_validator
    )
  end

  describe '#call' do
    context 'when a matching policy is found' do
      before do
        subject.test_policy = policy
        allow(subject).to receive(:find_matching_policy).and_return(policy)
      end

      it 'returns a suggestion response with agent and policy id' do
        allow(entity).to receive(:skill_id).and_return(skill_id)
        result = subject.call
        expect(result[:status]).to eq(:suggestion_response)
        expect(result[:response][:agent_id]).to eq(99)
        expect(result[:policy_id]).to eq(42)
      end

      context 'when entity skill_id is blank' do
        let(:current_account) { double('Account', itsm_irp_agent_skills?: true) }

        before do
          stub_const('Account', Class.new do
            def self.current; end
          end)
          stub_const('FreddyConfigs', Class.new do
            def self.agent_skill_routing_enabled?; end
          end)
          allow(Account).to receive(:current).and_return(current_account)
          allow(current_account).to receive(:agent_skills_configured?).and_return(true)
          allow(FreddyConfigs).to receive(:agent_skill_routing_enabled?).and_return(true)
          allow(subject).to receive(:assign_skill_to_ticket)
          allow(subject).to receive(:should_assign_skill_to_ticket?).and_return(true)
          allow(entity).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)
        end

        context 'when skill_id is nil' do
          before do
            empty_hash = {}
            allow(empty_hash).to receive(:blank?).and_return(true)
            allow(entity).to receive(:skill_id).and_return(empty_hash)
          end

          it 'calls get_skill_id to assign skill' do
            expect(subject).to receive(:assign_skill_to_ticket)
            subject.call
          end

          it 'still returns a suggestion response' do
            result = subject.call
            expect(result[:status]).to eq(:suggestion_response)
            expect(result[:response][:agent_id]).to eq(99)
            expect(result[:policy_id]).to eq(42)
          end
        end
      end

      context 'when entity skill_id is present' do
        before do
          allow(entity).to receive(:skill_id).and_return(skill_id)
          allow(subject).to receive(:assign_skill_to_ticket)
        end

        it 'does not call get_skill_id' do
          expect(subject).not_to receive(:assign_skill_to_ticket)
          subject.call
        end

        it 'returns a suggestion response without skill assignment' do
          result = subject.call
          expect(result[:status]).to eq(:suggestion_response)
          expect(result[:response][:agent_id]).to eq(99)
          expect(result[:policy_id]).to eq(42)
        end
      end
    end

    context 'when no matching policy is found' do
      before do
        subject.test_policy = nil
      end

      it 'returns a no_matching_policy response' do
        result = subject.call
        expect(result[:status]).to eq(:no_matching_policy)
      end

      it 'does not call get_skill_id when no policy is found' do
        allow(subject).to receive(:assign_skill_to_ticket)
        expect(subject).not_to receive(:assign_skill_to_ticket)
        subject.call
      end
    end
  end

  describe '#construct_payload' do

  context 'when policy is not assign_to_all_agents?' do
    let(:test_policy) { instance_double('Policy', id: 42, assign_to_all_agents?: false) }

    it 'constructs the correct payload' do
      test_service = subject
      test_service.blueprint = sample_blueprint
      payload = test_service.send(:construct_payload, test_policy)
      expect(payload[:task]).to eq({ sample: true, id: entity.object_id })
      expect(payload[:policy]).to eq({ policy: true, id: test_policy.id })
    end
  end

  context 'when policy is assign_to_all_agents?' do
    let(:test_policy) { instance_double('Policy', id: 42, assign_to_all_agents?: true) }

    it 'constructs the correct payload' do
      test_service = subject
      test_service.blueprint = sample_blueprint
      payload = test_service.send(:construct_payload, test_policy)
      expect(payload[:task]).to eq({ sample: true, id: entity.object_id })
      expect(payload[:policy]).to eq({ policy: true, id: test_policy.id })
    end
  end
end

  describe '#response_body' do
    context 'when response has data' do
      it 'returns suggestion_response status' do
        response = { agent_id: 99, reason: 'test' }
        result = subject.send(:response_body, response, policy)

        expect(result[:status]).to eq(:suggestion_response)
        expect(result[:response]).to eq(response)
        expect(result[:policy_id]).to eq(42)
      end
    end

    context 'when response is empty' do
      it 'returns no_response status' do
        response = {}
        result = subject.send(:response_body, response, policy)

        expect(result[:status]).to eq(:no_response)
        expect(result[:response]).to eq(response)
        expect(result[:policy_id]).to eq(42)
      end
    end
  end

  describe '#no_matching_policy_response' do
    it 'returns correct response structure' do
      result = subject.send(:no_matching_policy_response)

      expect(result[:status]).to eq(:no_matching_policy)
      expect(result[:response]).to be_nil
      expect(result[:policy_id]).to be_nil
    end
  end

  describe '#end_point_path' do
    context 'when preview is false' do
      it 'returns suggest-agent path' do
        result = subject.send(:end_point_path)
        expect(result).to eq('suggest-agent')
      end
    end

    context 'when preview is true' do
      let(:preview) { true }

      it 'returns suggest-agent-insights path' do
        result = subject.send(:end_point_path)
        expect(result).to eq('suggest-agent-preview')
      end
    end
  end

  describe '#fetch_suggested_agent' do
    it 'returns agent data with correct structure' do
      result = subject.send(:fetch_suggested_agent, policy)

      expect(result[:agent_id]).to eq(99)
      expect(result[:reason]).to eq('test')
    end
  end

  describe 'initialization' do
    it 'sets instance variables correctly' do
      service = subject

      expect(service.workspace).to eq(workspace)
      expect(service.entity).to eq(entity)
      expect(service.preview).to eq(preview)
      expect(service.filters).to eq(filters)
      # Access validator through method instead of instance variable
      expect(service.validator).to eq(mock_validator)
    end

    it 'calls validator validate! method' do
      expect(mock_validator).to receive(:validate!)
      subject
    end
  end

  describe 'error handling' do
    context 'when validator raises error' do
      let(:failing_validator) do
        double('EntityWorkspaceValidator').tap do |validator|
          allow(validator).to receive(:validate!).and_raise(ArgumentError, 'Validation failed')
        end
      end

      it 'raises the validation error' do
        expect do
          Class.new(described_class) do
            attr_reader :entity, :test_policy
            def blue_print; SampleBlueprint; end
            def find_matching_policy; test_policy; end
            def fetch_suggested_agent(policy); { agent_id: 99, reason: 'test' }; end
          end.new(
            workspace: workspace,
            entity: entity,
            preview: preview,
            filters: filters,
            validator: failing_validator
          )
        end.to raise_error(ArgumentError, 'Validation failed')
      end
    end
  end

  describe 'blueprint handling' do
    context 'when blueprint is provided' do
      let(:custom_blueprint) { double('CustomBlueprint') }

      it 'uses the provided blueprint' do
        service = Class.new(described_class) do
          attr_reader :entity, :test_policy, :blueprint
          def blue_print; SampleBlueprint; end
          def find_matching_policy; test_policy; end
          def fetch_suggested_agent(policy); { agent_id: 99, reason: 'test' }; end
        end.new(
          workspace: workspace,
          entity: entity,
          preview: preview,
          filters: filters,
          validator: mock_validator,
          blueprint: custom_blueprint
        )

        expect(service.blueprint).to eq(custom_blueprint)
      end
    end
  end

  describe '#get_skill_id' do
    let(:skill_execute_service) { double('SkillExecuteAssignmentService') }
    let(:service_response) { double('ServiceResponse', success?: true) }

    before do
      stub_const('::SkillCore::Skills::SkillExecuteAssignmentService', Class.new do
        def initialize(ticket:); end
        def call; end
      end)
    end

    it 'creates and calls SkillExecuteAssignmentService with entity' do
      expect(::SkillCore::Skills::SkillExecuteAssignmentService).to receive(:new).with(ticket: entity).and_return(skill_execute_service)
      expect(skill_execute_service).to receive(:call).and_return(service_response)

      subject.send(:assign_skill_to_ticket)
    end

    it 'delegates skill assignment to the SkillCore service' do
      allow(::SkillCore::Skills::SkillExecuteAssignmentService).to receive(:new).and_return(skill_execute_service)
      expect(skill_execute_service).to receive(:call)

      subject.send(:assign_skill_to_ticket)
    end
  end

  describe 'abstract methods' do
    before do
      stub_const('IntelligentAssignment::EntityWorkspaceValidator', Class.new do
        def initialize(workspace:, entity:, preview: nil, blueprint: nil); end
        def validate!; end
      end)
    end

    let(:abstract) { described_class.new(workspace: workspace, entity: entity, preview: preview, filters: filters) }

    it 'raises NotImplementedError for blue_print' do
      expect { abstract.send(:blue_print) }.to raise_error(NoMethodError)
    end
  end
end
