# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('components/ticket/spec/helpers/ticket/requested_items_test_helper.rb')

describe Cmdb::Request do
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Catalog::ItemHelper
  include Ticket::RequestedItemsTestHelper
  include Cmdb::RequestSpecHelper

  context 'verify central push for loaner SR' do

    before_all do
      @hardware_ci_type_id = Cmdb::CiType.hardware.id
      @test_product = create_itil_product
      @test_loaner_asset = create_config_item({name: "test_loaner_asset_#{Time.now.to_i}", asset_tag: "ATag-#{Time.now.to_i}", ci_type_id: @hardware_ci_type_id, usage_type: Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key('loaner'), asset_state: Cmdb::CmdbHelper::IN_STOCK, level_field_attributes: {"product_#{@hardware_ci_type_id}" => @test_product.id} })
    end

    before(:each) do
      allow_any_instance_of(Catalog::Item).to receive(:asset_availability).and_return(:true)
      allow_any_instance_of(Catalog::RequestedItem).to receive(:associate_asset).and_return(:true)
      @current_hr = Time.current.beginning_of_hour
      @loaner_service_item = create_service_item(Catalog::Category.find_by(name: 'Hardware Provisioning').id, {item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner], ci_type_id: @hardware_ci_type_id, product_id: @test_product.id })
      @loaner_request_ticket_id, @requested_item_id = create_loaned_sr(@loaner_service_item.id, @current_hr.to_s, (@current_hr + 30.days).to_s)
    end

    it 'should push data to central if asset is associated to loaner SR' do
      Sidekiq::Testing.fake! do
        req_item = Catalog::RequestedItem.find(@requested_item_id)
        service_req_ticket = Helpdesk::Ticket.find_by(display_id: @loaner_request_ticket_id)
        Sidekiq::Worker.clear_all

        cmdb_req = req_item.cmdb_requests.create(item_id: @test_loaner_asset.id, from_date: req_item.from_date, to_date: req_item.to_date)

        expected_asset_central_model_changes = {'tickets' => {'added' => {'id' => service_req_ticket.display_id, 'display_id' => service_req_ticket.display_id, 'subject' => service_req_ticket.subject, 'request_id' => cmdb_req.id, 'requestable_id' => service_req_ticket.id, 'human_display_id' => service_req_ticket.human_display_id , 'item_type' => cmdb_req.item_type}}}
        expected_ticket_central_model_changes = {'assets' => {'added' => [{'id' => @test_loaner_asset.display_id, 'name' => @test_loaner_asset.name}]}}
        assert_central_model_changes(expected_ticket_central_model_changes, expected_asset_central_model_changes)
      end
    end

    it 'should push data to central if asset is dissociated from loaner SR' do
      Sidekiq::Testing.fake! do
        req_item = Catalog::RequestedItem.find(@requested_item_id)
        service_req_ticket = Helpdesk::Ticket.find_by(display_id: @loaner_request_ticket_id)
        req_item.cmdb_requests.create(item_id: @test_loaner_asset.id, from_date: req_item.from_date, to_date: req_item.to_date)
        Sidekiq::Worker.clear_all
        cmdb_req = req_item.cmdb_requests.first

        cmdb_req.destroy

        expected_asset_central_model_changes = {'tickets' => {'removed' => {'id' => service_req_ticket.display_id, 'display_id' => service_req_ticket.display_id, 'subject' => service_req_ticket.subject, 'request_id' => cmdb_req.id, 'requestable_id' => service_req_ticket.id, 'human_display_id' => service_req_ticket.human_display_id , 'item_type' => cmdb_req.item_type}}}
        expected_ticket_central_model_changes = {'assets' => {'removed' => {'id' => @test_loaner_asset.display_id, 'name' => @test_loaner_asset.name, 'display_id' => @test_loaner_asset.display_id, 'request_id' => cmdb_req.id}}}
        assert_central_model_changes(expected_ticket_central_model_changes, expected_asset_central_model_changes)
      end
    end

    it 'should not push data to central if from and to dates alone is changed' do
      Sidekiq::Testing.fake! do
        req_item = Catalog::RequestedItem.find(@requested_item_id)
        req_item.cmdb_requests.create(item_id: @test_loaner_asset.id, from_date: req_item.from_date, to_date: req_item.to_date)
        Sidekiq::Worker.clear_all
        cmdb_req = req_item.cmdb_requests.first

        cmdb_req.update(from_date: (@current_hr + 5.days).to_s , to_date: (@current_hr + 60.days).to_s)

        asset_freshpipe_job = FreshPipe.jobs.select { |x| x['args'][0]['params']['class_name'] == 'Cmdb::ConfigItem' }
        ticket_freshpipe_job = FreshPipe.jobs.select { |x| x['args'][0]['params']['class_name'] == 'Helpdesk::Ticket' }
        expect(asset_freshpipe_job).to be_empty
        expect(ticket_freshpipe_job).to be_empty
      end
    end
  end

  describe 'Automated Propagation of impacted Services' do
    let(:asset) { create_config_item({ci_type_id: @account.ci_types.hardware}) }
    let(:service) { create_config_item_list_without_call_back(1, {ci_type_id: @account.ci_types.services, roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:services], requester_id: @agent.id })[0] }
    let(:ticket) { create_ticket }
    shared_examples 'automated_propagation' do |added_by|
      it "when asset added by #{added_by} is associated to ticket " do
        asset_id = asset.id
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
        allow(Asset::ServiceHealthStatusUpdateWorker).to receive(:enqueue)
        args = { alert_event_info: {}, requestable_id: ticket.id, requestable_type: ticket.class.to_s, item_id: asset_id, transaction_type: :create }
        allow(SidekiqWorker).to receive(:enqueue)
        cmdb_requests_attributes = { 'item_ids' => [asset_id],  'added_by' => Cmdb::Request::ADDED_BY[added_by]}
        ticket.update!(cmdb_requests_attributes: cmdb_requests_attributes)
        if added_by != :impacted_service_analyser
          expect(SidekiqWorker).to have_received(:enqueue).with(Cmdb::Requests::ImpactedServiceAnalyzer, args)
        else
          expect(SidekiqWorker).not_to have_received(:enqueue).with(Cmdb::Requests::ImpactedServiceAnalyzer, args)
        end
      end

      it "when asset added by #{added_by} is dissociated from ticket " do
        asset_id = asset.id
        cmdb_requests_attributes = { 'item_ids' => [asset_id], 'added_by' => Cmdb::Request::ADDED_BY[added_by] }
        ticket.update!(cmdb_requests_attributes: cmdb_requests_attributes)
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
        allow(Asset::ServiceHealthStatusUpdateWorker).to receive(:enqueue)
        args = { alert_event_info: {}, requestable_id: ticket.id, requestable_type: ticket.class.to_s, item_id: asset_id, transaction_type: :destroy }
        if added_by != :impacted_service_analyser
          expect(SidekiqWorker).to receive(:enqueue).with(Cmdb::Requests::ImpactedServiceAnalyzer, args)
        else
          expect(SidekiqWorker).not_to receive(:enqueue).with(Cmdb::Requests::ImpactedServiceAnalyzer, args)
        end
        ticket.cmdb_requests.find_by(item_id: asset_id).destroy!
      end

      it "when service added by #{added_by} is associated to ticket " do
        asset_id = asset.id
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
        allow(Asset::ServiceHealthStatusUpdateWorker).to receive(:enqueue)
        args = { alert_event_info: {}, requestable_id: ticket.id, requestable_type: ticket.class.to_s, item_id: asset_id, transaction_type: :create }
        allow(SidekiqWorker).to receive(:enqueue)
        cmdb_requests_attributes = { 'item_ids' => [asset_id], 'cmdb_request_type' => 'service', 'added_by' => Cmdb::Request::ADDED_BY[added_by] }
        ticket.update!(cmdb_requests_attributes: cmdb_requests_attributes)
        if added_by != :impacted_service_analyser
          expect(SidekiqWorker).to have_received(:enqueue).with(Cmdb::Requests::ImpactedServiceAnalyzer, args)
        else
          expect(SidekiqWorker).not_to have_received(:enqueue).with(Cmdb::Requests::ImpactedServiceAnalyzer, args)
        end
      end

      it "when service added by #{added_by} is dissociated from ticket " do
        asset_id = asset.id
        cmdb_requests_attributes = { 'item_ids' => [asset_id], 'cmdb_request_type' => 'service', 'added_by' => Cmdb::Request::ADDED_BY[added_by] }
        ticket.update!(cmdb_requests_attributes: cmdb_requests_attributes)
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
        allow(Asset::ServiceHealthStatusUpdateWorker).to receive(:enqueue)
        args = { alert_event_info: {}, requestable_id: ticket.id, requestable_type: ticket.class.to_s, item_id: asset_id, transaction_type: :destroy }
        if added_by != :impacted_service_analyser
          expect(SidekiqWorker).to receive(:enqueue).with(Cmdb::Requests::ImpactedServiceAnalyzer, args)
        else
          expect(SidekiqWorker).not_to receive(:enqueue).with(Cmdb::Requests::ImpactedServiceAnalyzer, args)
        end
        ticket.cmdb_impacted_services.find_by(item_id: asset_id).destroy!
      end
    end

    context 'when automated propagation triggerred' do
      include_examples 'automated_propagation', :impacted_service_analyser
      include_examples 'automated_propagation', :user
      include_examples 'automated_propagation', :system_alerts
    end

    it "when asset added by system_alerts is associated to ticket enqueue ServiceHealthStatusUpdateWorker with event info" do
      alert_info = {
        id: Faker::Number.number(digits: 8),
        subject: Faker::Lorem.word,
        hostname: Faker::Lorem.word
      }
      @account.features.service_awareness.create
      expected_event_info = { alert_info: alert_info, ticket_info: { id: ticket.id, action: :update } }
      allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
      allow(RequestStore).to receive(:read).with('health_status_event_info').and_return(alert_info)
      allow(RequestStore).to receive(:read).with(:channel_api).and_return(false)
      allow(RequestStore).to receive(:read).with(:partner_migration).and_return(false)
      expect(Asset::ServiceHealthStatusUpdateWorker).to receive(:enqueue).with({ item_id: service.id, event_info: expected_event_info})
      ticket.cmdb_impacted_services.create!(item_id: service.id, added_by: Cmdb::Request::ADDED_BY[:alert_management])
      @account.features.service_awareness.destroy
    end
  end

  context 'verify central push for post incident report' do
    before do
      @account.clear_account_features_cache
      unless @account.features.major_incident?
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
        end
      end
      allow(CloudAdapter::Storage).to receive(:store)
      allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World</p>' }.to_json)
      allow(CloudAdapter::Storage).to receive(:delete)
    end

    let(:asset) { create_config_item({ci_type_id: @account.ci_types.hardware}) }
    let(:service) { create_config_item_list_without_call_back(1, {ci_type_id: @account.ci_types.services, roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:services], requester_id: @agent.id })[0] }
    let(:ticket) do
      Current::MajorIncident.mim_event!
      create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
    end
    let!(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id) }

    it 'should push pir to central if impacted services is added to ticket' do
      expect_any_instance_of(Helpdesk::PostIncidentReport).to receive(:push_to_central_v2).once
      ticket.cmdb_impacted_services.create!(item_id: service.id, added_by: Cmdb::Request::ADDED_BY[:user])
    end

    it 'should push pir to central if impacted services is removed from ticket' do
      asset_id = asset.id
      cmdb_requests_attributes = { 'item_ids' => [asset_id], 'cmdb_request_type' => 'service', 'added_by' => Cmdb::Request::ADDED_BY[:user] }
      ticket.update!(cmdb_requests_attributes: cmdb_requests_attributes)
      expect_any_instance_of(Helpdesk::PostIncidentReport).to receive(:push_to_central_v2).once
      ticket.cmdb_impacted_services.find_by(item_id: asset_id).destroy!
    end

    it 'should not push pir to central if impacted services is added to ticket and ticket doesnt have pir' do
      post_incident_report.destroy
      expect_any_instance_of(Helpdesk::PostIncidentReport).not_to receive(:push_to_central_v2)
      ticket.cmdb_impacted_services.create!(item_id: service.id, added_by: Cmdb::Request::ADDED_BY[:user])
    end

    it 'should not push pir to central if ticket is deleted' do
      # this call is expected when service is associated with ticket
      expect_any_instance_of(Helpdesk::PostIncidentReport).to receive(:push_to_central_v2).once
      ticket.cmdb_impacted_services.create!(item_id: service.id, added_by: Cmdb::Request::ADDED_BY[:user])
      expect_any_instance_of(Helpdesk::PostIncidentReport).not_to receive(:push_to_central_v2)
      ticket.destroy
    end
  end
end
