# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Itam::BusinessService::ServiceHealthStatusUpdaterWorker, type: :worker do
  include Itam::AssociatedCisTestHelper
  include TicketHelper

  before_all do
    @account.enable_itam_powered_from_device42!
  end

  after(:all) do
    @account.clear_itam_powered_from_device42!
  end

  let(:ticket) { create_ticket }
  let(:user) { add_test_agent(@account) }
  let(:service_double) { instance_double(Itam::Utils::ApiClientService) }
  let(:impacted_service_id) { 10 }
  let(:impacted_service_type) { Itam::Cmdb::Request::ITEM_TYPE[:business_services] }
  let(:added_by) { Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser] }
  let(:route) { Itam::AuthGateway::Device42Core::Constants::ENDPOINTS.fetch(:business_services) }

  context 'worker updates health status of the impacted services' do
    before do
      @account.enable_itam_powered_from_device42!
      health_status_update_mock = stub_update_business_service_channel_api
      allow(service_double).to receive(:post).and_return(health_status_update_mock)
      @account.device42_cmdb_requests.create(item_id: impacted_service_id, requestable_type: 'Helpdesk::Ticket', requestable_id: ticket.id, item_type: impacted_service_type, added_by: added_by)
      allow(Itam::Utils::ApiClientService).to receive(:new).and_return(service_double)
    end

    it 'pushes operational health status for impacted business service to itam when there are no open incidents for the service in past 90 days' do
      operational_status = Itam::Constants::BUSINESS_SERVICE_HEALTH_STATUSES[:operational]
      expected_payload_value = {id: impacted_service_id, health_status: operational_status}
      expected_body = URI.encode_www_form(expected_payload_value)

      # operational health status is set since priority of ticket is not high/urgent
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Itam::BusinessService::ServiceHealthStatusUpdaterWorker, { item_id: impacted_service_id }) }
      expect(service_double).to have_received(:post).with(
        expected_body,
        route,
        { 'Content-Type' => Itam::AuthGateway::Device42Core::Constants::CONTENT_TYPES[:form] }
      )
    end

    it 'pushes health status for multiple impacted business services to itam' do
      expected_service_ids = (1..5).to_a
      operational_status = Itam::Constants::BUSINESS_SERVICE_HEALTH_STATUSES[:operational]
      form_headers = { 'Content-Type' => Itam::AuthGateway::Device42Core::Constants::CONTENT_TYPES[:form] }

      # operational health status is set since priority of ticket is not high/urgent
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Itam::BusinessService::ServiceHealthStatusUpdaterWorker, { item_ids: expected_service_ids }) }

      expect(service_double).to have_received(:post).exactly(5).times
      expected_service_ids.each do |service_id|
        expected_payload_value = {id: service_id, health_status: operational_status}
        expected_body = URI.encode_www_form(expected_payload_value)
        expect(service_double).to have_received(:post).with(expected_body, route, form_headers)
      end
    end
  end

  context 'when do CI IDs are passed' do
    it 'does not process anything' do
      allow(described_class).to receive(:call)
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(Itam::BusinessService::ServiceHealthStatusUpdaterWorker, {}) }
      expect(described_class).not_to have_received(:call)
    end
  end
end
