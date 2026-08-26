# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Channel::Iam::BaseAuthenticator, type: :unit do
  describe '#build headers' do
    it 'raises NotImplementedError - build_iam_auth not defined' do
      expect do
        described_class.new(nil).build_headers
      end.to raise_error(NotImplementedError)
    end
  end

  describe 'portal-from-host hook' do
    it 'does not implement needs_portal_from_request_host? (subclasses opt in)' do
      expect(described_class.new(nil)).not_to respond_to(:needs_portal_from_request_host?)
    end
  end

  describe '#payload' do
    let(:authenticator) { described_class.new(nil) }
    let(:current_user) { instance_double(User, id: 42) }
    let(:current_account) do
      instance_double(Account, id: 100, freshid_account_id: 'fid-abc-123', full_domain: 'test.freshservice.com')
    end

    before do
      allow(authenticator).to receive(:current_user).and_return(current_user)
      allow(authenticator).to receive(:current_account).and_return(current_account)
      allow(current_user).to receive(:agent?).and_return(true)
      allow(AuthHelper).to receive(:token_expiry_time).and_return(3600)
    end

    it 'includes freshid_account_id from current_account' do
      payload = authenticator.send(:payload)
      expect(payload[:freshid_account_id]).to eq('fid-abc-123')
    end

    context 'when Current.original_user is present' do
      before do
        allow(Current).to receive(:original_user).and_return(999)
      end

      it 'includes original_user_id in the payload' do
        payload = authenticator.send(:payload)
        expect(payload[:original_user_id]).to eq('999')
      end
    end

    context 'when Current.original_user is not present' do
      before do
        allow(Current).to receive(:original_user).and_return(nil)
      end

      it 'does not include original_user_id in the payload' do
        payload = authenticator.send(:payload)
        expect(payload).not_to have_key(:original_user_id)
      end
    end
  end
end
