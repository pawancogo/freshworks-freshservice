# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::Tfs::Predict, type: :unit do
  let(:cmdb_requests) { double(exists?: false) }
  let(:account) do
    instance_double(
      Account,
      id: 831_280_789,
      features_included?: false,
      priority_matrix: nil
    )
  end
  let(:ticket) do
    instance_double(
      Helpdesk::Ticket,
      id: 98_765,
      display_id: 42,
      subject: 'Laptop not booting',
      description: 'My laptop shows a black screen after pressing power button',
      source_name: 'Email',
      cmdb_requests: cmdb_requests
    )
  end
  let(:service_client) { instance_double(ServiceHelpers::ServiceClient) }
  let(:parser) { instance_double(Freddy::Tfs::PredictionParser) }
  let(:v2_url) { "#{MlServiceConfig[:ml_tfs][:predict_api_v2_base]}/#{ticket.id}/field-suggestions" }

  let(:raw_predictions) do
    [
      { 'name' => 'group', 'value' => '8994703621' },
      { 'name' => 'priority', 'value' => 'High' },
      { 'name' => 'urgency', 'value' => 'High' },
      { 'name' => 'impact', 'value' => 'High' },
      { 'name' => 'category', 'value' => 'Hardware' },
      { 'name' => 'sub_category', 'value' => 'Computer' },
      { 'name' => 'item_category', 'value' => 'Laptop' }
    ]
  end

  let(:parsed_predictions) do
    {
      'group_id' => '8994703621', 'priority' => '2', 'urgency' => '2', 'impact' => '2',
      'category' => 'Hardware', 'sub_category' => 'Computer', 'item_category' => 'Laptop'
    }
  end

  let(:ok_response) do
    instance_double(RestClient::Response, code: 200, body: { 'predictions' => raw_predictions }.to_json)
  end

  subject(:predict) { described_class.new(ticket: ticket, account: account) }

  before do
    allow(ServiceHelpers::ServiceClient).to receive(:new).and_return(service_client)
    allow(Freddy::Tfs::PredictionParser).to receive(:new).and_return(parser)
  end

  def expect_v2_client_call
    ml = MlServiceConfig[:ml_tfs]
    expect(ServiceHelpers::ServiceClient).to have_received(:new).with(
      hash_including(
        'Content-Type' => ml[:content_type],
        'account-id' => account.id.to_s,
        'product' => Freddy::CopilotConstants::FRESHSERVICE,
        'authorization' => start_with('Bearer ')
      ),
      satisfy do |raw|
        d = JSON.parse(raw)
        d.values_at('subject', 'description', 'display_id', 'source') == [
          'Laptop not booting',
          'My laptop shows a black screen after pressing power button',
          '42',
          'Email'
        ]
      end,
      :post,
      v2_url,
      :ml_tfs
    )
  end

  describe '#call' do
    it 'calls prediction parser and returns parsed fields' do
      allow(service_client).to receive(:make_request).and_return(ok_response)
      allow(parser).to receive(:call).and_return(parsed_predictions)

      expect(predict.call).to eq(parsed_predictions)

      expect(Freddy::Tfs::PredictionParser).to have_received(:new).with(
        ticket: ticket,
        predictions: raw_predictions,
        account: account
      )

      expect(parser).to have_received(:call)

      expect_v2_client_call
    end

    it 'returns {} when the request raises' do
      err = instance_double(RestClient::Response, code: 404, body: '{}')
      allow(service_client).to receive(:make_request).and_raise(RestClient::ExceptionWithResponse.new(err))
      expect(predict.call).to eq({})
    end

    it 'returns {} when the response body is not JSON' do
      allow(service_client).to receive(:make_request).and_return(
        instance_double(RestClient::Response, code: 200, body: 'x')
      )
      expect(predict.call).to eq({})
    end

    it 'passes empty predictions array to parser when predictions are blank' do
      allow(service_client).to receive(:make_request).and_return(
        instance_double(RestClient::Response, code: 200, body: '{}')
      )

      allow(parser).to receive(:call).and_return({})

      predict.call

      expect(Freddy::Tfs::PredictionParser).to have_received(:new).with(
        ticket: ticket,
        predictions: [],
        account: account
      )
    end

    it 'uses Account.current when account is omitted' do
      allow(Account).to receive(:current).and_return(account)
      allow(service_client).to receive(:make_request).and_return(ok_response)
      allow(parser).to receive(:call).and_return(parsed_predictions)

      expect(described_class.new(ticket: ticket).call).to eq(parsed_predictions)
    end

    it 'invokes PredictionParser with extracted predictions' do
      allow(service_client).to receive(:make_request).and_return(ok_response)

      expect(Freddy::Tfs::PredictionParser).to receive(:new).with(
        ticket: ticket,
        predictions: raw_predictions,
        account: account
      ).and_call_original

      predict.call
    end
  end

  describe '#extract_predictions' do
    it 'reads predictions from a Hash response' do
      hash_response = { 'predictions' => raw_predictions }

      expect(predict.send(:extract_predictions, hash_response)).to eq(raw_predictions)
    end

    it 'parses predictions from a RestClient response body' do
      response = instance_double(RestClient::Response, body: { 'predictions' => raw_predictions }.to_json)

      expect(predict.send(:extract_predictions, response)).to eq(raw_predictions)
    end
  end
end
