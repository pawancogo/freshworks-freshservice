# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Policy::Public::PolicyFetcherService, type: :unit do
  subject(:service) do
    described_class.new(policy_id: policy_id, module_type: module_type, policy_type: policy_type)
  end

  let(:policy_id)   { 42 }
  let(:module_type) { :ticket }
  let(:policy_type) { :xla_policy }

  # --- Stubs -------------------------------------------------------------

  let(:blueprint)        { double('Blueprint') }
  let(:policy_model)     { double('PolicyModelClass') }
  let(:scoped_relation)  { double('Relation') }
  let(:policy_record)    { double('PolicyRecord', id: policy_id) }

  let(:contract) do
    double(
      'Contract',
      policy_model_class: policy_model,
      associated_models: [:xla_rules, :workspace],
      blueprint: blueprint,
      response_view: :public_show
    )
  end

  let(:contract_resolver) { class_double(::Policy::Contracts::ContractResolver) }
  let(:account)           { double('Account', id: 7) }

  before do
    stub_const('::Policy::Contracts::ContractResolver', contract_resolver)
    allow(::Account).to receive(:current).and_return(account)
    allow(contract_resolver).to receive(:resolve).and_return(contract)
    allow(policy_model).to receive(:includes).with(:xla_rules, :workspace).and_return(scoped_relation)
    allow(scoped_relation).to receive(:find_by).and_return(policy_record)
    allow(blueprint).to receive(:render_as_hash).and_return(
      { id: policy_id, name: 'Prio-P1 XLA' }
    )
  end

  describe '#call' do
    it 'resolves the contract from (module_type, policy_type)' do
      service.call
      expect(contract_resolver).to have_received(:resolve).with(module_type, policy_type)
    end

    it 'eager-loads the contract-declared associations' do
      service.call
      expect(policy_model).to have_received(:includes).with(:xla_rules, :workspace)
    end

    it 'scopes the find to the current account' do
      service.call
      expect(scoped_relation).to have_received(:find_by).with(id: policy_id, account_id: account.id)
    end

    it 'renders the fetched record through the contract blueprint using the contract-declared view' do
      service.call
      expect(blueprint).to have_received(:render_as_hash).with(
        policy_record,
        view: :public_show,
        normalize_action_data: false
      )
    end

    it 'returns the rendered hash' do
      expect(service.call).to eq(id: policy_id, name: 'Prio-P1 XLA')
    end

    context 'when the contract is unknown' do
      before do
        allow(contract_resolver).to receive(:resolve)
          .and_raise(::Policy::Contracts::UnknownPolicyType, 'no contract')
      end

      it 'swallows the UnknownPolicyType error and returns an empty hash' do
        expect(service.call).to eq({})
      end

      it 'never reaches the policy model lookup' do
        service.call
        expect(policy_model).not_to have_received(:includes)
      end
    end

    context 'when the policy record is not found for the current account' do
      before do
        allow(scoped_relation).to receive(:find_by).and_return(nil)
      end

      it 'returns an empty hash without invoking the blueprint' do
        expect(service.call).to eq({})
        expect(blueprint).not_to have_received(:render_as_hash)
      end
    end
  end

  describe 'input handling' do
    it 'exposes policy_id, module_type and policy_type via attr_readers' do
      expect(service.policy_id).to eq(policy_id)
      expect(service.module_type).to eq(module_type)
      expect(service.policy_type).to eq(policy_type)
    end
  end
end
