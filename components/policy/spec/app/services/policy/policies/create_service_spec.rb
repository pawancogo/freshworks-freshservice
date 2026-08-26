# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Policy::Policies::CreateService, type: :service do
  include Policy::RiskPolicyHelper

  let(:workspace) { double('Workspace', display_id: 1) }
  let(:scoper) { double_scoper }

  let(:contract) do
    contract = double('Contract')
    allow(contract).to receive(:build_policy) do |params, _ws|
      double('PolicyRecord',
        name: params[:name],
        status: nil,
        active: true,
        published_policy_id: nil,
        'status=': nil,
        'active=': nil,
        save: true
      ).tap do |record|
        allow(record).to receive(:save).and_return(true)
      end
    end
    allow(contract).to receive(:assign_attributes)
    allow(contract).to receive(:delegator_for) do |_policy, **_opts|
      delegator = double('Delegator')
      allow(delegator).to receive(:valid?).and_return(true)
      allow(delegator).to receive(:respond_to?).with(:valid?).and_return(true)
      allow(delegator).to receive(:method).with(:valid?).and_return(double(arity: 1))
      delegator
    end
    contract
  end

  let(:validator) do
    v = double('Validator')
    allow(v).to receive(:valid?).and_return(true)
    allow(v).to receive(:respond_to?).with(:valid?).and_return(true)
    allow(v).to receive(:method).with(:valid?).and_return(double(arity: 1))
    v
  end

  let(:delegator) do
    d = double('Delegator')
    allow(d).to receive(:valid?).and_return(true)
    allow(d).to receive(:respond_to?).with(:valid?).and_return(true)
    allow(d).to receive(:method).with(:valid?).and_return(double(arity: 1))
    d
  end

  let(:base_params) { risk_policy_params }
  let(:base_options) { { validator: validator, delegator: delegator, workspace: workspace } }

  describe '#call' do
    context 'published (non-draft) create' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Standard policy creation with valid params
      # Impact: Core policy creation flow
      it 'creates a published policy successfully' do
        service = described_class.new(
          params: base_params,
          contract: contract,
          options: base_options
        )
        result = service.call
        expect(result).to be_truthy
        expect(service.success?).to be(true)
        expect(service.response).to be_present
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: Invalid params rejected by validator
      # Impact: Prevents creation of policy with bad params
      it 'fails when param validation fails' do
        allow(validator).to receive(:valid?).and_return(false)
        allow(validator).to receive(:errors).and_return(double(full_messages: ['Name is required']))

        service = described_class.new(
          params: base_params,
          contract: contract,
          options: base_options
        )
        result = service.call
        expect(result).to be(false)
        expect(service.failure?).to be(true)
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: Delegator rejects due to business rule violation
      # Impact: Enforces business constraints
      it 'fails when db validation fails' do
        failing_delegator = double('FailingDelegator')
        allow(failing_delegator).to receive(:valid?).and_return(false)
        allow(failing_delegator).to receive(:respond_to?).with(:valid?).and_return(true)
        allow(failing_delegator).to receive(:method).with(:valid?).and_return(double(arity: 1))
        allow(contract).to receive(:delegator_for).and_return(failing_delegator)

        service = described_class.new(
          params: base_params,
          contract: contract,
          options: base_options
        )
        result = service.call
        expect(result).to be(false)
        expect(service.failure?).to be(true)
      end
    end

    context 'draft create' do
      let(:draft_params) { draft_risk_policy_params }

      let(:draft_item) do
        item = double('DraftPolicyRecord',
          name: draft_params[:name],
          status: nil,
          active: true,
          published_policy_id: nil
        )
        allow(item).to receive(:status=) { |val| allow(item).to receive(:status).and_return(val) }
        allow(item).to receive(:active=) { |val| allow(item).to receive(:active).and_return(val) }
        allow(item).to receive(:save).and_return(true)
        item
      end

      before do
        allow(contract).to receive(:build_policy).and_return(draft_item)
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Draft creation with valid params runs param + db validation
      # Impact: Ensures drafts are validated before persisting
      it 'creates a draft policy successfully' do
        service = described_class.new(
          params: draft_params,
          contract: contract,
          options: base_options
        )
        result = service.call
        expect(result).to be_truthy
        expect(service.success?).to be(true)
        expect(draft_item.status).to eq(:draft)
        expect(draft_item.active).to eq(false)
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: Draft creation fails param validation (e.g., empty action_data)
      # Impact: Prevents drafts with missing required fields
      it 'fails when param validation fails for draft' do
        failing_validator = double('FailingValidator')
        allow(failing_validator).to receive(:valid?).with(:draft_create).and_return(false)
        allow(failing_validator).to receive(:respond_to?).with(:valid?).and_return(true)
        allow(failing_validator).to receive(:method).with(:valid?).and_return(double(arity: 1))

        service = described_class.new(
          params: draft_params,
          contract: contract,
          options: base_options.merge(validator: failing_validator)
        )
        result = service.call
        expect(result).to be(false)
        expect(service.failure?).to be(true)
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Draft creation runs db validation via delegator
      # Impact: Name length and uniqueness enforced for drafts
      it 'runs db validation via delegator with :draft_create action' do
        delegator = double('Delegator')
        expect(delegator).to receive(:valid?).with(:draft_create).and_return(true)
        allow(contract).to receive(:delegator_for).and_return(delegator)

        service = described_class.new(
          params: draft_params,
          contract: contract,
          options: base_options
        )
        service.call
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: Draft fails db validation (e.g., name taken)
      # Impact: Prevents drafts with duplicate names
      it 'fails when db validation fails for draft' do
        failing_delegator = double('FailingDelegator')
        allow(failing_delegator).to receive(:valid?).and_return(false)
        allow(failing_delegator).to receive(:respond_to?).with(:valid?).and_return(true)
        allow(failing_delegator).to receive(:method).with(:valid?).and_return(double(arity: 1))
        allow(contract).to receive(:delegator_for).and_return(failing_delegator)

        service = described_class.new(
          params: draft_params,
          contract: contract,
          options: base_options
        )
        result = service.call
        expect(result).to be(false)
        expect(service.failure?).to be(true)
      end

      # Classification: Medium Importance
      # Type: Happy Path
      # Scenario: Draft passes action as :draft_create to delegator
      # Impact: Ensures correct delegator validations are triggered
      it 'passes :draft_create action to the delegator' do
        expect(contract).to receive(:delegator_for)
          .with(draft_item, action: :draft_create, workspace: workspace, params: draft_params)
          .and_return(delegator)

        service = described_class.new(
          params: draft_params,
          contract: contract,
          options: base_options
        )
        service.call
      end
    end

    context 'save failure' do
      let(:failing_item) do
        item = double('FailingRecord',
          name: 'Test',
          status: nil,
          active: true,
          published_policy_id: nil
        )
        allow(item).to receive(:status=)
        allow(item).to receive(:active=)
        allow(item).to receive(:save).and_return(false)
        item
      end

      before do
        allow(contract).to receive(:build_policy).and_return(failing_item)
      end

      # Classification: Medium Importance
      # Type: Edge Case
      # Scenario: AR save fails (model-level validation)
      # Impact: Catches model-level validation failures
      it 'returns failure when save fails' do
        service = described_class.new(
          params: base_params,
          contract: contract,
          options: base_options
        )
        service.call
        expect(service.success?).to be(false)
        expect(service.failure?).to be(true)
      end
    end
  end
end
