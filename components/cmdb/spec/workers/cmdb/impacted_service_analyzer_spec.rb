# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Cmdb::Requests::ImpactedServiceAnalyzer do
  include TicketHelper
  include Cmdb::CmdbTestHelper

  let(:ticket) { create_ticket }
  let(:item) { @account.config_items.first || create_config_item }
  let(:alert_id) { Faker::Number.number(digits: 8) }

  it { is_expected.to be_processed_in :cmdb_impacted_service_analyser }

  it 'should enqueue job in heavyjob_high' do
    current_size = Sidekiq::Queues.jobs_by_queue['heavyjob_high'].count
    SidekiqWorker.enqueue(described_class, { requestable_id: Faker::Number.number(digits: 2) })
    expect(Sidekiq::Queues.jobs_by_queue['heavyjob_high'].count).to be(current_size + 1)
  end

  context 'with valid arguments' do
    it 'should call asset association service on create' do
      expect(Cmdb::Requests::Analyzer::ImpactedServicesAssociationService).to receive(:call).with(requestable_id: ticket.id, requestable_type:ticket.class.to_s, item_id: item.id, event_information: { id: alert_id })
      described_class.new.perform({requestable_id: ticket.id, requestable_type: ticket.class.to_s, item_id: item.id, alert_event_info: { id: alert_id },  transaction_type: 'create'})
    end

    it 'should call asset dissociation service on destroy' do
      expect(Cmdb::Requests::Analyzer::ImpactedServicesReanalyzerService).to receive(:call).with(requestable_id: ticket.id, requestable_type:ticket.class.to_s, event_information: { id: alert_id})
      described_class.new.perform({requestable_id: ticket.id, requestable_type: ticket.class.to_s, item_id: item.id, alert_event_info: { id: alert_id},  transaction_type: 'destroy'})
    end
  end

  context 'with invalid arguments supplied' do
    it 'should not call asset association/dissociation service' do
      expect(Cmdb::Requests::Analyzer::ImpactedServicesAssociationService).not_to receive(:call)
      expect(Cmdb::Requests::Analyzer::ImpactedServicesReanalyzerService).not_to receive(:call)
      described_class.new.perform({requestable_id: ticket.id })
    end
  end
end
