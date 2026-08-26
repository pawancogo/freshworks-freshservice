# frozen_string_literal: true
require_relative '../../spec_helper'

describe Workato::AccountDeleter do

  describe 'enqueue' do
      it 'should enqueue worker and increase job size' do
        allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return(nil))
        subscription = @account.subscription
        subscription.state = 'suspended'
        subscription.save!
        expect { described_class.enqueue(rand(1...10)) }.to change(described_class.jobs, :size).by(1)
      end
    end

  describe '#calling account delete worker' do
    it 'should call account delete client service' do
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return(nil))
      expect_any_instance_of(Workato::Client).to receive(:delete_tenant).once.and_return('')
      described_class.new.perform({ account_id: rand(1...10) })
    end
  end
end
