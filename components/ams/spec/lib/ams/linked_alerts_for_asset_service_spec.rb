# frozen_string_literal: true

require_relative '../../spec_helper'

describe ::Ams::LinkedAlertsForAssetService, type: :helper do
  include AccountHelper

  let(:account_id) { @account.id }
  let(:asset_id) { '12345' }
  let(:params) { { asset_id: asset_id } }
  let(:service) { described_class.new(params) }
  let(:proxy_url) { "/api/_/ams/channel/assets/#{asset_id}/alerts" }
  let(:proxy_service_double) { instance_double(Ams::ProxyService) }
  let(:alerts_response) do
    '{ "alerts": [{ "id": 771, "display_id": 771, "severity": "critical", "state": "open", "subject": "test_alert_response", "updated_at": "2024-09-12 07:39:54 UTC" }] }'
  end

  before do
    allow(service).to receive(:current_account).and_return(@account)
  end

  describe '#call' do
    context 'when the API request is successful' do
      before do
        allow(Ams::ProxyService).to receive(:new).with(nil, proxy_url, :GET).and_return(proxy_service_double)
      end

      it 'returns the parsed JSON response when successful' do
        allow(proxy_service_double).to receive(:perform).and_return(double(code: 200, body: alerts_response))
        result = service.call
        expect(result).to eq(JSON.parse(alerts_response))
      end
    end

    context 'when the API request fails with an exception' do
      before do
        allow_any_instance_of(Ams::ProxyService).to receive(:new).with(nil, proxy_url, :GET).and_raise(RestClient::Exception)
      end

      it 'does not raise an error and notices it with NewRelic' do
        expect(NewRelic::Agent).to receive(:notice_error)
        result = service.call
        expect { result }.not_to raise_error
        expect(result).to be_empty
      end
    end

    context 'when the API request fails with a Circuitbox::ServiceFailureError' do
      before do
        allow_any_instance_of(Ams::ProxyService).to receive(:new).with(nil, proxy_url, :GET).and_raise(Circuitbox::ServiceFailureError)
      end

      it 'notices the error with NewRelic' do
        expect(NewRelic::Agent).to receive(:notice_error)
        result = service.call
        expect { result }.not_to raise_error
        expect(result).to be_empty
      end
    end

    context 'when the API request fails with a Circuitbox::OpenCircuitError' do
      before do
        allow_any_instance_of(Ams::ProxyService).to receive(:new).with(nil, proxy_url, :GET).and_raise(Circuitbox::OpenCircuitError)
      end

      it 'notices the error with NewRelic' do
        expect(NewRelic::Agent).to receive(:notice_error)
        result = service.call
        expect { result }.not_to raise_error
        expect(result).to be_empty
      end
    end

    # Tests for the exact timeout/connection scenarios that were causing asset page crashes
    context 'when the API request fails with network timeout errors' do
      before do
        allow(Ams::ProxyService).to receive(:new).with(nil, proxy_url, :GET).and_return(proxy_service_double)
      end

      it 'handles Timeout::Error and returns empty hash' do
        allow(proxy_service_double).to receive(:perform).and_raise(Timeout::Error.new('execution expired'))

        expect(Rails.logger).to receive(:error).with(/Failed to fetch alerts for asset_id #{asset_id}, account_id #{account_id}: Timeout::Error.*execution expired/)
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(Timeout::Error), custom_params: { asset_id: asset_id, account_id: account_id, message: 'Alerts API error' })

        result = service.call
        expect { result }.not_to raise_error
        expect(result).to eq({})
      end

      it 'handles Errno::ECONNRESET (connection reset) and returns empty hash' do
        allow(proxy_service_double).to receive(:perform).and_raise(Errno::ECONNRESET.new('Connection reset by peer'))

        expect(Rails.logger).to receive(:error).with(/Failed to fetch alerts for asset_id #{asset_id}, account_id #{account_id}: Errno::ECONNRESET.*Connection reset by peer/)
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(Errno::ECONNRESET), custom_params: { asset_id: asset_id, account_id: account_id, message: 'Alerts API error' })

        result = service.call
        expect { result }.not_to raise_error
        expect(result).to eq({})
      end

      it 'handles Errno::ETIMEDOUT (network timeout) and returns empty hash' do
        allow(proxy_service_double).to receive(:perform).and_raise(Errno::ETIMEDOUT.new('Connection timed out'))

        expect(Rails.logger).to receive(:error).with(/Failed to fetch alerts for asset_id #{asset_id}, account_id #{account_id}: Errno::ETIMEDOUT.*timed out/)
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(Errno::ETIMEDOUT), custom_params: { asset_id: asset_id, account_id: account_id, message: 'Alerts API error' })

        result = service.call
        expect { result }.not_to raise_error
        expect(result).to eq({})
      end

      it 'handles Net::ReadTimeout and returns empty hash' do
        allow(proxy_service_double).to receive(:perform).and_raise(Net::ReadTimeout.new('Net::ReadTimeout'))

        expect(Rails.logger).to receive(:error).with(/Failed to fetch alerts for asset_id #{asset_id}, account_id #{account_id}: Net::ReadTimeout.*ReadTimeout/)
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(Net::ReadTimeout), custom_params: { asset_id: asset_id, account_id: account_id, message: 'Alerts API error' })

        result = service.call
        expect { result }.not_to raise_error
        expect(result).to eq({})
      end
    end

    context 'when the API returns HTTP error responses' do
      before do
        allow(Ams::ProxyService).to receive(:new).with(nil, proxy_url, :GET).and_return(proxy_service_double)
      end

      it 'handles HTTP 500 response and returns empty hash' do
        allow(proxy_service_double).to receive(:perform).and_return(double(code: 500, body: '{"error": "Internal Server Error"}'))

        expect(Rails.logger).to receive(:error).with("Alerts API returned 500 for asset_id #{asset_id}, account_id #{account_id}")

        result = service.call
        expect(result).to eq({})
      end

      it 'handles HTTP 503 response and returns empty hash' do
        allow(proxy_service_double).to receive(:perform).and_return(double(code: 503, body: '{"error": "Service Unavailable"}'))

        expect(Rails.logger).to receive(:error).with("Alerts API returned 503 for asset_id #{asset_id}, account_id #{account_id}")

        result = service.call
        expect(result).to eq({})
      end
    end

    context 'when JSON parsing fails' do
      before do
        allow(Ams::ProxyService).to receive(:new).with(nil, proxy_url, :GET).and_return(proxy_service_double)
      end

      it 'handles JSON parsing error and returns empty hash' do
        allow(proxy_service_double).to receive(:perform).and_return(double(code: 200, body: 'invalid json response'))

        expect(Rails.logger).to receive(:error).with(/Failed to fetch alerts for asset_id #{asset_id}, account_id #{account_id}: JSON::ParserError.*/)
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(JSON::ParserError), custom_params: { asset_id: asset_id, account_id: account_id, message: 'Alerts API error' })

        result = service.call
        expect { result }.not_to raise_error
        expect(result).to eq({})
      end
    end

    context 'when unexpected errors occur' do
      before do
        allow(Ams::ProxyService).to receive(:new).with(nil, proxy_url, :GET).and_return(proxy_service_double)
      end

      it 'handles any unexpected error and returns empty hash' do
        allow(proxy_service_double).to receive(:perform).and_raise(StandardError.new('Something went wrong'))

        expect(Rails.logger).to receive(:error).with(/Failed to fetch alerts for asset_id #{asset_id}, account_id #{account_id}: StandardError.*Something went wrong/)
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(StandardError), custom_params: { asset_id: asset_id, account_id: account_id, message: 'Alerts API error' })

        result = service.call
        expect { result }.not_to raise_error
        expect(result).to eq({})
      end
    end
  end
end
