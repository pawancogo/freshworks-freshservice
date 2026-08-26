# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Policy::Contracts::BaseContract, type: :model do
  subject(:contract) { described_class.new }

  describe 'abstract methods raise NotImplementedError' do
    it('#module_type')       { expect { contract.module_type }.to raise_error(NotImplementedError) }
    it('#policy_type')       { expect { contract.policy_type }.to raise_error(NotImplementedError) }
    it('#scoper')            { expect { contract.scoper(double) }.to raise_error(NotImplementedError) }
    it('#policy_model_class') { expect { contract.policy_model_class }.to raise_error(NotImplementedError) }
  end

  describe '#permitted_params' do
    it 'returns BASE_PERMITTED_PARAMS' do
      expect(contract.permitted_params).to eq(described_class::BASE_PERMITTED_PARAMS)
    end
  end

  describe '#blueprint' do
    it 'returns PolicyBlueprint' do
      expect(contract.blueprint).to eq(::Policy::PolicyBlueprint)
    end
  end

  describe '#response_view' do
    it 'returns :common' do
      expect(contract.response_view).to eq(:common)
    end
  end

  describe '#max_policies' do
    it 'returns 200' do
      expect(contract.max_policies).to eq(200)
    end
  end

  describe '#required_feature_flag' do
    it 'returns nil by default' do
      expect(contract.required_feature_flag).to be_nil
    end
  end

  describe '#hard_delete?' do
    it 'returns false by default' do
      expect(contract.hard_delete?).to be(false)
    end
  end

  describe '#pre_actions' do
    it 'returns an empty array for any action' do
      expect(contract.pre_actions(:create)).to eq([])
      expect(contract.pre_actions(:update)).to eq([])
      expect(contract.pre_actions(:destroy)).to eq([])
    end
  end

  describe '#post_actions' do
    it 'returns an empty array for any action' do
      expect(contract.post_actions(:create)).to eq([])
      expect(contract.post_actions(:update)).to eq([])
      expect(contract.post_actions(:destroy)).to eq([])
    end
  end

  describe '#associated_models' do
    it 'returns default associated models' do
      expect(contract.associated_models).to eq(%i[policy_detail draft_policy])
    end
  end

  describe '#validator_for' do
    it 'returns a BaseValidation excluding control params' do
      params = { name: 'Test', policy_type: :risk_policy, save_as_draft: 'true' }
      validator = contract.validator_for(params)
      expect(validator).to be_a(::Policy::Policies::BaseValidation)
    end
  end

  # Methods that depend on subclass implementations need a concrete test subclass
  context 'with concrete subclass' do
    let(:model_class) { ::Policy::Change::RiskPolicy }
    let(:concrete_class) do
      klass = model_class
      Class.new(described_class) do
        define_method(:module_type)       { :change }
        define_method(:policy_type)       { :test_policy }
        define_method(:scoper)            { |ws| ws.policies }
        define_method(:policy_model_class) { klass }
      end
    end
    let(:contract) { concrete_class.new }

    describe '#delegator_for' do
      it 'returns a PolicyDelegator' do
        workspace = double('Workspace', policies: double('Scope'))
        policy = double('Policy')
        delegator = contract.delegator_for(policy, action: :create, workspace: workspace)
        expect(delegator).to be_a(::Policy::PolicyDelegator)
      end
    end

    describe '#build_policy' do
      it 'sets created_by and updated_by from User.current' do
        workspace = double('Workspace', display_id: 1)
        account = double('Account', id: 99)
        user = double('User', id: 42)
        allow(Account).to receive(:current).and_return(account)
        allow(User).to receive(:current).and_return(user)

        policy = double('Policy')
        allow(model_class).to receive(:new).and_return(policy)
        allow(policy).to receive(:build_policy_detail)

        contract.build_policy({}, workspace)

        expect(model_class).to have_received(:new).with(hash_including(
          created_by: 42,
          updated_by: 42,
          account_id: 99
        ))
      end

      it 'handles nil User.current gracefully' do
        workspace = double('Workspace', display_id: 1)
        account = double('Account', id: 99)
        allow(Account).to receive(:current).and_return(account)
        allow(User).to receive(:current).and_return(nil)

        policy = double('Policy')
        allow(model_class).to receive(:new).and_return(policy)
        allow(policy).to receive(:build_policy_detail)

        contract.build_policy({}, workspace)

        expect(model_class).to have_received(:new).with(hash_including(
          created_by: nil,
          updated_by: nil
        ))
      end
    end

    describe '#apply_filters' do
      let(:scope) { double('Scope') }

      it 'filters by active when param is present' do
        filtered = double('Filtered')
        allow(scope).to receive(:where).with(active: true).and_return(filtered)
        expect(contract.apply_filters(scope, { active: 'true' })).to eq(filtered)
      end

      it 'skips active filter when param is nil' do
        expect(contract.apply_filters(scope, { active: nil })).to eq(scope)
      end

      it 'filters by is_default when param is present' do
        filtered = double('Filtered')
        allow(scope).to receive(:where).with(is_default: false).and_return(filtered)
        expect(contract.apply_filters(scope, { is_default: 'false' })).to eq(filtered)
      end

      it 'skips is_default filter when param is nil' do
        expect(contract.apply_filters(scope, { is_default: nil })).to eq(scope)
      end

      it 'applies both filters when both params are present' do
        mid_scope = double('MidScope')
        final_scope = double('FinalScope')
        allow(scope).to receive(:where).with(active: true).and_return(mid_scope)
        allow(mid_scope).to receive(:where).with(is_default: true).and_return(final_scope)
        expect(contract.apply_filters(scope, { active: 'true', is_default: 'true' })).to eq(final_scope)
      end
    end

    describe '#assign_attributes — assign_policy_detail branch coverage' do
      let(:detail) { double('PolicyDetail') }

      context 'when policy already has a policy_detail' do
        let(:policy) do
          p = double('Policy')
          allow(p).to receive(:assign_attributes)
          allow(p).to receive(:policy_detail).and_return(detail)
          p
        end

        it 'assigns condition_data when present' do
          allow(detail).to receive(:condition_data=)
          allow(detail).to receive(:action_data=)
          contract.assign_attributes(policy, { name: 'T', condition_data: { all: [] }, action_data: { x: 1 } })
          expect(detail).to have_received(:condition_data=).with({ all: [] })
          expect(detail).to have_received(:action_data=).with({ x: 1 })
        end

        it 'skips condition_data and action_data when absent' do
          expect(detail).not_to receive(:condition_data=)
          expect(detail).not_to receive(:action_data=)
          contract.assign_attributes(policy, { name: 'T' })
        end

        it 'does not re-assign policy_detail when already present' do
          allow(detail).to receive(:condition_data=)
          expect(policy).not_to receive(:policy_detail=)
          contract.assign_attributes(policy, { name: 'T', condition_data: { all: [] } })
        end

        it 'uses explicit active and is_default when keys are present in params' do
          allow(detail).to receive(:condition_data=)
          contract.assign_attributes(policy, { name: 'T', active: false, is_default: true, condition_data: { all: [] } })
          expect(policy).to have_received(:assign_attributes).with(hash_including(active: false, is_default: true))
        end

        it 'defaults active to true and is_default to false when keys are absent' do
          contract.assign_attributes(policy, { name: 'T' })
          expect(policy).to have_received(:assign_attributes).with(hash_including(active: true, is_default: false))
        end
      end

      context 'when policy has no policy_detail' do
        let(:policy) do
          p = double('Policy')
          allow(p).to receive(:assign_attributes)
          allow(p).to receive(:policy_detail).and_return(nil)
          allow(p).to receive(:build_policy_detail).and_return(detail)
          allow(p).to receive(:policy_detail=)
          p
        end

        it 'builds a new policy_detail and assigns it' do
          account = double('Account', id: 1)
          allow(Account).to receive(:current).and_return(account)
          allow(detail).to receive(:condition_data=)
          allow(detail).to receive(:action_data=)

          contract.assign_attributes(policy, { name: 'T', condition_data: { all: [] } })

          expect(policy).to have_received(:build_policy_detail).with(account_id: 1)
          expect(policy).to have_received(:policy_detail=).with(detail)
        end
      end
    end
  end
end
