# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::UpdateTicketAlertsWorker, type: :worker do
  let(:display_id) { Faker::Number.number(digits: 3) }
  let(:args) { { display_id: display_id, action: action } }
  let(:proxy_service) { instance_double('Ams::ProxyService') }
  let(:worker) { described_class.new }

  before do
    allow(Ams::ProxyService).to receive(:new).and_return(proxy_service)
    allow(proxy_service).to receive(:perform)
  end

  it 'does not raise any errors' do
    Sidekiq::Testing.inline! do
      expect do
        worker.perform(action: :close_alerts, display_id: display_id)
      end.not_to raise_error
    end
  end

  describe '#perform' do
    before do
      allow(Ams::ProxyService).to receive(:new).and_return(proxy_service)
      allow(proxy_service).to receive(:perform)
    end

    context 'when action is close_alerts' do
      let(:action) { 'close_alerts' }
      let(:expected_payload) do
        {
          update_field: 'state',
          incident_id: display_id,
          alerts: {
            state: Ams::Constants::ALERT_STATE[:resolved]
          }
        }
      end

      it 'calls ProxyService with the correct parameters for close_alerts' do
        worker = described_class.new
        expect(worker).to receive(:close_alerts).with(display_id).and_return(expected_payload)
        expect(Ams::ProxyService).to receive(:new).with(
          expected_payload,
          (Ams::Constants::CHANNEL_ENDPOINTS[:bulk_update]).to_s,
          :PUT
        )
        expect(proxy_service).to receive(:perform)
        worker.perform(args)
      end
    end

    context 'when action is unlink_ticket' do
      let(:action) { 'unlink_ticket' }
      let(:expected_payload) do
        {
          update_field: 'incident_id',
          incident_id: display_id,
          alerts: {
            incident_id: nil,
            incident_ref_id: nil
          }
        }
      end

      it 'calls ProxyService with the correct parameters for unlink_ticket' do
        worker = described_class.new
        expect(worker).to receive(:unlink_ticket).with(display_id).and_return(expected_payload)
        expect(Ams::ProxyService).to receive(:new).with(
          expected_payload,
          (Ams::Constants::CHANNEL_ENDPOINTS[:bulk_update]).to_s,
          :PUT
        )
        expect(proxy_service).to receive(:perform)
        worker.perform(args)
      end
    end

    context 'when an invalid action is provided' do
      let(:action) { 'invalid_action' }

      it 'raises a NoMethodError' do
        worker = described_class.new

        expect do
          worker.perform(args)
        end.to raise_error(NoMethodError, /undefined method 'invalid_action'/)
      end
    end
  end
end
