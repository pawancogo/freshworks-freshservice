# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::RaiseTicketPortalUrl, type: :unit do
  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
    allow(WorkspaceStrategies::Helpers::User).to receive(:fetch).with('portal', nil, @agent).and_return(
      double('portal_helper', host: 'sample.freshservice.com')
    )
    allow(Rails.application.routes.url_helpers).to receive(:support_tickets_new_url).and_return('https://sample.freshservice.com/support/tickets/new')
  end

  describe '.build' do
    let(:base_params) do
      {
        user: @agent,
        query_text: 'printer issues',
        trace_id: 'trace-abc',
        conversation_id: 'conv-123'
      }
    end

    it 'returns the portal URL built by Rails url_helpers' do
      result = described_class.build(**base_params)
      expect(result).to eq('https://sample.freshservice.com/support/tickets/new')
    end

    it 'truncates query_text to 500 characters' do
      long_text = 'a' * 600
      expect(Rails.application.routes.url_helpers).to receive(:support_tickets_new_url).with(
        hash_including(query_text: 'a' * 501, description: 'a' * 501)
      ).and_return('https://sample.freshservice.com/support/tickets/new')
      described_class.build(**base_params.merge(query_text: long_text))
    end

    it 'passes is_helpful false by default' do
      expect(Rails.application.routes.url_helpers).to receive(:support_tickets_new_url).with(
        hash_including(is_helpful: false)
      ).and_return('https://sample.freshservice.com/support/tickets/new')
      described_class.build(**base_params)
    end

    context 'when workspace_id is present and account supports_v2' do
      let(:workspace) { double('Workspace', active?: true) }

      before do
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
        allow(Account.current).to receive(:workspaces_from_cache_by_display_ids).and_return({ 1 => workspace })
      end

      it 'includes workspace_id in params when workspace is active' do
        expect(Rails.application.routes.url_helpers).to receive(:support_tickets_new_url).with(
          hash_including(workspace_id: 1)
        ).and_return('https://sample.freshservice.com/support/tickets/new')
        described_class.build(**base_params.merge(workspace_id: 1))
      end

      context 'when workspace is not active' do
        let(:workspace) { double('Workspace', active?: false) }

        it 'does not include workspace_id' do
          expect(Rails.application.routes.url_helpers).to receive(:support_tickets_new_url).with(
            hash_excluding(workspace_id: anything)
          ).and_return('https://sample.freshservice.com/support/tickets/new')
          described_class.build(**base_params.merge(workspace_id: 1))
        end
      end

      context 'when workspace is not found' do
        before do
          allow(Account.current).to receive(:workspaces_from_cache_by_display_ids).and_return({})
        end

        it 'does not include workspace_id' do
          expect(Rails.application.routes.url_helpers).to receive(:support_tickets_new_url).with(
            hash_excluding(workspace_id: anything)
          ).and_return('https://sample.freshservice.com/support/tickets/new')
          described_class.build(**base_params.merge(workspace_id: 1))
        end
      end
    end

    context 'when workspace_id is blank' do
      before do
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      end

      it 'does not include workspace_id in URL params' do
        expect(Rails.application.routes.url_helpers).to receive(:support_tickets_new_url).with(
          hash_excluding(workspace_id: anything)
        ).and_return('https://sample.freshservice.com/support/tickets/new')
        described_class.build(**base_params.merge(workspace_id: nil))
      end
    end

    context 'when support_v2? is false' do
      before do
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(false)
      end

      it 'does not include workspace_id even when workspace_id is given' do
        expect(Rails.application.routes.url_helpers).to receive(:support_tickets_new_url).with(
          hash_excluding(workspace_id: anything)
        ).and_return('https://sample.freshservice.com/support/tickets/new')
        described_class.build(**base_params.merge(workspace_id: 1))
      end
    end
  end

  describe '.raise_ticket_link?' do
    it 'returns true when URL contains the portal path fragment' do
      url = 'https://sample.freshservice.com/support/tickets/new?query_text=vpn'
      expect(described_class.raise_ticket_link?(url)).to be true
    end

    it 'returns false when URL does not contain the portal path fragment' do
      url = 'https://sample.freshservice.com/support/search'
      expect(described_class.raise_ticket_link?(url)).to be false
    end

    it 'returns false for nil' do
      expect(described_class.raise_ticket_link?(nil)).to be false
    end

    it 'returns false for empty string' do
      expect(described_class.raise_ticket_link?('')).to be false
    end

    it 'exposes PORTAL_PATH_FRAGMENT constant' do
      expect(described_class::PORTAL_PATH_FRAGMENT).to eq('/support/tickets/new')
    end
  end
end
