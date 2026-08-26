# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itam::Services::Cmdb::BaseWriter, type: :service do
  let(:api_client_double) { instance_double(Itam::Utils::ApiClientService) }
  let(:writer) { described_class.new }

  before do
    allow(Itam::Utils::ApiClientService).to receive(:new).and_return(api_client_double)
  end

  describe '#put' do
    it 'raises ArgumentError when id is blank (validate_id!)' do
      expect { writer.put(nil, 'body', '/endpoint') }.to raise_error(ArgumentError, /id cannot be blank/)
      expect { writer.put('', 'body', '/endpoint') }.to raise_error(ArgumentError, /id cannot be blank/)
    end

    it 'calls api_client.put with id, body, endpoint, and headers when id is present' do
      allow(api_client_double).to receive(:put).and_return({})

      writer.put(123, 'body', '/api/channel/itam/devices', { 'Content-Type' => 'application/x-www-form-urlencoded' })

      expect(api_client_double).to have_received(:put).with(123, 'body', '/api/channel/itam/devices', { 'Content-Type' => 'application/x-www-form-urlencoded' })
    end
  end
end
