# frozen_string_literal: true
require "#{ROOT}/api/app/services/user_delegation_service.rb"

RSpec.describe UserDelegationService, type: :unit do
  let(:user_id) { 2 }
  let(:target_user) { double('User', id: user_id, delegation: existing_delegation) }
  let(:existing_delegation) { nil }
  let(:validator_class) { double('ValidatorClass') }
  let(:delegator_class) { double('DelegatorClass') }
  let(:sanitizer) { double('Sanitizer', sanitize: 'test notes') }
  let(:delegation_params) { { notes: 'test notes', delegatee_id: 3, start_date: '2025-12-01' } }
  let(:params) do
    {
      user_id: user_id,
      user_delegation: delegation_params
    }
  end

  subject do
    described_class.new(
      params: params,
      validator_class: validator_class,
      delegator_class: delegator_class,
      sanitizer: sanitizer
    )
  end

  before do
    stub_const('Account', class_double('Account').as_stubbed_const)
    stub_const('User', class_double('User').as_stubbed_const)
    stub_const('RailsFullSanitizer', class_double('RailsFullSanitizer').as_stubbed_const)

    account = double('Account')
    users_relation = double('UsersRelation')
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:users).and_return(users_relation)
    allow(users_relation).to receive(:find_by).with(id: user_id).and_return(target_user)
    allow(User).to receive(:current).and_return(double('CurrentUser', id: 1))
  end

  describe '#initialize' do
    it 'sets instance variables correctly' do
      expect(subject.response).to be_nil
      expect(subject.error).to be_nil
    end
  end

  describe '#show' do
    let(:validator) { double('Validator', valid?: true) }
    let(:delegator) { double('Delegator', valid?: true) }

    before do
      allow(validator_class).to receive(:new).and_return(validator)
      allow(delegator_class).to receive(:new).and_return(delegator)
    end

    context 'when delegation exists' do
      let(:existing_delegation) { double('Delegation') }

      it 'returns true and sets response' do
        result = subject.show

        expect(result).to be true
        expect(subject.response).to eq(existing_delegation)
        expect(subject.error).to be_nil
      end
    end

    context 'when validation fails (delegation not found)' do
      let(:delegator) { double('Delegator', valid?: false, errors: { user_id: ['delegatee_not_found'] }) }

      it 'returns false and sets error' do
        result = subject.show

        expect(result).to be false
        expect(subject.response).to eq(delegator)
        expect(subject.error).to be true
      end
    end
  end

  describe '#create' do
    let(:validator) { double('Validator', valid?: true) }
    let(:delegator) { double('Delegator', valid?: true) }
    let(:delegation) { double('Delegation', persisted?: true) }

    before do
      allow(validator_class).to receive(:new).and_return(validator)
      allow(delegator_class).to receive(:new).and_return(delegator)
    end

    context 'when validation passes and delegation is created successfully' do
      it 'returns true and sets response' do
        allow(target_user).to receive(:create_delegation).and_return(delegation)

        result = subject.create

        expect(result).to be true
        expect(subject.response).to eq(delegation)
        expect(subject.error).to be_nil
      end

      it 'passes params to the delegator' do
        allow(target_user).to receive(:create_delegation).and_return(delegation)

        subject.create

        expect(delegator_class).to have_received(:new).with(
          hash_including(action: :create)
        )
      end
    end

    context 'when validator fails' do
      let(:validator) { double('Validator', valid?: false, errors: { delegatee_id: ['invalid'] }) }

      it 'returns false and sets error' do
        result = subject.create

        expect(result).to be false
        expect(subject.response).to eq(validator)
        expect(subject.error).to be true
      end

      it 'does not call create_delegation' do
        expect(target_user).not_to receive(:create_delegation)
        subject.create
      end
    end

    context 'when delegator fails' do
      let(:delegator) { double('Delegator', valid?: false, errors: { delegation: ['duplicate'] }) }

      it 'returns false and sets error' do
        result = subject.create

        expect(result).to be false
        expect(subject.response).to eq(delegator)
        expect(subject.error).to be true
      end
    end

    context 'when delegation is not persisted' do
      let(:delegation) { double('Delegation', persisted?: false) }

      it 'returns false and sets error' do
        allow(target_user).to receive(:create_delegation).and_return(delegation)

        result = subject.create

        expect(result).to be false
        expect(subject.response).to eq(delegation)
        expect(subject.error).to be true
      end
    end
  end

  describe '#update' do
    let(:existing_delegation) { double('Delegation', update: true) }
    let(:delegation_params) { { notes: 'updated notes', end_date: '2025-12-31' } }
    let(:validator) { double('Validator', valid?: true) }
    let(:delegator) { double('Delegator', valid?: true) }

    before do
      allow(validator_class).to receive(:new).and_return(validator)
      allow(delegator_class).to receive(:new).and_return(delegator)
    end

    context 'when validation passes and update succeeds' do
      it 'returns true and sets response' do
        result = subject.update

        expect(result).to be true
        expect(subject.response).to eq(existing_delegation)
        expect(subject.error).to be_nil
      end

      it 'passes params to the delegator' do
        subject.update

        expect(delegator_class).to have_received(:new).with(
          hash_including(action: :update)
        )
      end
    end

    context 'when validation fails' do
      let(:validator) { double('Validator', valid?: false) }

      it 'returns false without calling update' do
        expect(existing_delegation).not_to receive(:update)

        result = subject.update

        expect(result).to be false
        expect(subject.error).to be true
      end
    end

    context 'when update fails' do
      it 'returns false and sets error' do
        allow(existing_delegation).to receive(:update).and_return(false)

        result = subject.update

        expect(result).to be false
        expect(subject.response).to eq(existing_delegation)
        expect(subject.error).to be true
      end
    end
  end

  describe '#destroy' do
    let(:existing_delegation) { double('Delegation') }
    let(:validator) { double('Validator', valid?: true) }
    let(:delegator) { double('Delegator', valid?: true) }

    before do
      allow(validator_class).to receive(:new).and_return(validator)
      allow(delegator_class).to receive(:new).and_return(delegator)
    end

    context 'when destroy succeeds' do
      it 'returns true and sets response' do
        allow(existing_delegation).to receive(:destroy).and_return(true)

        result = subject.destroy

        expect(result).to be true
        expect(subject.response).to eq(existing_delegation)
        expect(subject.error).to be_nil
      end
    end

    context 'when destroy fails' do
      it 'returns false and sets error' do
        allow(existing_delegation).to receive(:destroy).and_return(false)

        result = subject.destroy

        expect(result).to be false
        expect(subject.response).to eq(existing_delegation)
        expect(subject.error).to be true
      end
    end

    context 'when validation fails on destroy' do
      let(:validator) { double('Validator', valid?: false, errors: { user_id: ['not_found'] }) }

      it 'returns false without calling destroy' do
        expect(existing_delegation).not_to receive(:destroy)

        result = subject.destroy

        expect(result).to be false
        expect(subject.response).to eq(validator)
        expect(subject.error).to be true
      end
    end
  end

  describe '#sanitize_notes!' do
    let(:validator) { double('Validator', valid?: true) }
    let(:delegator) { double('Delegator', valid?: true) }
    let(:delegation) { double('Delegation', persisted?: true) }

    before do
      allow(validator_class).to receive(:new).and_return(validator)
      allow(delegator_class).to receive(:new).and_return(delegator)
      allow(target_user).to receive(:create_delegation).and_return(delegation)
    end

    it 'sanitizes notes' do
      params_with_notes = {
        user_id: user_id,
        user_delegation: { notes: 'test notes', delegatee_id: 3, start_date: '2025-12-01' }
      }
      service = described_class.new(
        params: params_with_notes,
        validator_class: validator_class,
        delegator_class: delegator_class,
        sanitizer: sanitizer
      )

      service.create

      expect(target_user).to have_received(:create_delegation).with(
        hash_including(notes: 'test notes')
      )
    end

    it 'handles nil notes' do
      params_without_notes = {
        user_id: user_id,
        user_delegation: { delegatee_id: 3, start_date: '2025-12-01' }
      }
      service = described_class.new(
        params: params_without_notes,
        validator_class: validator_class,
        delegator_class: delegator_class,
        sanitizer: sanitizer
      )

      expect { service.create }.not_to raise_error
    end
  end
end
