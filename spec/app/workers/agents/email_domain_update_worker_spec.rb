# frozen_string_literal: true

RSpec.describe Agents::EmailDomainUpdateWorker, type: :worker, account_mode: :msp do
  describe 'sidekiq options' do
    it { is_expected.to be_processed_in :agent_update }
    it { is_expected.to be_retryable 1 }
  end

  describe '#perform' do
    let(:email_domain) { Faker::Internet.domain_name }
    let(:user_id) { Faker::Number.number.to_i }

    it 'calls the EmailDomainUpdateService' do
      expect(Agents::EmailDomainUpdateService).to receive(:call).with(email_domain: email_domain, user_id: user_id)
      subject.perform(email_domain: email_domain, user_id: user_id)
    end
  end
end
