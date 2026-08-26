# frozen_string_literal: true

require 'spec_helper'

describe User, type: :model do
  describe '#resolve_portal_for_api_key_notification' do
    let(:account) { double('Account', id: 1, portal_name: 'Support Portal') }
    let(:user) do
      User.new(email: 'agent@example.com', name: 'Agent').tap do |u|
        allow(u).to receive(:account).and_return(account)
      end
    end

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:old_sandbox?).and_return(false)
    end

    context 'when multiple_portals_itsm_enabled? is true' do
      let(:resolved_portal) { double('Portal', portal_name: 'Resolved Portal') }

      before do
        allow(account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(Email::PortalResolver).to receive(:resolve).and_return(resolved_portal)
      end

      it 'calls Email::PortalResolver.resolve with resolution_type: :global_module and user: self' do
        user.send(:resolve_portal_for_api_key_notification)

        expect(Email::PortalResolver).to have_received(:resolve).with(
          resolution_type: :global_module,
          recipient: user
        )
      end

      it 'returns the resolved portal' do
        result = user.send(:resolve_portal_for_api_key_notification)

        expect(result).to eq(resolved_portal)
      end
    end

    context 'when multiple_portals_itsm_enabled? is false' do
      before do
        allow(account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(Email::PortalResolver).to receive(:resolve)
      end

      it 'does not call Email::PortalResolver.resolve' do
        allow(Portal).to receive(:current).and_return(double('Portal'))

        user.send(:resolve_portal_for_api_key_notification)

        expect(Email::PortalResolver).not_to have_received(:resolve)
      end

      context 'when Portal.current is present' do
        let(:current_portal) { double('Portal', portal_name: 'Current Portal') }

        before { allow(Portal).to receive(:current).and_return(current_portal) }

        it 'returns Portal.current' do
          result = user.send(:resolve_portal_for_api_key_notification)

          expect(result).to eq(current_portal)
        end
      end

      context 'when Portal.current is nil' do
        before { allow(Portal).to receive(:current).and_return(nil) }

        it 'falls back to Account.current' do
          result = user.send(:resolve_portal_for_api_key_notification)

          expect(result).to eq(account)
        end
      end
    end
  end
end
