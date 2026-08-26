# frozen_string_literal: true
require 'spec_helper'

RSpec.describe SlackBlockKitHelpers::UserHelper do
  describe '#profile_url' do
    context 'when organisation domain present' do
      let(:organisation_domain) { 'example.com' }
      let(:account) { double('Account', organisation_domain: organisation_domain, host: nil) }
      let(:user) { double('User', id: 123) }

      before do
        allow(Account).to receive(:current).and_return(account)
        allow(User).to receive(:current).and_return(user)
      end

      it 'returns the profile URL with organisation domain' do
        expect(described_class.profile_url).to eq("https://#{organisation_domain}/profile")
      end
    end

    context 'when organisation domain not present' do
      let(:full_domain) { 'example.org' }
      let(:account) { double('Account', organisation_domain: nil, host: full_domain) }
      let(:user) { double('User', id: 123) }

      before do
        allow(Account).to receive(:current).and_return(account)
        allow(User).to receive(:current).and_return(user)
      end

      it 'returns the profile URL with full domain' do
        expect(described_class.profile_url).to eq("https://#{full_domain}/support/profile/edit")
      end
    end
  end
end
