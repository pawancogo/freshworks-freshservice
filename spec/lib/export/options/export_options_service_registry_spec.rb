# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Export::Options::ExportOptionsServiceRegistry do
  describe 'export options service registry' do
    [
      [:ticket, Ticket::TicketDataExport::TicketExportOptionsService],
      [:agent, Export::Options::Agent::Service],
      [:contact, Export::Options::Requester::Service]
    ].each do |item|
      it "registers service for #{item[0]}" do
        described_class.register(item[0], item[1])
        service = described_class.fetch_service(item[0])
        expect(service).to eq(item[1])
      end
    end

    it 'registers base service' do
      service = described_class.fetch_service(:test_source)
      expect(service).to eq(Export::Options::ExportOptionsService)
    end
  end
end
