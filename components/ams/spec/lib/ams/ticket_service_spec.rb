# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::TicketService do
  include TicketHelper
  include DateTimeFormatter

  let(:alert_show) do
    alert_show_data
  end

  let(:workspace) { Account.current.workspaces.primary_workspace }

  before do
    User.first.make_current
  end

  describe '#alert_count' do
    it 'returns number of alerts for ticket id' do
      ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
      allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(alert_index_data)
      described_class.new(incident_id: ticket.id).alert_count.should be_eql 1
    end
  end

  describe '#primary_alert' do
    it 'returns primary_alert object for ticket id' do
      ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
      primary_alert = JSON.parse(alert_show['body'])['alert']
      allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(alert_show)
      alert = described_class.new(incident_id: ticket.id).primary_alert
      alert_attributes_for_wf.each do |field|
        next if %w(acknowledged_by).include? field

        expect(alert.send(field)).to be_eql(primary_alert[field])
      end
    end

    it 'logs a message for RestClient::NotFound' do
      allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_raise(RestClient::NotFound)
      alert = described_class.new(incident_id: Faker::Number.number(digits: 4)).primary_alert
      alert_attributes_for_wf.each do |field|
        field = 'acknowledged_by_id' if field == 'acknowledged_by'
        expect(alert.send(field)).to be_eql(nil)
      end
    end

    it 'logs retries and returns Alert.instance when 404 occurs' do
      retry_count = 2
      retry_interval = 1 # second
      obj = described_class.new(incident_id: Faker::Number.number(digits: 4))
      allow(obj).to receive(:sleep) # Stub sleep to avoid actual sleep during tests
      allow(Ams::ProxyService).to receive(:new).and_raise(RestClient::NotFound)
      expect(Rails.logger).to receive(:info).at_least(retry_count).times
      alert = obj.primary_alert(retry_count, retry_interval)
      alert_attributes_for_wf.each do |field|
        field = 'acknowledged_by_id' if field == 'acknowledged_by'
        expect(alert.send(field)).to be_eql(nil)
      end
    end

    it 'returns nil for each field when the ticket does not have alert' do
      ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
      allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_raise(RestClient::Exception)
      alert = described_class.new(incident_id: ticket.id).primary_alert
      alert_attributes_for_wf.each do |field|
        field = 'acknowledged_by_id' if field == 'acknowledged_by'
        expect(alert.send(field)).to be_eql(nil)
      end
    end
  end
end
