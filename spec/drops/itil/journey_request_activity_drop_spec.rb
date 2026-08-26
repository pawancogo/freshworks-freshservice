# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Itil::JourneyRequestActivityDrop, type: :unit do
  let(:account) do
    double(
      'Account',
      host: 'host',
      url_protocol: 'https',
      esm_multiple_portals_itsm?: false
    )
  end
  let(:source) do
    double(
      'JourneyRequestActivity',
      display_id: 10_001,
      human_display_id: 'J-1001',
      name: 'Activity Name',
      title: 'Activity Title',
      due_date: Time.zone.parse('2025-12-31 12:00'),
      status: 'in_progress',
      journey_request_id: 100,
      journey: journey_double
    )
  end
  let(:journey_double) { double('Journey') }
  let(:drop) { described_class.new(source) }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#id' do
    it 'returns display_id from source' do
      expect(drop.id).to eq(10_001)
    end
  end

  describe '#name' do
    it 'returns name from source' do
      expect(drop.name).to eq('Activity Name')
    end
  end

  describe '#title' do
    it 'returns title from source' do
      expect(drop.title).to eq('Activity Title')
    end
  end

  describe '#description' do
    it 'returns title from source' do
      expect(drop.description).to eq('Activity Title')
    end
  end

  describe '#url' do
    it 'returns support_portal_url' do
      expect(drop.url).to eq("#{account.url_protocol}://#{account.host}/support/journey_requests/100")
    end
  end

  describe '#support_portal_url' do
    it 'builds URL with account protocol, host and journey_request_id' do
      expect(drop.support_portal_url).to eq("#{account.url_protocol}://#{account.host}/support/journey_requests/100")
    end
  end

  describe '#agent_portal_url' do
    it 'builds agent portal URL with journey_request_id' do
      expect(drop.agent_portal_url).to eq("#{account.url_protocol}://#{account.host}/a/journeys/requests/100")
    end
  end

  context 'when esm_multiple_portals_itsm is enabled' do
    before do
      allow(account).to receive(:esm_multiple_portals_itsm?).and_return(true)
    end

    context 'with recipient_host in liquid registers' do
      let(:recipient_host) { 'recipient.workspace.example' }

      before do
        allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'host',
          source,
          recipient_host
        ).and_return('placeholder-resolved.example')
      end

      it 'resolves host via PlaceholderMethods for support_portal_url' do
        ctx = Liquid::Context.new({}, {}, { recipient_host: recipient_host })
        drop.context = ctx
        expect(drop.support_portal_url).to eq("#{account.url_protocol}://placeholder-resolved.example/support/journey_requests/100")
      end

      it 'resolves host via PlaceholderMethods for agent_portal_url' do
        ctx = Liquid::Context.new({}, {}, { recipient_host: recipient_host })
        drop.context = ctx
        expect(drop.agent_portal_url).to eq("#{account.url_protocol}://placeholder-resolved.example/a/journeys/requests/100")
      end
    end

    context 'when recipient_host is absent from liquid registers' do
      before do
        allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'host',
          source,
          nil
        ).and_return('resolved-without-register.example')
      end

      it 'passes nil recipient_host from registers to PlaceholderMethods.fetch' do
        ctx = Liquid::Context.new({}, {}, {})
        drop.context = ctx
        expect(drop.support_portal_url).to eq(
          "#{account.url_protocol}://resolved-without-register.example/support/journey_requests/100"
        )
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to have_received(:fetch).with('host', source, nil)
      end

      it 'passes nil recipient_host from registers is nil to PlaceholderMethods.fetch' do
        ctx = Liquid::Context.new({}, {}, nil)
        drop.context = ctx
        expect(drop.support_portal_url).to eq(
          "#{account.url_protocol}://resolved-without-register.example/support/journey_requests/100"
        )
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to have_received(:fetch).with('host', source, nil)
      end
    end
  end

  describe '#due_date' do
    it 'returns due_date from source' do
      expect(drop.due_date).to eq(Time.zone.parse('2025-12-31 12:00'))
    end
  end

  describe '#status' do
    it 'returns status with underscores replaced by spaces' do
      expect(drop.status).to eq('in progress')
    end

    it 'returns nil when source status is nil' do
      allow(source).to receive(:status).and_return(nil)
      expect(drop.status).to be_nil
    end
  end

  describe '#agent' do
    it 'returns empty hash' do
      expect(drop.agent).to eq({})
    end
  end

  describe '#journey' do
    it 'returns journey from source' do
      expect(drop.journey).to eq(journey_double)
    end
  end
end
