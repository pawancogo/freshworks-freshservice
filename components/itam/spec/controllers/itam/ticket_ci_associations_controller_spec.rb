# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative '../shared_examples/ci_associations_shared_examples'
require(Rails.root.join('components/ticket/spec/helpers/ticket/requested_items_test_helper.rb'))
require(Rails.root.join('components/ticket/spec/helpers/ticket/archival_helper.rb'))

RSpec.describe Itam::TicketCiAssociationsController, type: :controller do
  routes { Itam::Engine.routes }

  include TicketHelper
  include Ticket::RequestedItemsTestHelper
  include Ticket::ArchivalHelper
  include RolesHelper
  include Cmdb::CmdbTestHelper
  include WorkspacesHelper
  include WorkspaceHelper
  include DepartmentsTestHelper
  include JsonPattern
  include Itam::AssociatedCisTestHelper

  def wrap_cname(params)
    { ticket: params }
  end

  before_all do
    @account = Account.fetch_by_id(@account.id)
    @account.make_current
    @account.enable_itam_powered_from_device42!
  end

  after(:all) do
    @account.clear_itam_powered_from_device42!
  end

  before(:each) do
    setup
    stub_private_api
    @account.enable_itam_powered_from_device42!
  end

  let(:ticket) { create_ticket }
  let(:user) { add_test_agent(@account) }

  # Use shared examples for associated_cis and disassociate
  include_examples 'associated_cis action behavior', :ticket, :id
  include_examples 'disassociate action behavior', :ticket, :id
  include_examples 'Block new APIs if the itam_powered_from_device42 flag is disabled', :ticket, :id

  context '#associate' do
    context 'normal association' do
      before do
        response_body = {
          'assets': [ { 'asset_id': 1, 'name': 'Asset 1' }, { 'asset_id': 2, 'name': 'Asset 2' } ]
        }
        stub_list_config_items_channel_api(response_body)
      end

      it 'should throw error when the ci ids are string' do
        put :associate, construct_params({ id: ticket.display_id, type: 'itil_tickets' }, { asset_ids: [Time.now.to_i], device_ids: 'Time.now.to_i'})
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        errors = JSON.parse(response.body)['errors']
        expect(errors).to match_json_expression([bad_request_error_pattern('device_ids', nil, append_msg: 'The value provided is of type String.It should be of type Array', code: :datatype_mismatch)])
      end

      it 'should associate the given cis' do
        put :associate, construct_params({ id: ticket.display_id, type: 'itil_tickets' }, {asset_ids: [1, 2]})
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expected_pairs = [
          [1, 1], [2, 1],   # asset_ids
        ]
        actual_pairs = ticket.cmdb_requests.map { |r| [r.item_id, r.item_type] }
        expect(actual_pairs).to match_array(expected_pairs)
      end

      it 'should render error on associating invalid asset_ids' do
        put :associate, construct_params({ id: ticket.display_id, type: 'itil_tickets' },  {asset_ids: [-1, 2]} )
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_array([hash_including('field' => 'asset_ids', 'message' => 'It should be of type Positive Integer', 'code' => 'invalid_value', 'nested_field' => 'asset_ids.[0]')])
      end

      it 'should deny access for associate action when ticket is a loaner service request' do
        category = create_service_category
        service_item = create_service_item(category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner])
        sr_display_id, _requested_item_id = create_loaned_sr(service_item.id, (Time.zone.now.beginning_of_day + 1.day).to_s,  (Time.zone.now.beginning_of_day + 3.days).to_s)
        ticket = get_ticket(sr_display_id)
        put :associate, construct_params({ id: ticket.display_id, type: 'itil_tickets' }, { asset_ids: [1] })
        expect(response).to have_http_status(403)
      end
    end

    context 'cascade highest impact from CI to ticket' do
      before do
        stub_request(:get, "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}")
        .with(query: hash_including({ 'page' => '1', 'per_page' => '1000' }))
        .to_return(
          status: 200,
          body: { 'assets': [
            { 'asset_id': 1, 'name': 'asset 1', 'impact': Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_KEY[3] },
            { 'asset_id': 2, 'name': 'asset 1', 'impact': Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_KEY[2] }
          ], 'resources': [], 'devices': [], 'businessapps': [] }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
      end

      it 'should cascade highest impact from CI to ticket' do
        allow_any_instance_of(Workspace).to receive(:auto_ticket_impact_switch_enabled?).and_return(true)
        ticket.impact = Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low]
        ticket.save
        put :associate, construct_params({ id: ticket.display_id, type: 'itil_tickets' }, {asset_ids: [1, 2]})
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(ticket.reload.impact).to be_eql(Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high])
      end

      it 'should not change the impact when auto_ticket_impact_switch feature is disabled' do
        allow_any_instance_of(Workspace).to receive(:auto_ticket_impact_switch_enabled?).and_return(false)
        ticket.impact = Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low]
        ticket.save
        put :associate, construct_params({ id: ticket.display_id, type: 'itil_tickets' }, {asset_ids: [1, 2]})
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(ticket.reload.impact).to be_eql(Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low])
      end

      it 'should not change the impact when priority_matrix feature is disabled' do
        ticket.impact = Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low]
        ticket.save
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:priority_matrix).and_return(false)
        put :associate, construct_params({ id: ticket.display_id, type: 'itil_tickets' }, {asset_ids: [1, 2]})
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(ticket.reload.impact).to be_eql(Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low])
      end

      it 'should not change the impact for service requests' do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:service_request?).and_return(true)
        ticket.impact = Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low]
        ticket.save
        put :associate, construct_params({ id: ticket.display_id, type: 'itil_tickets' }, {asset_ids: [1, 2]})
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(ticket.reload.impact).to be_eql(Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low])
      end
    end

    context 'impact analyzer' do
      before do
        stub_request(:get, "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}")
          .with(query: hash_including({ 'page' => '1', 'per_page' => '1000' }))
          .to_return(
            status: 200,
            body: { 'assets': [{ 'asset_id': 1, }] }.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
        two_impacts = build_impacts_response([11, 12])
        allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(double('Reader1', list: two_impacts))
        stub_update_business_service_channel_api
      end

      it 'should add all related impacts when a CI is associated' do
        allow(RequestStore).to receive(:read).with('health_status_event_info').and_return({ status: 'healthy' })
        allow(RequestStore).to receive(:read).with(:partner_migration).and_return(false)
        allow_any_instance_of(Itam::Cmdb::Request).to receive(:added_by_impacted_service_analyser?).and_return(true)
        Sidekiq::Testing.inline! { put :associate, construct_params({ id: ticket.display_id, type: 'itil_tickets' }, { asset_ids: [1] }) }
        itam_requests = Account.current.device42_cmdb_requests
        expect(response.code.to_i).to be(200)
        expect(itam_requests.size).to be(3)
      end

      it 'should remove all related impacts when CI is dissociated' do
        Sidekiq::Testing.inline! { put :associate, construct_params({ id: ticket.display_id, type: 'itil_tickets' }, { asset_ids: [1] }) }
        itam_user_request = Account.current.device42_cmdb_requests.where('added_by = ? AND item_id=?', Itam::Cmdb::Request::ADDED_BY[:user], 1).first
        Sidekiq::Testing.inline! { itam_user_request.destroy! }
        itam_requests = Account.current.device42_cmdb_requests
        expect(response.code.to_i).to be(200)
        expect(itam_requests.size).to be(0)
      end

      it 'should limit service impacts association at 120' do
        allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(double('Reader1', list: build_impacts_response((1..150).to_a)))
        Sidekiq::Testing.inline! { put :associate, construct_params({ id: ticket.display_id, type: 'itil_tickets' }, { asset_ids: [1] }) }
        itam_requests = Account.current.device42_cmdb_requests
        expect(response.code.to_i).to be(200)
        expect(itam_requests.impacted_itam_services.size).to be(120)
      end

      it 'should gracefully handle and log exceptions details' do
        allow_any_instance_of(Itam::Ticket::ImpactedServicesAnalyzer).to receive(:valid_arguments?).and_raise(StandardError.new('Something went wrong'))
        allow(Rails.logger).to receive(:error)
        Sidekiq::Testing.inline! { put :associate, construct_params({ id: ticket.display_id, type: 'itil_tickets' }, { asset_ids: [1] }) }
        expect(Rails.logger).to have_received(:error).with(/exception occurred during impact analysis/)
      end

      it 'returns early when requestable_id is missing' do
        worker = Itam::Ticket::ImpactedServicesAnalyzer.new
        expect(worker).not_to receive(:set_system_user)
        worker.perform(requestable_type: 'Ticket')
      end

    end

    describe '#valid_arguments?' do
      let(:worker) { Itam::Ticket::ImpactedServicesAnalyzer.new }

      it 'returns true when both keys are present' do
        expect(worker.send(:valid_arguments?, { requestable_id: 1, requestable_type: 'Ticket' })).to be true
      end

      it 'returns false when requestable_id is missing' do
        expect(worker).not_to receive(:process_impacts)
        expect(worker.send(:valid_arguments?, { requestable_type: 'Ticket' })).to be false
      end

      it 'returns false when requestable_type is missing' do
        expect(worker.send(:valid_arguments?, { requestable_id: 1 })).to be false
      end

      it 'returns false when both are missing' do
        expect(worker.send(:valid_arguments?, {})).to be false
      end
    end
  end

  context '#associated_cis for Loaner Service requests' do
    before_all do
      @category = create_service_category
      create_service_item(@category.id)
      # Common setup for associated_cis method
      @ticket = get_ticket(create_service_request)
      requested_item = @ticket.requested_catalog_items.first
      initialize_association_variables
      # Create some associations for the ticket with different types
      create_itam_cmdb_requests([:devices], requested_item, count: 1)
      # Generate response body with associated CIs
      @response_body = generate_response(requested_item.cmdb_requests)
    end

    before(:each) do
      stub_list_config_items_channel_api(@response_body)
    end

    it 'should return associated CIs when a Service Request is raised to loan the devices' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:loaner_service_request?).and_return(true)
      get :associated_cis, construct_params({ id: @ticket.display_id, type: 'itil_tickets', association_type: 'cis' })
      response_body = JSON.parse(response.body)
      expect(Itam::Constants::ASSOCIATED_CONFIG_ITEM_TYPES[:cis].map { |type| type.to_s.singularize.humanize }).to include(response_body['data'].first['category'])
      expect(response_body['meta']['total_count']).to eq(1)
      expect(response_body['meta']['per_page']).to eq(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page])
      expect(response_body['meta']['total_pages']).to eq(1)
    end
  end

  context '#find_replacement' do
    before_all do
      @category = create_service_category
      create_service_item(@category.id)
      @loaner_ticket = get_ticket(create_service_request)
    end

    context 'when ticket is a loaner service request' do
      before do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:loaner_service_request?).and_return(true)
        @location = create_location(name: 'Location A')
        @devices = [
          { device_id: 101, name: 'Device A', location_id: @location.id },
          { device_id: 102, name: 'Device B', location_id: @location.id }
        ]
        @devices_with_location_name = @devices.each { |device| device[:location_name] = @location.name }
        @response_body = { devices: @devices, meta: { total_count: 2 } }.stringify_keys
      end

      it 'returns 200 with devices and meta when replacement devices are found' do
        stub_d42_channel_get_apis(response: @response_body, endpoint: :devices)
        get :find_replacement, construct_params({ id: @loaner_ticket.display_id, type: 'itil_tickets', per_page: 10 })

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['devices']).to eq(@devices_with_location_name.as_json)
        expect(body['meta']).to include('total_count' => 2, 'per_page' => 10)
        expect(body['meta']).to have_key('total_pages')
      end

      it 'returns 200 with empty devices when no replacement devices are found' do
        retriever_double = instance_double(Itam::FindReplacementDataRetriever, call: [], meta: {})
        allow(Itam::FindReplacementDataRetriever).to receive(:new).and_return(retriever_double)

        get :find_replacement, construct_params({ id: @loaner_ticket.display_id, type: 'itil_tickets' })

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['devices']).to eq([])
        expect(body['meta']).to be_nil
      end

      it 'should return only available devices' do
        requested_item = @loaner_ticket.requested_catalog_items.first
        from_date = 1.hour.from_now.end_of_hour.ceil
        to_date = from_date + 30.minutes
        requested_item.update(from_date: from_date, to_date: to_date)
        reserved_device_id = @devices.first[:device_id]
        requested_item.cmdb_requests.create(
          item_id: reserved_device_id,
          item_type: Itam::Cmdb::Request.cmdb_request_devices_item_type,
          from_date: from_date,
          to_date: to_date
        )
        stub_d42_channel_get_apis(response: @response_body, endpoint: :devices)
        get :find_replacement, construct_params({ id: @loaner_ticket.display_id, per_page: 10, type: 'itil_tickets' })

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expected_devices = @devices_with_location_name.dup.reject { |device| device[:device_id] == reserved_device_id }
        expect(body['devices']).to eq(expected_devices.as_json)
      end

      it 'passes params and catalog context to FindReplacementDataRetriever' do
        retriever_double = instance_double(Itam::FindReplacementDataRetriever, call: [], meta: {})
        allow(Itam::FindReplacementDataRetriever).to receive(:new).and_return(retriever_double)

        get :find_replacement, construct_params({ id: @loaner_ticket.display_id, type: 'itil_tickets', search_term: 'laptop', page: 2, per_page: 25 })

        expect(Itam::FindReplacementDataRetriever).to have_received(:new).with(
          hash_including('search_term' => 'laptop', 'page' => '2', 'per_page' => '25'),
          anything,
          anything
        )
      end
    end

    context 'when ticket is not a loaner service request' do
      before do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:loaner_service_request?).and_return(false)
      end

      it 'returns 400 with invalid_parent_ticket error' do
        get :find_replacement, construct_params({ id: @loaner_ticket.display_id, type: 'itil_tickets' })

        expect(response).to have_http_status(:bad_request)
        match_json(request_error_pattern(:invalid_parent_ticket, id: @loaner_ticket.display_id))
      end
    end

    context 'when itam_powered_from_device42 is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
      end

      it 'returns 404' do
        get :find_replacement, construct_params({ id: @loaner_ticket.display_id, type: 'itil_tickets' })

        expect(response).to have_http_status(:not_found)
        expect(response.body).to be_empty
      end
    end
  end

  # Additional ticket-specific disassociate test for loaner service requests
  context '#disassociate for loaner service requests' do
    let(:ticket_with_associations) { get_ticket(create_service_request) }
    let!(:cmdb_request) do
      item = ticket_with_associations.requested_catalog_items.first
      create_itam_cmdb_requests([:devices], item, count: 1)
      response_body = generate_response(item.cmdb_requests)
      stub_list_config_items_channel_api(response_body)
      item.cmdb_requests.first
    end

    it 'should disassociate CI from loaner service request' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:loaner_service_request?).and_return(true)
      delete :disassociate, construct_params({ id: ticket_with_associations.display_id, type: 'itil_tickets', itam_cmdb_request_id: cmdb_request.id })
      expect(response).to have_http_status(204)
      expect(Itam::Cmdb::Request.find_by(id: cmdb_request.id)).to be_nil
    end
  end

  context 'Archived Tickets' do
    before(:each) do
      @archived_ticket = create_ticket(status: Ticket::TicketField::TicketStatus::CLOSED)
      initialize_association_variables
      create_itam_cmdb_requests(Itam::Cmdb::Request::ITEM_TYPE.keys, @archived_ticket, count: 4)
      @response_body = generate_response(@archived_ticket.cmdb_requests, user_ids: [@user.id], department_ids: [@department.id], location_ids: [@location.id])
      initialize_count_variables(@archived_ticket)
      stub_list_config_items_channel_api(@response_body)
      setup_archived_ticket_mocking(@archived_ticket)
    end

    context '#associated_cis for archived tickets' do
      it 'should return associated CIs for archived ticket with default pagination' do
        get :associated_cis, construct_params({ id: @archived_ticket.display_id, type: 'itil_tickets', association_type: 'cis' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_body = JSON.parse(response.body)
        expect(response_body['meta']['total_count']).to eq(@cis_total_count)
        expect(response_body['meta']['per_page']).to eq(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page])
        expect(response_body['meta']['total_pages']).to eq(@cis_total_pages)
      end

      it 'should return associated CIs for archived ticket with pagination parameters' do
        page = 1
        per_page = 10
        get :associated_cis, construct_params({ id: @archived_ticket.display_id, type: 'itil_tickets', association_type: 'cis', page: page, per_page: per_page })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_body = JSON.parse(response.body)
        expect(response_body['meta']['total_count']).to eq(@cis_total_count)
        expect(response_body['meta']['per_page']).to eq(per_page)
        expect(response_body['meta']['total_pages']).to eq((@cis_total_count.to_f / per_page.to_f).ceil)
      end

      it 'should return associated Services for archived ticket' do
        get :associated_cis, construct_params({ id: @archived_ticket.display_id, type: 'itil_tickets', association_type: 'services' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_body = JSON.parse(response.body)
        expect(Itam::Constants::ASSOCIATED_CONFIG_ITEM_TYPES[:services].map { |type| type.to_s.singularize.humanize }).to include(response_body['data'].first['category'])
        expect(response_body['data'].first['item_user_name']).to eq(@user.name)
        expect(response_body['data'].first['item_department_name']).to eq(@department.name)
        expect(response_body['data'].first['item_location_name']).to eq(@location.name)
      end

      it 'should handle error cases for archived ticket with invalid parameters' do
        get :associated_cis, construct_params({ id: @archived_ticket.display_id, type: 'itil_tickets', association_type: 'invalid' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        match_json([bad_request_error_pattern('association_type', :not_included, list: Itam::Constants::ASSOCIATED_CONFIG_ITEM_TYPES.keys.join(','), code: :invalid_value)])
      end
    end

    context '#associate for archived tickets' do
      before do
        response_body = {
          'assets': [ { 'asset_id': 1, 'name': 'Asset 1' }, { 'asset_id': 2, 'name': 'Asset 2' } ]
        }
        stub_list_config_items_channel_api(response_body)
      end

      it 'should not allow association for archived tickets' do
        # Since associate is not in load_archive_supported_actions, it should handle archived tickets appropriately
        # The exact behavior depends on the base controller's handling of archived entities
        put :associate, construct_params({ id: @archived_ticket.display_id, type: 'itil_tickets' }, { asset_ids: [1, 2] })
        # Based on the controller's behavior, this might return 404, 403, or handle it differently
        # Adjust the expectation based on actual implementation
        expect(response).to have_http_status(403)
        expect(JSON.parse(response.body)['message']).to eql(ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket])
      end
    end

    context '#disassociate for archived tickets' do
      it 'should not allow disassociation for archived tickets' do
        # Since disassociate is not in load_archive_supported_actions, it should handle archived tickets appropriately
        archived_cmdb_request = @archived_ticket.cmdb_requests.first
        delete :disassociate, construct_params({ id: @archived_ticket.display_id, type: 'itil_tickets', itam_cmdb_request_id: archived_cmdb_request.id })
        # Based on the controller's behavior, this might return 404, 403, or handle it differently
        # Adjust the expectation based on actual implementation
        expect(response).to have_http_status(403)
        expect(JSON.parse(response.body)['message']).to eql(ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket])
      end
    end
  end

  context 'updates health status for impacted service' do
    let(:service_double) { instance_double(Itam::Utils::ApiClientService) }
    let(:impacted_service_id) { 10 }
    let(:route) { Itam::AuthGateway::Device42Core::Constants::ENDPOINTS.fetch(:business_services) }

    before do
      response_body = { 'assets': [ { 'asset_id': 1, 'name': 'Asset 1' }] }
      stub_list_config_items_channel_api(response_body)
      stub_impacts_response([impacted_service_id])
      allow(Itam::Utils::ApiClientService).to receive(:new).and_return(service_double)
      health_status_update_mock = stub_update_business_service_channel_api
      allow(service_double).to receive(:post).and_return(health_status_update_mock)
      allow(service_double).to receive(:get).and_return(response_body)
    end

    it 'updates the impacted service health status to operational when no qualifying open major incident exists for the given CI' do
      operational_status = Itam::Constants::BUSINESS_SERVICE_HEALTH_STATUSES[:operational]
      expected_payload_value = {id: impacted_service_id, health_status: operational_status}
      expected_body = URI.encode_www_form(expected_payload_value)

      Sidekiq::Testing.inline! { put :associate, construct_params({ id: ticket.display_id }, { asset_ids: [1] }) }
      expect(service_double).to have_received(:post).with(
        expected_body,
        route,
        { 'Content-Type' => Itam::AuthGateway::Device42Core::Constants::CONTENT_TYPES[:form] }
      )
    end

    it 'updates the impacted service health status to needs_attention when a recent high-priority incident exists for the given CI' do
      allow_any_instance_of(User).to receive(:reload) { |instance| instance }
      allow(Account).to receive(:current).and_return(@account)

      # Keep original behavior for everything else
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:major_incident).and_return(false)
      allow(Account.current.tickets).to receive_message_chain(
        :with_impacted_itam_services,
        :incidents,
        :created_in,
        :open_visible_tickets,
        :high_or_urgent_priority,
        :exists?).and_return(true)

      needs_attention_status = Itam::Constants::BUSINESS_SERVICE_HEALTH_STATUSES[:needs_attention]
      expected_payload_value = {id: impacted_service_id, health_status: needs_attention_status }
      expected_body = URI.encode_www_form(expected_payload_value)

      Sidekiq::Testing.inline! { put :associate, construct_params({ id: ticket.display_id }, { asset_ids: [2] }) }
      expect(service_double).to have_received(:post).with(
        expected_body,
        route,
        { 'Content-Type' => Itam::AuthGateway::Device42Core::Constants::CONTENT_TYPES[:form] }
      )
    end

    it 'handles and logs exception details when updating health status' do
      allow(Rails.logger).to receive(:error).and_call_original
      allow(service_double).to receive(:post).and_raise(StandardError.new('Runtime Exception'))
      expect(Rails.logger).to receive(:error).with(/Runtime Exception/)
      Sidekiq::Testing.inline! { put :associate, construct_params({ id: ticket.display_id }, { asset_ids: [2] }) }
    end
  end
end
