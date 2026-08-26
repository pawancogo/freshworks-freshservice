# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Billing::Service::ItimService do
  let(:mru_details_endpoint) { Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:mru_details] }
  let(:mock_api_client) { instance_double(Itam::Utils::ApiClientService) }

  before do
    @account = Account.first
    @account.make_current
    allow(Itam::Utils::ApiClientService).to receive(:new).and_return(mock_api_client)
  end

  describe 'fetch_itim_usage_details TC-61804408' do
    context 'when the external API call succeeds TC-61804409' do
      let(:api_response) do
        {
          'free_itim_provided' => 100,
          'total_itim_consumed' => 1.0,
          'total_itim_count_including_free_and_paid' => 120,
          'itim_packs_required' => 0,
          'plan_name' => 'enterprise'
        }
      end

      it 'calls the API with the mru_details endpoint TC-61804422' do
        expect(mock_api_client).to receive(:get).with({}, mru_details_endpoint).and_return(api_response)

        described_class.fetch_itim_usage_details
      end

      it 'returns the response with indifferent access TC-61804410' do
        allow(mock_api_client).to receive(:get).with({}, mru_details_endpoint).and_return(api_response)

        result = described_class.fetch_itim_usage_details

        expect(result).to be_a(ActiveSupport::HashWithIndifferentAccess)
        expect(result['free_itim_provided']).to eq(100)
        expect(result[:free_itim_provided]).to eq(100)
        expect(result['total_itim_consumed']).to eq(1.0)
        expect(result['total_itim_count_including_free_and_paid']).to eq(120)
        expect(result['itim_packs_required']).to eq(0)
        expect(result['plan_name']).to eq('enterprise')
      end
    end

    context 'when the external API call raises an exception' do
      let(:error_response) { double('response') }
      let(:exception) do
        ex = StandardError.new('API request failed')
        allow(ex).to receive(:response).and_return(error_response)
        ex
      end

      it 're-raises the exception response' do
        allow(mock_api_client).to receive(:get).with({}, mru_details_endpoint).and_raise(exception)

        expect { described_class.fetch_itim_usage_details }.to raise_error do |e|
          expect(e.message).to eq('exception class/object expected')
        end
      end
    end
  end
end
