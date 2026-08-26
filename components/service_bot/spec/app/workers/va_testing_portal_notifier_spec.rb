# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::VaTestingPortalNotifier, type: :controller do
  let(:account) { Account.current }
  let(:user) { create_dummy_customer }
  let(:params) do
    {
      platform: 'support_portal',
      users: [user.id]
    }
  end

  before do
    account.make_current
    allow(I18n).to receive(:t).and_call_original
  end

  describe '#subject' do
    it 'returns the portal template subject translation' do
      allow(I18n).to receive(:t).with('integrations.portal_template.subject').and_return('Portal Notification Subject')
      notifier = described_class.new(params)
      expect(notifier.subject).to eq('Portal Notification Subject')
      expect(I18n).to have_received(:t).with('integrations.portal_template.subject')
    end
  end

  describe '#scope_name' do
    it 'returns support_portal as scope name' do
      notifier = described_class.new(params)
      expect(notifier.scope_name).to eq('support_portal')
    end
  end

  describe '#send_email' do
    it 'sends email with support_portal scope' do
      notifier = described_class.new(params)
      allow(Itil::Notifier).to receive(:send_with_sidekiq)

      notifier.send_email

      expect(Itil::Notifier).to have_received(:send_with_sidekiq).with(
        :va_test_user_onboarding_email,
        account,
        hash_including(scope: 'support_portal')
      )
    end
  end
end
