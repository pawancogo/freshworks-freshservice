# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Freshid::V2::Extensions::Factory do
  describe '.for' do
    let(:attributes) { { some: 'attributes' } }

    context 'when type is user' do
      it 'returns an instance of Freshid::V2::Extensions::User::Requester' do
        result = described_class.for('user', attributes)
        expect(result).to be_an_instance_of(Freshid::V2::Extensions::User::Requester)
      end
    end

    context 'when type is agent' do
      it 'returns an instance of Freshid::V2::Extensions::User::Agent' do
        result = described_class.for('agent', attributes)
        expect(result).to be_an_instance_of(Freshid::V2::Extensions::User::Agent)
      end
    end

    context 'when type is account' do
      it 'returns an instance of Freshid::V2::Extensions::Account::Account' do
        result = described_class.for('account', attributes)
        expect(result).to be_an_instance_of(Freshid::V2::Extensions::Account::Account)
      end
    end

    context 'when type is subscription' do
      it 'returns an instance of Freshid::V2::Extensions::Account::Subscription' do
        result = described_class.for('subscription', attributes)
        expect(result).to be_an_instance_of(Freshid::V2::Extensions::Account::Subscription)
      end
    end

    context 'when type is system_user' do
      it 'returns an instance of Freshid::V2::Extensions::User::SystemUser' do
        result = described_class.for('system_user', attributes)
        expect(result).to be_an_instance_of(Freshid::V2::Extensions::User::SystemUser)
      end
    end

    context 'when type is portal' do
      it 'returns an instance of Freshid::V2::Extensions::Account::Portal' do
        result = described_class.for('portal', attributes)
        expect(result).to be_an_instance_of(Freshid::V2::Extensions::Account::Portal)
      end
    end

    context 'when type is invalid' do
      it 'raises an error' do
        expect { described_class.for('invalid_type', attributes) }.to raise_error(NoMethodError)
      end
    end

    context 'when type is nil' do
      it 'raises an error' do
        expect { described_class.for(nil, attributes) }.to raise_error(NoMethodError)
      end
    end
  end
end
