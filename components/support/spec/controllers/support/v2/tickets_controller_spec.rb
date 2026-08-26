# frozen_string_literal: true

require 'spec_helper'

require Rails.root.join('components/cmdb/spec/helpers/cmdb/asset_association_util_spec_helper.rb')
describe ::Support::V2::TicketsController, type: :controller do
  include TicketHelper
  include APIAuthHelper
  include Catalog::ItemHelper
  include SurveysHelper
  include RolesHelper
  include NoteHelper
  include GroupHelper
  include Cmdb::ProductHelper
  include Cmdb::CmdbTestHelper
  include ConfigHelper
  include Itil::ItilModuleHelper
  include Itil::ApprovalHelper
  include Cmdb::AssetAssociationUtilSpecHelper
  include DateTimeFormatter
  include Itil::BoLegoHelper
  include Ticket::TicketFieldsTestHelper
  include WorkspaceHelper
  include(::WorkspacesHelper)
  include DepartmentsTestHelper
  include WorkspaceTicketTypeHelper
  include Itil::ApprovalsMicroserviceHelper
  include AttachmentHelper
  include ControllerTestHelper
  include ClientHelper

  setup :activate_authlogic

  before_all do
    @account.ticket_fields.where(field_type: 'default_workspace').delete_all
    @ticket_keys = %w(approval_status_id associated_assets attachments category cc_emails closed_at
                      cloud_files created_at custom_field custom_field_with_label description_html
                      human_display_id is_merged_ticket item_category notes notes_count
                      requested_catalog_items business_rules requester_avatar requester_id requester_name
                      requester_status_name responder_avatar responder_id responder_name
                      responder_title source_name status status_name status_updated_at sub_category
                      subject ticket_type approver_details current_context d42_inventory_list ticket_sharers requester_email
                      workspace_id is_accessible_without_share is_shared public_url group_id)
    @onboarding_request_keys = @ticket_keys + %w[parent onboarding children_count]
    @new_ticket_field_keys = %w(id parent_id name field_type dom_type description
                                position active required required_for_closure visible_in_portal
                                editable_in_portal required_in_portal levels flexifield_def_entry_id default
                                choices nested_ticket_fields label field_options field_name workspace_id)
    @show_ticket_field_keys = @new_ticket_field_keys + %w(value mini_para_field state) - %w(active)
    @section_keys = %w(id label section_fields parent_ticket_field_id picklist_id)
    @survey_keys = %w(config)
    @closed_survey_keys = %w(config selected)
    @error_keys = ['error']
    @close_ticket_keys = %w(status requester_status_name status_updated_at)
    @notes_keys = %w(id created_at updated_at body_html attachments cc_emails
                     user cloud_files source translated_body_html)
    @requested_catalog_items_keys = %w(cost delivery_time description fields
                                       from_date id is_cost_visible is_delivery_time_visibility is_quantity_visible
                                       item_id loaned location name quantity remarks stage to_date short_description service_request_id attachments cloud_files display_id attachment_mandatory active)
    @approver_details_keys = %w(id user_id member_id account_id approval_status approvable_id approvable_type token deleted remark
                                last_reminded_at created_at updated_at triggered_at delegatee_id level_id approval_type service_id)
    @create_ticket_keys = %w[id subject human_display_id workspace_id]
    @new_ticket_keys = %w[ticket_fields sections ci_fields current_user]
    @business_rules_key = %w[business_rules user systemData workspace]
    @association_keys = %w[id human_display_id subject requester_status_name]
  end

  before(:each) do
    allow_any_instance_of(::Account).to receive(:support_v2?).and_return(true)
  end

  before do
    @user = create_dummy_customer
    @user.make_current
  end

  let(:user) { add_new_user(@account) }

  let(:survey_trigger) { FactoryBot.create(:csat_survey_trigger) }

  def stub_v2
    allow_any_instance_of(::Account).to receive(:support_v2_enabled?).and_return(true)
  end

  describe '#support_v2 feature check' do
    context 'when account does not have support_v2 feature' do
      context 'when request format is html' do
        it 'responds with forbidden' do
          @account.reload.disable_support_v2
          ticket = create_ticket
          log_in(@user)
          get :show, params: { id: ticket.display_id }, format: :html
          expect(response).to have_http_status(:forbidden)
        end
      end
    end
  end

  describe '#server error' do
    context 'when server error occurs' do
      it 'responds with internal_server_error' do
        allow_any_instance_of(Support::Tickets::ShowService).to receive(:call).and_raise(StandardError)
        ticket = create_ticket
        log_in(ticket.requester)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:internal_server_error)
      end
    end
  end

  describe '#global cache empty fix scenario' do
    context 'when global cache is nil' do
      it 'ticket fetch should fetch global fields without setting cache empty' do
        workspace = @account.workspaces.create({ name: 'IT', account_id: @account.id, display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1 })
        map_ticket_field_to_ws(workspace.display_id)
        create_ticket_workspace_default_field
        ticket = create_ticket({ workspace_id: @account.workspaces.primary_workspace&.display_id })
        log_in(ticket.requester)
        ::Account.current.global_workspace_from_cache.clear_ticket_fields_from_cache
        get :show, params: { id: ticket.display_id }, format: :json
        json_response = parse_json(response)
        ::Account.current.global_workspace_from_cache.ticket_fields_from_cache.should_not be_empty
        expect(response).to have_http_status(:ok)
        expect(json_response['ticket'].keys).to match_array(@ticket_keys)
        expect(json_response['ticket_fields'].first.keys).to match_array(@show_ticket_field_keys)
      ensure
        ticket&.destroy
        workspace&.destroy
      end
    end
  end

  context 'when user logged_in with esm_enhancements_enabled' do
    it 'responds with ticket json' do
      workspace = @account.workspaces.create({ name: 'IT', account_id: @account.id, display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1 })
      ::Helpdesk::TicketField.where(account_id: @account.id).each do |field|
        mapping = ::Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: @account.workspaces.primary_workspace&.display_id)
        ::Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: @account.workspaces.primary_workspace&.display_id) unless mapping
      end
      create_ticket_workspace_default_field
      ticket = create_ticket({ workspace_id: @account.workspaces.primary_workspace&.display_id })
      log_in(ticket.requester)
      allow_any_instance_of(::Account).to receive(:global_workspace_from_cache).and_return(@account)
      get :show, params: { id: ticket.display_id }, format: :json
      json_response = parse_json(response)
      expect(response).to have_http_status(:ok)
      expect(json_response['ticket'].keys).to match_array(@ticket_keys)
      expect(json_response['ticket_fields'].first.keys).to match_array(@show_ticket_field_keys)
    ensure
      ticket&.destroy
      workspace&.destroy
    end
  end

  context 'creation of ticket in v2 portal when Device42 powered itam is enabled and association of cis in request body' do
    let(:url) { "#{Itam::ITAM_CONFIG["endpoint"]}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}" }
    let(:now) { (Time.now.to_f * 1000).to_i }
    let(:test_subject) { "New Ticket #{now}" }

    before_all { @account.enable_itam_powered_from_device42! }

    before(:each) do
      log_in(@user)
      stub_request(:get, url)
        .with(query: hash_including('page' => '1', 'per_page' => '1000'))
        .to_return(
          status: 200,
          body: {
            assets: [{ asset_id: 1 }, { asset_id: 2 }],
            businessapps: [{ businessapp_id: 7 }, { businessapp_id: 8 }],
            devices: [{ device_id: 3 }, { device_id: 4 }],
            resources: [{ id: 5 }, { id: 6 }],
          }.to_json,
          headers: { 'Content-Type' => 'application/json' },
        )
    end

    after(:all) { ::Account.current.clear_itam_powered_from_device42! }

    it 'creates ticket in portal v2 and associates CIs if asset_ids, resource_ids, device_ids and businessapp_ids are provided' do
      allow(::Helpdesk::TicketField).to receive(:is_attach_ci_visible?).and_return(true)
      post :create, params: { helpdesk_ticket: { requester_id: 1, subject: test_subject, source: '3', status: '2', priority: '1', group_id: '', responder_id: '', ticket_body_attributes: { description_html: '<p>Testing ticket creation</p>' }, device42_cmdb_requests_attributes: { asset_ids: '1, 2', device_ids: '3, 4', resource_ids: '5, 6', businessapp_ids: '7, 8' } } }, format: :json
      expect(response).to have_http_status(:created)
      actual_pairs = @account.tickets.find_by(subject: test_subject).device42_cmdb_requests.map do |r|
        [r.item_id, r.item_type]
      end
      expect(actual_pairs).to match_array([[1, 1], [2, 1], [3, 3], [4, 3], [5, 4], [6, 4], [7, 2], [8, 2]])
    end

    it 'creates ticket in v2 portal and do not associates CIs if is_attach_ci_visible is not present ' do
      allow(::Helpdesk::TicketField).to receive(:is_attach_ci_visible?).and_return(false)
      post :create, params: { helpdesk_ticket: { requester_id: 1, subject: test_subject, source: '3', status: '2', priority: '1', group_id: '', responder_id: '', ticket_body_attributes: { description_html: '<p>Testing ticket creation</p>' }, device42_cmdb_requests_attributes: { asset_ids: '1, 2' } } }, format: :json
      @account.tickets.find_by(subject: test_subject).device42_cmdb_requests.count.should be_zero
      expect(response).to have_http_status(:created)
    end
  end

  describe 'validate_mandatory_fields' do
    context 'when mandatory_field_validator is valid' do
      it 'creates ticket' do
        ::Account.first.make_current
        User.first.make_current
        log_in(User.current)
        allow(::Support::TicketMandatoryFieldValidator).to receive(:valid?).and_return(true)
        post :create, params: { helpdesk_ticket: {
                        requester_id: 1,
                        subject: 'New Ticket',
                        source: '3',
                        status: '2',
                        priority: '1',
                        group_id: '',
                        responder_id: '',
                        ticket_body_attributes: { description_html: '<p>Testing ticket creation</p>' },
                      } }, format: :json
        expect(response).to have_http_status(:created)
      end
    end
    context 'when mandatory_field_validator returns false' do
      it 'returns unprocessible entity' do
        ::Account.first.make_current
        User.first.make_current
        log_in(User.current)
        allow_any_instance_of(Support::V2::TicketsController).to receive_message_chain(:mandatory_field_validator, :valid?).and_return(false)
        post :create, params: { helpdesk_ticket: {
                        requester_id: 1,
                        subject: 'New Ticket',
                        source: '3',
                        status: '2',
                        priority: '1',
                        group_id: '',
                        responder_id: '',
                        ticket_body_attributes: { description_html: '<p>Testing ticket creation</p>' },
                      } }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  context 'Ticket custom object lookup fields' do
    before do
      @test_bo, dummy_entity = create_test_bo
      @account.enable_ticket_custom_lookup!
      allow(Lego::LegoEntity).to receive(:find).and_return(dummy_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
      allow_any_instance_of(::Account).to receive(:ticket_custom_lookup?).and_return(true)
    end

    after do
      @test_bo.destroy
      @account.clear_ticket_custom_lookup!
    end

    it 'should create a new ticket with custom object lookup field' do
      begin
        @user = create_dummy_customer
        log_in(@user)
        lookup_field = create_ticket_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
        dummy_field = create_ticket_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
        now = (Time.now.to_f * 1000).to_i
        lookup_value = record_stub.data[0].data[:bo_display_id]
        post :create, params: { helpdesk_ticket: { email: @user.email,
                                                 subject: "New Ticket #{now}",
                                                 ticket_body_attributes: { 'description_html' => '<p>Testing</p>' },
                                                 custom_field: { "#{lookup_field.name}" => lookup_value, "#{dummy_field.name}" => '' } } }, format: :json
        ticket = @account.tickets.find_by(subject: "New Ticket #{now}")
        lookup_field_value = ticket.additional_data.safe_send(lookup_field.prefered_ff_col)
        expect(lookup_field_value).to eql(lookup_value)
        expect(ticket.active_ticket_lookup_fields_data[lookup_field.name]).to be_present
        expect(ticket.active_ticket_lookup_fields_data[lookup_field.name][:id]).to eq(lookup_field_value)
      ensure
        lookup_field.destroy
        dummy_field.destroy
      end
    end

    it 'should not create a new ticket with custom object lookup field' do
      begin
        @user = create_dummy_customer
        log_in(@user)
        lookup_field = create_ticket_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
        dummy_field = create_ticket_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
        create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        Workspace.current.ticket_fields.reload
        ::Cache::Memcache::Workspace.clear_field_caches(account_id: ::Account.current.id, entity: '::Helpdesk::TicketField', workspace_id: ::Workspace.current.display_id)
        Workspace.current.clear_ticket_fields_from_cache
        now = (Time.now.to_f * 1000).to_i
        post :create, params: { helpdesk_ticket: { email: @user.email,
                                                 subject: "New Ticket #{now}",
                                                 ticket_body_attributes: { 'description_html' => '<p>Testing</p>' },
                                                 custom_field: { "#{lookup_field.name}" => Faker::Number.number(digits: 2).to_i, "#{dummy_field.name}" => '' } } }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      ensure
        lookup_field.destroy
        dummy_field.destroy
      end
    end

    it 'should create a new ticket with no custom object lookup field' do
      begin
        @user = create_dummy_customer
        log_in(@user)
        now = (Time.now.to_f * 1000).to_i
        post :create, params: { helpdesk_ticket: { email: @user.email,
                                                 subject: "New Ticket #{now}",
                                                 ticket_body_attributes: { 'description_html' => '<p>Testing</p>' } } }, format: :json
        expect(response).to have_http_status(:created)
      end
    end
  end

  context 'Ticket custom object lookup fields non flag spec' do
    before do
      allow_any_instance_of(::Account).to receive(:ticket_custom_lookup?).and_return(false)
    end

    it 'creates a ticket' do
      @user = create_dummy_customer
      log_in(@user)
      post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: @user.email,
                                                description: Faker::Lorem.sentence } }, format: :json
      expect(parse_json(response).keys).to match_array(@create_ticket_keys)
      ticket_id = parse_json(response)['id']
      expect(@account.tickets.find_by(display_id: ticket_id)).to be_truthy
      expect(response).to have_http_status(:created)
    end
  end

  describe '#show' do
    context 'when user is not logged in' do
      it 'responds with unauthorized' do
        get :show, params: { id: -1 }, format: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end
    context 'when user is logged in' do
      context 'when ticket is found' do
        it 'responds with ticket json' do
          ticket = create_ticket
          create_ticket_workspace_default_field
          log_in(ticket.requester)
          get :show, params: { id: ticket.display_id }, format: :json
          expect(response).to have_http_status(:ok)
          json_response = parse_json(response)
          expect(json_response['ticket'].keys).to match_array(@ticket_keys)
          expect(json_response['ticket_fields'].first.keys).to match_array(@show_ticket_field_keys)
        end
        context 'when ticket is found with cc_emails' do
          it 'responds ticket json with cc_emails field' do
            ticket = create_ticket(cc_emails: ['testccemails@freshservice.com'])
            create_ticket_workspace_default_field
            log_in(ticket.requester)
            get :show, params: { id: ticket.display_id }, format: :json
            expect(response).to have_http_status(:ok)
            json_response = parse_json(response)
            expect(json_response['ticket'].keys).to match_array(@ticket_keys)
            expect(json_response['ticket_fields'].first.keys).to match_array(@show_ticket_field_keys)
          end
        end
        context 'when ticket has device42_cmdb_requests' do
          it 'includes d42_inventory_list in ticket show response with id and item_type for each request' do
            @account.enable_itam_powered_from_device42!
            ticket = create_ticket
            create_ticket_workspace_default_field
            ticket.device42_cmdb_requests.create!(item_id: 101, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets])
            ticket.device42_cmdb_requests.create!(item_id: 202, item_type: Itam::Cmdb::Request::ITEM_TYPE[:devices])
            log_in(ticket.requester)
            get :show, params: { id: ticket.display_id }, format: :json
            expect(response).to have_http_status(:ok)
            json_response = parse_json(response)
            expect(json_response['ticket']).to include('d42_inventory_list')
            d42_list = json_response['ticket']['d42_inventory_list']
            expect(d42_list).to match_array([
              { 'id' => 101, 'item_type' => Itam::Cmdb::Request::ITEM_TYPE[:assets] },
              { 'id' => 202, 'item_type' => Itam::Cmdb::Request::ITEM_TYPE[:devices] }
            ])
          ensure
            @account.clear_itam_powered_from_device42!
          end
        end
        context 'when ticket is a onboarding request' do
          it 'responds with onboarding json' do
            ticket = create_ticket(source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:onboarding])
            create_ticket_workspace_default_field
            child = create_ticket(requester_id: ticket.requester.id, status: ::Ticket::TicketField::TicketStatus::PENDING)
            ticket.minor_tickets_association.build(minor_ticket_id: child.id).save!
            log_in(ticket.requester)
            get :show, params: { id: ticket.display_id }, format: :json
            expect(response).to have_http_status(:ok)
            json_response = parse_json(response)
            expect(json_response['ticket'].keys).to match_array(@onboarding_request_keys)
            expect(json_response['ticket_fields'].first.keys).to match_array(@show_ticket_field_keys)
          end
        end
        context 'when ticket is a service request' do
          before do
            create_ticket_workspace_default_field
            @category = @account.catalog_categories.first || create_service_category
            @item = create_service_item(@category.id)
          end
          it 'responds with service_request details' do
            service_request = create_service_request(requester_id: create_dummy_customer.id)
            req_item = create_catalog_requested_item(service_request.id, @item.id, 1)
            log_in(service_request.requester)
            get :show, params: { id: service_request.display_id }, format: :json
            expect(response).to have_http_status(:ok)
            response_keys = parse_json(response)['ticket']['requested_catalog_items'].first.keys
            expect(response_keys).to match_array(@requested_catalog_items_keys)
          ensure
            service_request.destroy!
            req_item.destroy!
          end

          it 'responds with service_request details with transltion' do
            allow(MultiLingual::TranslationService).to receive(:should_translate?).and_return(true)
            service_request = create_service_request_ticket_with_custom_fields
            log_in(service_request.requester)
            get :show, params: { id: service_request.display_id }, format: :json
            expect(response).to have_http_status(:ok)
            response_keys = parse_json(response)['ticket']['requested_catalog_items'].first.keys
            expect(response_keys).to match_array(@requested_catalog_items_keys)
          ensure
            service_request.destroy!
          end

          it 'responds with service_request details with transltion without lookup field value' do
            service_request = create_service_request_ticket_with_custom_fields
            log_in(service_request.requester)
            allow(MultiLingual::TranslationService).to receive(:should_translate?).and_return(true)
            allow_any_instance_of(Catalog::RequestedItem).to receive(:lookup_field_value).and_return(nil)
            get :show, params: { id: service_request.display_id }, format: :json
            expect(response).to have_http_status(:ok)
            response_keys = parse_json(response)['ticket']['requested_catalog_items'].first.keys
            expect(response_keys).to match_array(@requested_catalog_items_keys)
          ensure
            service_request.destroy!
          end

          it 'responds with service_request details without transltion for mobile request' do
            allow_any_instance_of(Support::V2::TicketsController).to receive(:is_native_mobile?).and_return(true)
            service_request = create_service_request(requester_id: create_dummy_customer.id)
            req_item = create_catalog_requested_item(service_request.id, @item.id, 1)
            log_in(service_request.requester)
            get :show, params: { id: service_request.display_id }, format: :json
            expect(response).to have_http_status(:ok)
            response_keys = parse_json(response)['ticket']['requested_catalog_items'].first.keys
            expect(response_keys).to match_array(@requested_catalog_items_keys)
          ensure
            service_request.destroy!
            req_item.destroy!
          end

          it 'responds with service_request approver details' do
            service_request = create_service_request(requester_id: create_dummy_customer.id)
            create_catalog_requested_item(service_request.id, @item.id, 1)
            req_item = create_catalog_requested_item(service_request.id, @item.id, 1)
            log_in(service_request.requester)
            create_service_request_approval({ approvable: service_request, member_id: 1, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested] })
            get :show, params: { id: service_request.display_id }, format: :json
            expect(response).to have_http_status(:ok)
            response_keys = parse_json(response)['ticket']['approver_details']['approvals'].first['approval'].keys
            expect(response_keys).to match_array(@approver_details_keys)
          ensure
            service_request.destroy!
            req_item.destroy!
          end
          context 'hidden from approver' do
            before do
              allow_any_instance_of(::Account).to receive(:itsm_shared_fields_for_sr?).and_return(true)
            end

            it 'should not show approver-hidden fields when approver_visible_fields query param is present' do
              perform_show_test_with_approver_visibility(false, true, 0)
            end
            it 'should show approver-hidden fields as well when approver_visible_fields query param is absent' do
              perform_show_test_with_approver_visibility(false, false, 1)
            end
            it 'should show non approver-hidden fields when approver_visible_fields query param is present' do
              perform_show_test_with_approver_visibility(true, true, 1)
            end
            it 'should show both approver hidden and non fields when approver_visible_fields query param is absent' do
              perform_show_test_with_approver_visibility(true, false, 1)
            end

            def perform_show_test_with_approver_visibility(displayed_to_approver = true, approver_visible_fields = false, expectation = 0)
              allow_ticket_access
              catalog_item = build_catalog_item(displayed_to_approver)
              service_request, req_item = build_request_with_value(catalog_item)
              log_in_and_show(service_request, approver_visible_fields, expectation)
            ensure
              service_request.destroy!
              req_item.destroy!
            end

            def allow_ticket_access
              allow_any_instance_of(described_class).to receive(:ticket_accessible_in_helpdesk?)
                                                          .and_return(false)
            end

            def build_catalog_item(displayed_to_approver)
              options = {
                required: false,
                label: :test_number,
              }
              options[:displayed_to_approver] = displayed_to_approver
              options[:displayed_to_requester] = true
              create_service_item_with_custom_text_field(@category.id, **options)
            end

            def build_request_with_value(catalog_item)
              service_request = create_service_request(requester_id: create_dummy_customer.id)
              req_item = create_catalog_requested_item_with_text_value(catalog_item, service_request)
              [service_request, req_item]
            end

            def log_in_and_show(service_request, approver_visible_fields, expectation)
              log_in(service_request.requester)
              get :show, params: show_params(service_request, approver_visible_fields), format: :json
              expect_response_fields_count(response, expectation)
            end

            def show_params(service_request, approver_visible_fields)
              params = { id: service_request.display_id }
              params[:approver_visible_fields] = true if approver_visible_fields
              params
            end

            def expect_response_fields_count(response, expectation)
              req_item_res = parse_json(response)['ticket']['requested_catalog_items'].first
              expect(req_item_res['fields'].size).to eq(expectation)
            end
          end
        end
      end
      context 'when ticket is not found' do
        context 'when request format is html' do
          it 'renders not found page' do
            stub_v2
            ticket = create_ticket
            log_in(ticket.requester)
            get :show, params: { id: -1 }, format: :html
            expect(response).to have_http_status(:not_found)
          end
        end
        context 'when request format is json' do
          it 'responds with not found' do
            ticket = create_ticket
            log_in(ticket.requester)
            get :show, params: { id: -1 }, format: :json
            expect(response).to have_http_status(:not_found)
          end
        end
      end
    end
    describe 'ticket_fields' do
      context 'for nested_field' do
        it 'loads the field with choices' do
          category_field = @account.ticket_fields.where(field_type: 'default_category').first
          category_field.update(visible_in_portal: true)
          ticket = create_ticket
          create_ticket_workspace_default_field
          log_in(ticket.requester)
          get :show, params: { id: ticket.display_id }, format: :json
          expect(response).to have_http_status(:ok)
          nested_field_choices = parse_json(response)['ticket_fields'].find { |field| field['field_type'].eql?('default_category') }['choices']
          expect(nested_field_choices).to be_present
        end
      end
    end
    describe 'survey_json' do
      before(:each) do
        @account.surveys.destroy_all
        create_dummy_survey # active survey
        @ticket = create_ticket(status: Helpdesk::TicketStatus::DEFAULT_STATUSES.key('Closed'))
        @survey_keys = %w(id created_at updated_at name active workspace_id widget_type migrated_survey primary_question_id survey_questions)
        @rating_keys = %w(code question thanks_message feedback feedback_qn question_data responded_on response_data)
      end
      after(:each) { disable_active_survey }
      context 'when ticket status is other than closed and resolved' do
        it 'survey is not present' do
          ticket = create_ticket(status: Helpdesk::TicketStatus::DEFAULT_STATUSES.key('Open'))
          create_ticket_workspace_default_field
          log_in(ticket.requester)
          get :show, params: { id: ticket.display_id }, format: :json
          expect(response).to have_http_status(:ok)
          json_data = parse_json(response)
          expect(json_data['survey']).to be_nil
          expect(json_data['survey_rating']).to be_nil
        end
      end
      context 'when ticket status is resolved' do
        it 'survey is present' do
          ticket = create_ticket(status: Helpdesk::TicketStatus::DEFAULT_STATUSES.key('Resolved'))
          submit_ticket_survey(ticket)
          create_ticket_workspace_default_field
          log_in(ticket.requester)
          get :show, params: { id: ticket.display_id }, format: :json
          expect(response).to have_http_status(:ok)
          json_data = parse_json(response)
          expect(json_data['survey']).to be_present
        end
      end
      context 'when ticket status is closed and no rating is given' do
        it 'survey is present and survey_rating is nil' do
          create_ticket_workspace_default_field
          submit_ticket_survey(@ticket)
          survey_result = @ticket.survey_results.last
          survey_result.rating = nil
          survey_result.response_data = nil
          survey_result.save(validate: false)
          log_in(@ticket.requester)
          get :show, params: { id: @ticket.display_id }, format: :json
          expect(response).to have_http_status(:ok)
          json_data = parse_json(response)
          expect(json_data['survey'].keys).to match_array(@survey_keys)
          expect(json_data['survey_rating']).to be_nil
        end
      end
      context 'when ticket status is closed and rating is given' do
        it 'survey is present and survey_rating is also present' do
          create_ticket_workspace_default_field
          submit_ticket_survey(@ticket)
          get :show, params: { id: @ticket.display_id }, format: :json
          expect(response).to have_http_status(:ok)
          json_data = parse_json(response)
          expect(json_data['survey'].keys).to match_array(@survey_keys)
          expect(json_data['survey_rating'].keys).to match_array(@rating_keys)
        end
      end
    end

    describe 'Get Approvals from Approvals Service' do
      def client_type
        Approvals::V1::Private::Client
      end

      def service_name
        :Private
      end

      def rpc_name
        :SupportDetailApprovals
      end

      before(:each) do
        stub_private_api
        allow_any_instance_of(::Account).to receive(:approvals_writes_to_service?).and_return(true)
        @user = create_dummy_customer
      end

      context 'for valid logged in user' do
        it 'responds with service_request approver details' do
          service_request = create_service_request(requester_id: @user.id)
          log_in(@user)
          approvals_list = []
          approvals_list << support_detail_approvals_base_response(options: { approvable_id: service_request.id, approvable_type: service_request.class.name, user_id: @user.id, member_id: @user.id })
          approvals_list << support_detail_approvals_base_response(options: { approvable_id: service_request.id, approvable_type: service_request.class.name, user_id: @user.id, member_id: @user.id })
          mocked_response_hash = support_detail_approvals_list_response(list_response: approvals_list)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          get :get_approver_details, params: { id: service_request.display_id, child_id: service_request.id }, format: :json
          expect(response).to have_http_status(:ok)
          validate_json_schema(:private_get_approver_details, JSON.parse(response.body))
        end

        it 'responds with service_request approver details for archived ticket' do
          service_request = create_service_request(requester_id: @user.id, status: 5)
          log_in(@user)
          allow(controller).to receive(:verify_ticket_permission).and_return(true)
          allow(controller).to receive(:valid_parent_child_association).and_return(true)
          allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 } }))
          allow_any_instance_of(::Account).to receive(:ticket_archival?).and_return(true)
          allow_any_instance_of(Helpdesk::Ticket).to(receive(:archive_ticket?).and_return(true))
          Archive::TicketWorker.new.perform(ticket_id: service_request.id)
          approvals_list = []
          approvals_list << support_detail_approvals_base_response(options: { approvable_id: service_request.id, approvable_type: service_request.class.name, user_id: @user.id, member_id: @user.id })
          approvals_list << support_detail_approvals_base_response(options: { approvable_id: service_request.id, approvable_type: service_request.class.name, user_id: @user.id, member_id: @user.id })
          mocked_response_hash = support_detail_approvals_list_response(list_response: approvals_list)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          get :show, params: { id: service_request.display_id }, format: :json
        end

        it 'responds with service_request approver details when group and chain response_time is nil' do
          service_request = create_service_request(requester_id: @user.id, status: 5)
          log_in(@user)
          approvals_list = []
          approvals_list << support_detail_approvals_base_response(options: { approvable_id: service_request.id, approvable_type: service_request.class.name, user_id: @user.id, member_id: @user.id })
          approvals_list << support_detail_approvals_base_response(options: { approvable_id: service_request.id, approvable_type: service_request.class.name, user_id: @user.id, member_id: @user.id })
          mocked_response_hash = support_detail_approvals_list_response(list_response: approvals_list)
          mocked_response_hash[:meta][:chain_details][:response_details] = { response_time: nil, first_responder_id: nil }
          mocked_response_hash[:meta][:chain_details][:approval_groups].each do |approval_group|
            approval_group[:response_details] = { response_time: nil, first_responder_id: nil }
          end
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          get :get_approver_details, params: { id: service_request.display_id, child_id: service_request.id }, format: :json
          expect(response).to have_http_status(:ok)
          validate_json_schema(:private_get_approver_details, JSON.parse(response.body))
        end

        it 'responds with empty response when no approvers are present' do
          service_request = create_service_request(requester_id: @user.id)
          log_in(@user)
          mocked_response_hash = support_detail_approvals_list_response(list_response: [])
          mocked_response_hash[:meta][:chain_details][:status] = service_request.approval_status
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          get :get_approver_details, params: { id: service_request.display_id, child_id: service_request.id }, format: :json
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)
          expect(response_body['approvals']).to eq([])
          expect(response_body['member_details']).to eq({})
          expect(response_body['status_id']).to eq(service_request.approval_status)
        end

        it 'does not throw error when approval service is down' do
          service_request = create_service_request(requester_id: @user.id)
          log_in(@user)
          allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call)
                                                                        .and_return(instance_double('Approvals::V1::ResponseHandler', success?: false, response: { code: 'internal_error', message: "We're sorry, but something went wrong" }))
          get :get_approver_details, params: { id: service_request.display_id, child_id: service_request.id }, format: :json
          expect(response).to have_http_status(:ok)
        end

        it 'responds with service_request approver details for show endpoint' do
          create_ticket_workspace_default_field
          category = @account.catalog_categories.first || create_service_category
          item = create_service_item(category.id)
          service_request = create_service_request(requester_id: create_dummy_customer.id)
          create_catalog_requested_item(service_request.id, item.id, 1)
          log_in(service_request.requester)
          approvals_list = []
          approvals_list << support_detail_approvals_base_response(options: { approvable_id: service_request.id, approvable_type: service_request.class.name, user_id: @user.id, member_id: @user.id })
          approvals_list << support_detail_approvals_base_response(options: { approvable_id: service_request.id, approvable_type: service_request.class.name, user_id: @user.id, member_id: @user.id })
          mocked_response_hash = support_detail_approvals_list_response(list_response: approvals_list)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          get :show, params: { id: service_request.display_id }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parse_json(response)['ticket']['approver_details']).not_to be_blank
          expect(parse_json(response)['ticket']['approver_details']['approvals']).not_to be_blank
          expect(parse_json(response)['ticket']['approver_details']['approvals']).not_to be_blank
          expect(parse_json(response)['ticket']['approver_details']['approvals'].first['approval']).not_to be_blank
        end

        it 'responds service_request approver details with empty response if there are no approvals' do
          create_ticket_workspace_default_field
          category = @account.catalog_categories.first || create_service_category
          item = create_service_item(category.id)
          service_request = create_service_request(requester_id: create_dummy_customer.id)
          create_catalog_requested_item(service_request.id, item.id, 1)
          log_in(service_request.requester)
          mocked_response_hash = support_detail_approvals_list_response(list_response: [])
          mocked_response_hash[:meta][:chain_details][:status] = service_request.approval_status
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          get :show, params: { id: service_request.display_id }, format: :json
          expect(response).to have_http_status(:ok)
          response_body = parse_json(response)['ticket']['approver_details']
          expect(response_body['approvals']).to eq([])
          expect(response_body['member_details']).to eq({})
          expect(response_body['status_id']).to eq(service_request.approval_status)
        end

        context 'with delegatee in approvals' do
          it 'should include delegatee details in member_details' do
            service_request = create_service_request(requester_id: @user.id)
            member = FactoryBot.create(:user, account: @account, email: "member_#{SecureRandom.hex(4)}@test.com")
            delegatee = FactoryBot.create(:user, account: @account, email: "delegatee_#{SecureRandom.hex(4)}@test.com")
            log_in(@user)
            approval_with_delegatee = support_detail_approvals_base_response(
              options: {
                approvable_id: service_request.id,
                member_id: member.id,
                remark: [[member.id, @user.id, 'requested', { delegatee_id: delegatee.id }]],
              },
            )
            approvals_list = [approval_with_delegatee]
            mocked_response_hash = support_detail_approvals_list_response(list_response: approvals_list)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            get :get_approver_details, params: { id: service_request.display_id, child_id: service_request.id }, format: :json
            expect(response).to have_http_status(:ok)
            response_body = JSON.parse(response.body)
            member_details = response_body['member_details']
            expect(member_details).to have_key(member.id.to_s)
            expect(member_details).to have_key(delegatee.id.to_s)
            expect(member_details[member.id.to_s]).to include('name' => member.name)
            expect(member_details[delegatee.id.to_s]).to include('name' => delegatee.name)
          end

          it 'should not duplicate delegatee if already an approver' do
            service_request = create_service_request(requester_id: @user.id)
            member = FactoryBot.create(:user, account: @account, email: "member_#{SecureRandom.hex(4)}@test.com")
            delegatee = FactoryBot.create(:user, account: @account, email: "delegatee_#{SecureRandom.hex(4)}@test.com")
            log_in(@user)
            approval1 = support_detail_approvals_base_response(
              options: {
                approvable_id: service_request.id,
                member_id: member.id,
                remark: [[member.id, @user.id, 'requested', { delegatee_id: delegatee.id }]],
              },
            )
            approval2 = support_detail_approvals_base_response(
              options: {
                approvable_id: service_request.id,
                member_id: delegatee.id,
              },
            )
            approvals_list = [approval1, approval2]
            mocked_response_hash = support_detail_approvals_list_response(list_response: approvals_list)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            get :get_approver_details, params: { id: service_request.display_id, child_id: service_request.id }, format: :json
            expect(response).to have_http_status(:ok)
            response_body = JSON.parse(response.body)
            member_details = response_body['member_details']
            expect(member_details.keys).to contain_exactly(member.id.to_s, delegatee.id.to_s)
          end

          it 'should handle approval without delegatee' do
            service_request = create_service_request(requester_id: @user.id)
            member = FactoryBot.create(:user, account: @account, email: "member_#{SecureRandom.hex(4)}@test.com")
            log_in(@user)
            approval = support_detail_approvals_base_response(
              options: {
                approvable_id: service_request.id,
                member_id: member.id,
              },
            )
            approvals_list = [approval]
            mocked_response_hash = support_detail_approvals_list_response(list_response: approvals_list)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            get :get_approver_details, params: { id: service_request.display_id, child_id: service_request.id }, format: :json
            expect(response).to have_http_status(:ok)
            response_body = JSON.parse(response.body)
            member_details = response_body['member_details']
            expect(member_details.keys).to contain_exactly(member.id.to_s)
            expect(member_details[member.id.to_s]).to include('name' => member.name)
          end
        end
      end
    end

    context 'csat survey json' do
      before(:each) do
        allow_any_instance_of(::Account).to(receive(:csat_survey_serv?).and_return(true))
      end

      it 'should not return survey result when requester is valid but valid response is not present' do
        ticket = create_ticket
        create_ticket_workspace_default_field
        log_in(ticket.requester)
        ticket.survey_trigger_info = { requester_responded: true }
        ticket.schema_less_ticket.save(validate: false)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.key?('ss_survey')).to be_falsey
      end

      it 'should not return survey result when requester is valid but valid response is not present - legacy flow' do
        allow_any_instance_of(::Account).to(receive(:csat_survey_serv?).and_return(false))
        allow_any_instance_of(::Account).to(receive(:csat_v4?).and_return(true))
        ticket = create_ticket({ status: Helpdesk::TicketStatus::DEFAULT_STATUSES.key('Closed') })
        create_ticket_workspace_default_field
        log_in(ticket.requester)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.dig('survey_meta', 'csat_v4')).to be_truthy
      end

      it 'should not return survey result when requester is valid but valid response is present - legacy flow' do
        allow_any_instance_of(::Account).to(receive(:csat_survey_serv?).and_return(false))
        allow_any_instance_of(::Account).to(receive(:csat_v4?).and_return(true))
        ticket = create_ticket({ status: Helpdesk::TicketStatus::DEFAULT_STATUSES.key('Closed') })
        submit_ticket_survey(ticket)
        survey_result = ticket.survey_results.last
        survey_result.rating = nil
        survey_result.response_data = nil
        survey_result.save(validate: false)
        create_ticket_workspace_default_field
        log_in(ticket.requester)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.dig('survey_meta', 'csat_v4')).to be_truthy
      end

      it 'should not return survey result when requester is valid but valid response is present - legacy flow - when it is not rated' do
        allow_any_instance_of(::Account).to(receive(:csat_survey_serv?).and_return(false))
        allow_any_instance_of(::Account).to(receive(:csat_v4?).and_return(true))
        ticket = create_ticket({ status: Helpdesk::TicketStatus::DEFAULT_STATUSES.key('Closed') })
        submit_ticket_survey(ticket)
        survey_result = ticket.survey_results.last
        survey_result.rating = nil
        survey_result.response_data = nil
        survey_result.save(validate: false)
        create_ticket_workspace_default_field
        log_in(ticket.requester)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.dig('survey_meta', 'csat_v4')).to be_truthy
      end

      it 'should not return survey result when requester is valid but valid response is present - legacy flow - survey is invalid' do
        allow_any_instance_of(::Account).to(receive(:csat_survey_serv?).and_return(false))
        allow_any_instance_of(::Account).to(receive(:csat_v4?).and_return(true))
        allow_any_instance_of(Support::Tickets::ShowService).to receive(:can_view_survey?).and_return(true)
        allow_any_instance_of(Support::Tickets::ShowService).to receive(:current_survey).and_return(Survey.active)
        ticket = create_ticket({ status: Helpdesk::TicketStatus::DEFAULT_STATUSES.key('Closed') })
        submit_ticket_survey(ticket)
        survey_result = ticket.survey_results.last
        survey_result.rating = nil
        survey_result.response_data = nil
        survey_result.survey_id = nil
        survey_result.save(validate: false)
        create_ticket_workspace_default_field
        log_in(ticket.requester)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.dig('survey_meta', 'csat_v4')).to be_truthy
      end

      it 'should not return survey result when requester is not valid' do
        ticket = create_ticket
        create_ticket_workspace_default_field
        log_in(user)
        ticket.survey_trigger_info = { requester_responded: true }
        ticket.schema_less_ticket.save(validate: false)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:forbidden)
      end

      it 'should return survey result data when requester is valid and valid response is present' do
        ticket = create_ticket
        create_ticket_workspace_default_field
        survey_result = create_csat_survey_result(ticket)
        log_in(ticket.requester)
        ticket.survey_trigger_info = { requester_responded: true }
        ticket.schema_less_ticket.save(validate: false)
        survey_result.rating = SurveyResult::CSAT_NPS_RATING['negative']
        survey_result.save
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.dig('ss_survey', 'survey_result_id')).to be(survey_result.id)
      end

      it 'should return survey result data when requester is valid and valid response is present - legacy flow' do
        allow_any_instance_of(::Account).to(receive(:csat_v4?).and_return(true))
        ticket = create_ticket({ status: Helpdesk::TicketStatus::DEFAULT_STATUSES.key('Closed') })
        create_ticket_workspace_default_field
        submit_ticket_survey(ticket)
        log_in(ticket.requester)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.dig('ss_survey', 'ss_old_survey_result')).to be_truthy
      end

      it 'should find and set survey result when requester_responded is present' do
        ticket = create_ticket
        create_ticket_workspace_default_field
        survey_result = create_csat_survey_result(ticket)
        log_in(ticket.requester)
        ticket.survey_trigger_info = { requester_responded: true }
        ticket.schema_less_ticket.save(validate: false)
        allow(ticket.survey_results).to receive(:recent_response_for_user).with(ticket.requester.id).and_return([survey_result])
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.dig('ss_survey', 'survey_result_id')).to eq(survey_result.id)
      end

      it 'should handle case when requester_responded is present but no survey result exists' do
        ticket = create_ticket
        create_ticket_workspace_default_field
        log_in(ticket.requester)
        ticket.survey_trigger_info = { requester_responded: true }
        ticket.schema_less_ticket.save(validate: false)
        allow(ticket.survey_results).to receive(:recent_response_for_user).with(ticket.requester.id).and_return([])
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.key?('ss_survey')).to be_falsey
      end

      it 'should return survey result data when requester is valid and valid response is present - legacy flow - ticket is not closed' do
        allow_any_instance_of(::Account).to(receive(:csat_v4?).and_return(true))
        ticket = create_ticket
        create_ticket_workspace_default_field
        submit_ticket_survey(ticket)
        log_in(ticket.requester)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.dig('ss_survey', 'ss_old_survey_result')).to be_nil
      end

      it 'should not return ss survey data when survey trigger is deleted' do
        ticket = create_ticket
        create_ticket_workspace_default_field
        create_csat_survey_result(ticket)
        log_in(ticket.requester)
        ticket.survey_trigger_info = { survey_trigger_id: Time.now.to_i }
        ticket.schema_less_ticket.save(validate: false)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.key?('ss_survey')).to be_falsey
      end

      it 'should not return ss survey data when survey trigger is present but portal collector is not created' do
        ticket = create_ticket
        create_ticket_workspace_default_field
        create_csat_survey_result(ticket)
        log_in(ticket.requester)
        survey_trigger.channels = [{ 'id' => Faker::Lorem.word, 'type' => Csat::Constants::EMAIL_CHANNEL }]
        survey_trigger.save(validate: false)
        ticket.survey_trigger_info = { survey_trigger_id: survey_trigger.id, survey_id: survey_trigger.survey_id }
        ticket.schema_less_ticket.save(validate: false)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.key?('ss_survey')).to be_falsey
      end

      it 'should not return ss survey data when survey trigger is present but survey trigger is in disabled state' do
        ticket = create_ticket
        create_ticket_workspace_default_field
        create_csat_survey_result(ticket)
        log_in(ticket.requester)
        survey_trigger.channels = [{ 'id' => Faker::Lorem.word, 'type' => Csat::Constants::PORTAL_CHANNEL }]
        survey_trigger.active = false
        survey_trigger.save(validate: false)
        ticket.survey_trigger_info = { survey_trigger_id: survey_trigger.id }
        ticket.schema_less_ticket.save(validate: false)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.key?('ss_survey')).to be_falsey
      end

      it 'should return ss survey data when survey trigger is present and portal collector is present' do
        ticket = create_ticket
        create_ticket_workspace_default_field
        create_csat_survey_result(ticket)
        log_in(ticket.requester)
        collector_id = Faker::Lorem.word
        survey_trigger.channels = [{ 'id' => collector_id, 'type' => Csat::Constants::PORTAL_CHANNEL }]
        survey_trigger.save(validate: false)
        ticket.survey_trigger_info = { survey_trigger_id: survey_trigger.id, survey_id: survey_trigger.survey_id, portal_collector_id: survey_trigger.portal_collector.dig('id') }
        ticket.schema_less_ticket.save(validate: false)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.dig('ss_survey', 'survey_id')).to eq(survey_trigger.survey_id)
        expect(parsed_response.dig('ss_survey', 'survey_collector_id')).to eq(collector_id)
      end

      it 'should not return ss survey data when survey trigger is present and survey is in paused state' do
        ticket = create_ticket
        create_ticket_workspace_default_field
        create_csat_survey_result(ticket)
        log_in(ticket.requester)
        collector_id = Faker::Lorem.word
        survey_trigger.survey_info['state'] = 'PAUSE'
        survey_trigger.channels = [{ 'id' => collector_id, 'type' => Csat::Constants::PORTAL_CHANNEL }]
        survey_trigger.save(validate: false)
        ticket.survey_trigger_info = { survey_trigger_id: survey_trigger.id, survey_id: survey_trigger.survey_id, portal_collector_id: survey_trigger.portal_collector.dig('id') }
        ticket.schema_less_ticket.save(validate: false)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.key?('ss_survey')).to be_falsey
      end

      it 'should not return ss survey data when survey trigger is present and portal collector is present but survey is changed in trigger' do
        ticket = create_ticket
        create_ticket_workspace_default_field
        create_csat_survey_result(ticket)
        log_in(ticket.requester)
        collector_id = Faker::Lorem.word
        survey_trigger.channels = [{ 'id' => collector_id, 'type' => Csat::Constants::PORTAL_CHANNEL }]
        survey_trigger.save(validate: false)
        ticket.survey_trigger_info = { survey_trigger_id: survey_trigger.id, portal_collector_id: Time.now.to_i }
        ticket.schema_less_ticket.save(validate: false)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.key?('ss_survey')).to be_falsey
      end

      it 'should not return ss survey data when current user is not ticket requester' do
        ticket = create_ticket
        sharer_user = add_new_user(@account)
        ticket.sharer_subscriptions.create(user_id: sharer_user.id)
        create_ticket_workspace_default_field
        log_in(sharer_user)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(parsed_response.key?('ss_survey')).to be_falsey
      end
    end

    context 'csat add response' do
      it 'should return survey result when response is submitted' do
        ticket = create_ticket
        create_ticket_workspace_default_field
        result_id = Time.now.to_i
        survey_id = Time.now.to_i
        log_in(ticket.requester)
        expect(BaseRedis).to receive(:with_lock).at_least(:once).and_call_original
        post :add_csat_response, params: { id: ticket.display_id, result_id: result_id, survey_id: survey_id }, format: :json
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should return survey result when response is submitted and already via response consumer' do
        ticket = create_ticket
        create_ticket_workspace_default_field
        create_csat_survey_result(ticket)
        survey_result = ticket.survey_results.last
        result_id = survey_result.ss_response_id
        survey_id = survey_result.ss_survey_id
        log_in(ticket.requester)
        post :add_csat_response, params: { id: ticket.display_id, result_id: result_id, survey_id: survey_id }, format: :json
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not return survey if requester is not having ticket access' do
        ticket = create_ticket
        create_ticket_workspace_default_field
        result_id = Time.now.to_i
        survey_id = Time.now.to_i
        sharer_user = add_new_user(@account)
        log_in(sharer_user)
        post :add_csat_response, params: { id: ticket.display_id, result_id: result_id, survey_id: survey_id }, format: :json
        expect(response).to have_http_status(403)
      end

      it 'should not create survey result when ticket is archived' do
        allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 } }))
        allow_any_instance_of(::Account).to receive(:ticket_archival?).and_return(true)
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:archive_ticket?).and_return(true))
        ticket_to_archive = create_ticket
        Archive::TicketWorker.new.perform(ticket_to_archive.id)
        result_id = Time.now.to_i
        survey_id = Time.now.to_i
        log_in(ticket_to_archive.requester)
        post :add_csat_response, params: { id: ticket_to_archive.display_id, result_id: result_id, survey_id: survey_id }, format: :json
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to eq({ 'success' => false })
      end
    end

    context 'ticket public url' do
      let(:user) { add_new_user(@account) }

      before do
        log_in(user)
        allow_any_instance_of(Portal).to receive(:validate_cert_request_needed?).and_return(false)
      end

      context 'when account is in itsm mode' do
        before do
          create_ticket_workspace_default_field
        end

        let(:ticket) { create_ticket({ workspace_id: Workspace.primary_workspace.display_id, requester_id: user.id }) }
        let(:dept) { @account.departments.create(name: Faker::Name.name, description: Faker::Lorem.characters(number: 50)) }
        let!(:portal) { Portal.create!({ name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com", department_id: dept.id }) }
        let(:ticket_with_dept) { create_ticket({ workspace_id: Workspace.primary_workspace.display_id, requester_id: user.id, department_id: dept.id }) }

        it 'should contain the account domain in ticket public url' do
          get :show, params: { id: ticket.display_id }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['ticket']['public_url']).to include(@account.host)
        end

        it 'should contain the portal url of department if it is present' do
          get :show, params: { id: ticket_with_dept.display_id }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['ticket']['public_url']).to include(dept.portal_url)
        end
      end

      context 'when account is in msp mode', account_mode: :msp do
        let(:workspace_form) { @account.workspace_form }

        before do
          allow_any_instance_of(Client).to receive(:create_or_update_workspace_at_fid).and_return(true)
          allow(workspace_form).to receive_messages(fields: [], active_multi_select_fields: [], custom_fields: [], flat_fields: [])
          allow(account).to receive(:workspace_form_from_cache).and_return(workspace_form)
          client.workspace_users.create(user_id: user.id)
        end

        let!(:client) { Client.create!({ name: Faker::Name.name, state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, template_type: Workspace::TEMPLATE_TYPE[:it], primary: false, workspace_strategy_attributes: { strategy_type: WorkspaceStrategy.strategy_types[:client], meta_data: {}, location_attributes: { name: Faker::Name.name } } }) }
        let!(:client_portal) { Portal.create!({ name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" }) }
        let!(:workspace_shared_setting) { WorkspaceSharedSetting.create!({ account: @account, workspace: client, setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal], setting_id: client_portal.id, created_by: @account.users.last.email }) }
        let(:ticket) { create_ticket({ workspace_id: client.display_id, requester_id: user.id }) }

        it 'should contain the client portal domain in ticket public url' do
          allow(client).to receive(:custom_fields).and_return([])
          get :show, params: { id: ticket.display_id }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['ticket']['public_url']).to include(client_portal.portal_url)
        end
      end
    end
  end

  context 'newgen survey_json' do
    before(:each) do
      @user = create_dummy_customer
      log_in(@user)
      @survey = create_v4_survey
      @survey_question = create_survey_question({ survey_id: @survey.id, question_properties: 4 })
      @survey_question_choice_first = create_survey_question_choice({ survey_id: @survey.id, survey_question_id: @survey_question.id, position: 1, rating: 20 })
      @survey_question_choice_second = create_survey_question_choice({ survey_id: @survey.id, survey_question_id: @survey_question.id, position: 2, rating: 10 })
      @survey_question_choice_third = create_survey_question_choice({ survey_id: @survey.id, survey_question_id: @survey_question.id, position: 3, rating: 0 })
      @ticket = create_ticket({ status: Helpdesk::TicketStatus::DEFAULT_STATUSES.key('Closed'), requester_id: User.current.id, responder_id: 1 })
    end

    it 'sresult is present' do
      create_ticket_workspace_default_field
      submit_ticket_survey(@ticket)
      @ticket.survey_results.last.response_data = { @survey_question.id => @survey_question_choice_first.id }
      @ticket.survey_results.last.save!
      get :show, params: { id: @ticket.display_id }, format: :json
      expect(response).to have_http_status(:ok)
    end
  end

  context 'migrated survey survey_json' do
    before(:each) do
      @user = create_dummy_customer
      log_in(@user)
      @survey_keys = %w(id, created_at, updated_at, name, active, user_id, position, description, thanks_msg, survey_trigger_event, condition_data, csat_link_text, rule_data, thanks_img, thanks_img_meta, regulate_count, regulate_expiry, has_response, migrated_survey, primary_question_id, followup_map, survey_questions)
      @survey = create_migrated_survey
      @primary_question = @survey.survey_questions[0]
      @followup_question = @survey.survey_questions[1]
      @ticket = create_ticket({ status: Helpdesk::TicketStatus::DEFAULT_STATUSES.key('Closed'), requester_id: User.current.id, responder_id: 1 })
    end

    it 'sresult is present' do
      create_ticket_workspace_default_field
      submit_ticket_survey(@ticket)
      sresult = @ticket.survey_results.last
      sresult.survey_id = @survey.id
      sresult.rating = @primary_question.survey_question_choices[0]&.emoticon
      sresult.response_data = { @primary_question&.id.to_s => @primary_question.survey_question_choices[0]&.id, @followup_question&.id => 'Very Bad' }
      sresult.save!
      get :show, params: { id: @ticket.display_id }, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'sresult is nil' do
      create_ticket_workspace_default_field
      get :show, params: { id: @ticket.display_id }, format: :json
      expect(response).to have_http_status(:ok)
    end
  end

  describe '#notes' do
    context 'when user has permission to view ticket' do
      it "responds with ticket's notes" do
        ticket = create_ticket
        5.times do
          create_note(source: ticket.source, ticket_id: ticket.id,
                      body: Faker::Lorem.paragraph, user_id: ticket.requester.id)
        end
        log_in(ticket.requester)
        get :notes, params: { id: ticket.display_id, limit: 10, offset: 2 }, format: :json
        json_response = parse_json(response)
        expect(json_response.size).to eq(3)
        expect(json_response.first.keys).to match_array(@notes_keys)
      end

      it "responds with ticket's notes with ticket sharing" do
        ticket = create_ticket
        5.times do
          create_note(source: ticket.source, ticket_id: ticket.id,
                      body: Faker::Lorem.paragraph, user_id: ticket.requester.id)
        end
        log_in(ticket.requester)
        get :notes, params: { id: ticket.display_id, limit: 10, offset: 2 }, format: :json
        json_response = parse_json(response)
        expect(json_response.first.keys).to match_array(@notes_keys)
      end

      it "responds with ticket's notes should return translated_body_html key" do
        ticket = create_ticket
        create_note(source: ticket.source, ticket_id: ticket.id, body: Faker::Lorem.paragraph, user_id: ticket.requester.id)
        log_in(ticket.requester)
        get :notes, params: { id: ticket.display_id, limit: 10 }, format: :json
        json_response = parse_json(response)
        expect(json_response.first.keys).to match_array(@notes_keys)
      end
    end
    context 'when user does not have permission to view ticket' do
      it 'responds with forbidden' do
        ticket = create_ticket
        log_in(add_new_user(@account))
        get :notes, params: { id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe '#add_note' do
    context 'when user has permission to add note to a ticket' do
      it 'creates a notes' do
        ticket = create_ticket
        log_in(ticket.requester)
        post :add_note, params: { id: ticket.display_id, helpdesk_note: {
                          note_body_attributes: { body_html: '<p>test data</p>' },
                        } }, format: :json
        expect(response).to have_http_status(:created)
        expect(parse_json(response).keys).to match_array(@notes_keys)
      end
    end
    context 'when user does not have permission to add note to a ticket' do
      it 'responds with forbidden' do
        # create_dummy_customer reuses one cached contact; need two distinct users
        ticket_owner = add_new_user(@account)
        ticket = create_ticket(requester_id: ticket_owner.id)
        other_customer = add_new_user(@account)

        deny_for_pair = lambda do |user, tkt|
          user&.id == other_customer.id && tkt.respond_to?(:id) && tkt.id == ticket.id
        end

        # Real has_customer_ticket_permission? can raise for some users/tickets → SupportV2Response returns 500.
        # Stub only for other_customer + this ticket (session may load a different User instance than other_customer).
        allow_any_instance_of(User).to receive(:has_customer_ticket_permission?).and_wrap_original do |m, tkt|
          deny_for_pair.call(m.receiver, tkt) ? false : m.call(tkt)
        end

        log_in(other_customer)
        post :add_note, params: { id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end
    context 'when note save fails' do
      it 'responds with unprocessable_entity' do
        allow_any_instance_of(Helpdesk::Note).to receive(:save_note).and_return(false)
        ticket = create_ticket
        log_in(ticket.requester)
        post :add_note, params: { id: ticket.display_id, helpdesk_note: {
                          note_body_attributes: { body_html: '<p>test data</p>' },
                        } }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  describe '#add_people' do
    before_all do
      @account.features.restricted_helpdesk.create
      @account.features.helpdesk_restriction_toggle.create
      @account.helpdesk_permissible_domains.new(domain: 'freshservicedev.com').save
    end
    context 'when all emails are valid' do
      it 'responds with ok' do
        user = create_dummy_customer
        ticket = create_ticket(requester_id: user.id)
        valid_emails = 'test1@freshservicedev.com,test2@freshservicedev.com'
        log_in(user)
        put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: valid_emails } },
                                   id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(parse_json(response)['cc_emails']).to match_array(valid_emails.split(','))
        expect(parse_json(response)['added_emails']).to match_array(valid_emails.split(','))
        expect(parse_json(response)['dropped_emails']).to be_empty
      end
    end
    context 'when existing cc email is removed, and a new cc email is added' do
      it 'responds with the removed email, and the newly added email' do
        user = create_dummy_customer
        ticket = create_ticket(requester_id: user.id)
        ticket.cc_email = ticket.cc_email_hash
        ticket.cc_email[:cc_emails] = ['test1@freshservicedev.com', 'test2@freshservicedev.com']
        ticket.cc_email[:reply_cc] = ['test1@freshservicedev.com', 'test2@freshservicedev.com']
        ticket.save
        valid_emails = 'test1@freshservicedev.com,test3@freshservicedev.com'
        log_in(user)
        put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: valid_emails } },
                                   id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(parse_json(response)['cc_emails']).to match_array(valid_emails.split(','))
        expect(parse_json(response)['added_emails']).to match_array(['test3@freshservicedev.com'])
        expect(parse_json(response)['dropped_emails']).to be_empty
        expect(parse_json(response)['removed_emails']).to match_array(['test2@freshservicedev.com'])
      end
    end
    context 'when droppable email is present' do
      it 'responds with ok with the dropped_emails' do
        user = create_dummy_customer
        ticket = create_ticket(requester_id: user.id)
        valid_emails = 'test1@invalidfreshservicedev.com,test2@invalidfreshservicedev.com'
        log_in(user)
        put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: valid_emails } },
                                   id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(parse_json(response)['dropped_emails']).to match_array(valid_emails.split(','))
      end
    end
    context 'when maximum allowed cc emails is exceeded' do
      it 'returns unprocessable_entity' do
        user = create_dummy_customer
        ticket = create_ticket(requester_id: user.id)
        emails = 'test1@freshservicedev.com,' * (TicketConstants::MAX_EMAIL_COUNT + 1)
        log_in(user)
        put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: emails } },
                                   id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
    context 'when ticket reply_cc is nil' do
      it 'adds cc_emails to reply_cc' do
        user = create_dummy_customer
        ticket = create_ticket(requester_id: user.id)
        ticket.cc_email[:reply_cc] = nil
        ticket.save
        valid_emails = 'test1@freshservicedev.com,test2@freshservicedev.com'
        log_in(user)
        put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: valid_emails } },
                                   id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(ticket.reload.cc_email[:reply_cc]).to match_array(ticket.reload.cc_email[:cc_emails])
        expect(parse_json(response)['dropped_emails']).to be_empty
      end
    end

    context 'share tickets with department users' do
      it 'should share ticket when sharers are part of current user department in MSP account' do
        dept = @account.departments.sample
        user = add_new_user(@account, { active: true, department_users_attributes: { department_id: dept.id.to_s } })
        sharer_user1 = add_new_user(@account, { active: true, department_users_attributes: { department_id: dept.id.to_s } })
        sharer_user2 = add_new_user(@account, { active: true, department_users_attributes: { department_id: dept.id.to_s } })
        ticket = create_ticket(requester_id: user.id)
        valid_emails = 'test1@freshservicedev.com,test2@freshservicedev.com'
        log_in(user)
        allow_any_instance_of(::Account).to receive(:msp_enabled?).and_return(true)
        put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: valid_emails }, sharer_ids: [sharer_user1.id, sharer_user2.id].join(',') }, id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(ticket.sharer_subscriptions.map(&:user_id)).to eq([sharer_user1.id, sharer_user2.id])
      end

      it 'should share ticket when sharers are part of current user department and department share is enabled' do
        dept = @account.departments.sample
        user = add_new_user(@account, { active: true, department_users_attributes: { department_id: dept.id.to_s } })
        sharer_user1 = add_new_user(@account, { active: true, department_users_attributes: { department_id: dept.id.to_s } })
        sharer_user2 = add_new_user(@account, { active: true, department_users_attributes: { department_id: dept.id.to_s } })
        ticket = create_ticket(requester_id: user.id)
        valid_emails = 'test1@freshservicedev.com,test2@freshservicedev.com'
        log_in(user)
        allow_any_instance_of(::Account).to receive(:ticket_sharing_department_search?).and_return(true)
        put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: valid_emails }, sharer_ids: [sharer_user1.id, sharer_user2.id].join(',') }, id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        ssu_ids = ticket.sharer_subscriptions.map(&:user_id)
        expect(ssu_ids).to include(sharer_user1.id)
        expect(ssu_ids).to include(sharer_user1.id)
      end

      it 'should throw validation error when current user not part of any department in MSP account' do
        user = add_new_user(@account, { active: true })
        sharer_user1 = add_new_user(@account, { active: true })
        sharer_user2 = add_new_user(@account, { active: true })
        ticket = create_ticket(requester_id: user.id)
        valid_emails = 'test1@freshservicedev.com,test2@freshservicedev.com'
        log_in(user)
        allow_any_instance_of(::Account).to receive(:msp_enabled?).and_return(true)
        put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: valid_emails }, sharer_ids: [sharer_user1.id, sharer_user2.id].join(',') }, id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq('current_user_not_part_of_any_department')
      end

      it 'should throw validation error when current user not part of any department and department share is enabled' do
        user = add_new_user(@account, { active: true })
        sharer_user1 = add_new_user(@account, { active: true })
        sharer_user2 = add_new_user(@account, { active: true })
        ticket = create_ticket(requester_id: user.id)
        valid_emails = 'test1@freshservicedev.com,test2@freshservicedev.com'
        log_in(user)
        allow_any_instance_of(::Account).to receive(:ticket_sharing_department_search?).and_return(true)
        put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: valid_emails }, sharer_ids: [sharer_user1.id, sharer_user2.id].join(',') }, id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq('current_user_not_part_of_any_department')
      end

      it 'should throw validation error when sharers not part of same department in MSP account' do
        user = add_new_user(@account, { active: true, department_users_attributes: { department_id: @account.departments.sample.id.to_s } })
        sharer_user1 = add_new_user(@account, { active: true })
        sharer_user2 = add_new_user(@account, { active: true })
        ticket = create_ticket(requester_id: user.id)
        valid_emails = 'test1@freshservicedev.com,test2@freshservicedev.com'
        log_in(user)
        allow_any_instance_of(::Account).to receive(:msp_enabled?).and_return(true)
        put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: valid_emails }, sharer_ids: [sharer_user1.id, sharer_user2.id].join(',') }, id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq('shared_users_not_part_of_current_user_departments')
      end

      it 'should throw validation error when sharers not part of same department and department share is enabled' do
        user = add_new_user(@account, { active: true, department_users_attributes: { department_id: @account.departments.sample.id.to_s } })
        sharer_user1 = add_new_user(@account, { active: true })
        sharer_user2 = add_new_user(@account, { active: true })
        ticket = create_ticket(requester_id: user.id)
        valid_emails = 'test1@freshservicedev.com,test2@freshservicedev.com'
        log_in(user)
        allow_any_instance_of(::Account).to receive(:ticket_sharing_department_search?).and_return(true)
        put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: valid_emails }, sharer_ids: [sharer_user1.id, sharer_user2.id].join(',') }, id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq('shared_users_not_part_of_current_user_departments')
      end

      it 'should throw validation error when sharers are not users of the account (invalid user ids)' do
        user = add_new_user(@account, { active: true })
        ticket = create_ticket(requester_id: user.id)
        valid_emails = 'test1@freshservicedev.com,test2@freshservicedev.com'
        log_in(user)
        put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: valid_emails }, sharer_ids: [@account.users.last.id + 1234].join(',') }, id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq('invalid_users')
      end

      it 'should throw validation error when max sharers limit is exceeded' do
        user = add_new_user(@account, { active: true })
        ticket = create_ticket(requester_id: user.id)
        sharer_user_list = @account.users.ids
        users_count = sharer_user_list.length
        (users_count..52).each do
          sharer_user_list << add_new_user(@account, { active: true }).id
        end
        valid_emails = 'test1@freshservicedev.com,test2@freshservicedev.com'
        log_in(user)
        put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: valid_emails }, sharer_ids: sharer_user_list.join(',') }, id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq('max_limit_exceeded')
      end
    end

    context 'Share tickets' do
      it 'when ticket shared with users' do
        user = create_dummy_customer
        sharer_user1 = add_new_user(@account)
        sharer_user2 = add_new_user(@account)
        ticket = create_ticket(requester_id: user.id)
        valid_emails = 'test1@freshservicedev.com,test2@freshservicedev.com'
        log_in(user)
        put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: valid_emails }, sharer_ids: [sharer_user1.id, sharer_user2.id].join(',') }, id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(ticket.sharer_subscriptions.map(&:user_id)).to eq([sharer_user1.id, sharer_user2.id])
      end

      it 'when ticket is archived, add_people should throw error', focus: true do
        user = create_dummy_customer
        sharer_user1 = add_new_user(@account)
        sharer_user2 = add_new_user(@account)
        ticket = create_ticket(status: 5, requester_id: user.id)
        valid_emails = 'test1@freshservicedev.com,test2@freshservicedev.com'
        allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 } }))
        allow_any_instance_of(::Account).to receive(:ticket_archival?).and_return(true)
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:archive_ticket?).and_return(true))
        user.make_current
        Archive::TicketWorker.new.perform(ticket_id: ticket.id)
        log_in(user)
        put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: valid_emails }, sharer_ids: [sharer_user1.id, sharer_user2.id].join(',') }, id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:forbidden)
        allow_any_instance_of(::Account).to receive(:ticket_archival?).and_call_original
        allow_any_instance_of(Helpdesk::Ticket).to receive(:archive_ticket?).and_call_original
        allow(Config).to receive(:archival).and_call_original
      end

      it 'When try to add existing sharer to a ticket' do
        user = create_dummy_customer
        sharer_user1 = add_new_user(@account)
        ticket = create_ticket(requester_id: user.id)
        ticket.sharer_subscriptions.create(user_id: sharer_user1.id)
        ticket.reload
        valid_emails = 'test1@freshservicedev.com,test2@freshservicedev.com'
        log_in(user)
        put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: valid_emails }, sharer_ids: "#{sharer_user1.id}" },
                                   id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(parse_json(response)['added_sharers'].empty?).to eq true
      end

      it 'Email notifications should be sent when ticket shared with user' do
        user = create_dummy_customer
        sharer_user1 = add_new_user(@account)
        ticket = create_ticket(requester_id: user.id)
        queue_name = LoadBalancedSidekiqWorker.balanced_queue_name(:deliver_emails)
        prev_count = Sidekiq::Queues.jobs_by_queue[queue_name].count
        log_in(user)
        valid_emails = 'test1@freshservicedev.com,test2@freshservicedev.com'
        Sidekiq::Testing.fake! do
          put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: valid_emails }, sharer_ids: "#{sharer_user1.id}" }, id: ticket.display_id }, format: :json
          new_count = Sidekiq::Queues.jobs_by_queue[queue_name].count
          expect(new_count == prev_count + 1)
        end
        expect(response).to have_http_status(:ok)
      end

      context 'when user does not belong to same workspace' do
        let(:primary_ws) { Workspace.primary_workspace }
        let(:new_ws) { create_workspace(state: Workspace::WORKSPACE_STATE[:active]) }
        let(:user) { add_new_user(@account, { workspace_id: primary_ws.display_id }) }
        let(:sharer1) { add_new_user(@account, { workspace_id: new_ws.display_id }) }
        let(:ticket) { create_ticket({ workspace_id: Workspace.primary_workspace.display_id, requester_id: user.id }) }

        before do
          log_in(user)
        end

        it 'should allow sharing if account is in itsm mode' do
          put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: Faker::Internet.email }, sharer_ids: "#{sharer1.id}" }, id: ticket.display_id }, format: :json
          expect(response).to have_http_status(:ok)
          expect(ticket.sharer_subscriptions.map(&:user_id)).to include(sharer1.id)
        end

        it 'should not allow sharing when account is in msp mode', account_mode: :msp do
          put :add_people, params: { helpdesk_ticket: { sharer_ids: "#{sharer1.id}" }, id: ticket.display_id }, format: :json
          expect(response).to have_http_status(:unprocessable_entity)
          expect(parsed_response['error']).to eq('invalid_users')
        end
      end
    end
  end

  describe 'close' do
    context "when logged in user is ticket's requester" do
      it 'closes the ticket' do
        ticket_owner = create_dummy_customer
        ticket = create_ticket(requester_id: ticket_owner.id,
                               status: ::Ticket::TicketField::TicketStatus::PENDING)
        log_in(ticket_owner)
        put :close, params: { id: ticket.display_id }, format: :json
        expect(parse_json(response).keys).to match_array(@close_ticket_keys)
        expect(ticket.reload.status).to eq(::Ticket::TicketField::TicketStatus::CLOSED)
      end
    end
    context "when logged in user is not ticket's requester" do
      it 'responds with forbidden' do
        ticket_owner = create_dummy_customer
        invalid_user = add_new_user(@account)
        ticket = create_ticket(requester_id: ticket_owner.id,
                               status: ::Ticket::TicketField::TicketStatus::PENDING)
        log_in(invalid_user)
        put :close, params: { id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:forbidden)
        expect(ticket.reload.status).to eq(::Ticket::TicketField::TicketStatus::PENDING)
      end
    end
    context 'when ticket save fails' do
      it 'responds with unprocessable_entity' do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:update).and_return(false)
        ticket_owner = create_dummy_customer
        ticket = create_ticket(requester_id: ticket_owner.id,
                               status: ::Ticket::TicketField::TicketStatus::PENDING)
        log_in(ticket_owner)
        put :close, params: { id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  # Ticket list based on filters
  describe '#index' do
    context 'When user not logged in' do
      it 'returns unauthorized' do
        get 'index', params: { page: 1 }, format: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end

    describe 'When logged in' do
      before(:each) do
        log_in(@user)
        @account.reload.tickets.destroy_all
        @user.department_users.destroy_all
        @dept1 = create_department_with_head
        @dept2 = create_department_with_head
        status_map = Helpdesk::TicketStatus::DEFAULT_STATUSES.invert
        generate_tickets(3, { status: status_map['Open'], department_id: @dept1.id })
        generate_tickets(4, { status: status_map['Pending'] })
        generate_tickets(4, { status: status_map['Resolved'] })
        generate_tickets(5, { status: status_map['Closed'], department_id: @dept2.id })
      end

      context 'Ticket List :' do
        shared_examples 'list' do |wf_filter, count, dept_filter = nil|
          it "#{wf_filter} and #{dept_filter} returns #{wf_filter} tickets" do
            get 'index', params: { page: 1, wf_filter: wf_filter, requested_by: dept_filter }, format: :json
            expect(response).to have_http_status(:ok)
            json = parse_json(response)
            expect(json['tickets'].size).to eq(count)
            expect(json['filter_list']).to be_present
            expect(json['sort_list']).to be_present
            expect(json['sort_type_list']).to be_present
          end
        end

        # signature --( ex name, wf_filter, count, dept_filter)
        include_examples 'list', :all, 10
        include_examples 'list', :open_or_pending, 7
        include_examples 'list', :resolved_or_closed, 9
        include_examples 'list', :all, 10, ::Ticket::TicketsFilter::REQUESTED_BY_ME
      end

      context 'Ticket List with invalid filters' do
        it 'returns list with default filters applied' do
          get 'index', params: { page: 1, wf_filter: Faker::Lorem.words(number: 1).join,
                                 wf_order: Faker::Lorem.words(number: 1).join,
                                 wf_order_type: Faker::Lorem.words(number: 1).join },
                       format: :json
          expect(response).to have_http_status(:ok)
          json = parse_json(response)
          expect(json['tickets'].size).to eq(10)
        end
      end

      context 'Ticket List with invalid pagination parameters' do
        it 'sanitise the invalid pagination parameter using to_i method' do
          get 'index', params: { page: '1invalid string', per_page: '1invalid_string', wf_filter: Faker::Lorem.words(number: 1).join,
                                 wf_order: Faker::Lorem.words(number: 1).join,
                                 wf_order_type: Faker::Lorem.words(number: 1).join },
                       format: :json
          expect(response).to have_http_status(:ok)
        end
      end

      context 'Ticket List with specific department :' do
        it 'returns specific department tickets' do
          get 'index', params: { page: 1, wf_filter: wf_filter, requested_by: @dept2.id }, format: :json
          expect(response).to have_http_status(:ok)
          json = parse_json(response)
          expect(json['tickets'].size).to eq(10)
        end
      end

      context 'when request format is html' do
        it 'responds with ticket show page' do
          stub_v2
          get :index, format: :html
          expect(response).to have_http_status(:ok)
          response.should render_template 'support_v2'
        end
      end

      def create_department_with_head
        dept = create_department
        dept.department_users.create!(user_id: @user.id)
        dept.head_id = @user.id
        dept.save!
        dept
      end
    end

    context 'when the account mode is msp', account_mode: :msp do
      context 'When user not logged in' do
        it 'returns unauthorized' do
          get 'index', params: { page: 1 }, format: :json
          expect(response).to have_http_status(:unauthorized)
        end
      end

      describe 'When logged in' do
        let!(:client1) { create_client(primary: false) }
        let!(:client2) { create_client(primary: false) }
        let(:user) { add_new_user(@account, { workspace_id: client1.display_id }) }

        before(:each) do
          client1.make_current
          user.ticket_workspace_head = true
          user.save!
          login_as(user)
          status_map = Helpdesk::TicketStatus::DEFAULT_STATUSES.invert
          generate_tickets(3, { status: status_map['Open'], workspace_id: client1.display_id })
          generate_tickets(4, { status: status_map['Pending'] })
          generate_tickets(4, { status: status_map['Resolved'] })
          generate_tickets(5, { status: status_map['Closed'], workspace_id: client1.display_id })
        end

        context 'Ticket List :' do
          shared_examples 'list' do |wf_filter, count, ws_filter = nil|
            it "#{wf_filter} and #{ws_filter} returns #{wf_filter} tickets" do
              get 'index', params: { page: 1, wf_filter: wf_filter, requested_by: ws_filter }, format: :json
              expect(response).to have_http_status(:ok)
              json = parse_json(response)
              expect(json['tickets'].size).to eq(count)
              expect(json['filter_list']).to be_present
              expect(json['sort_list']).to be_present
              expect(json['sort_type_list']).to be_present
            end
          end

          # signature --( ex name, wf_filter, count, ws_filter)
          include_examples 'list', :all, 10
          include_examples 'list', :open_or_pending, 7
          include_examples 'list', :resolved_or_closed, 9
          include_examples 'list', :all, 10, ::Ticket::TicketsFilter::REQUESTED_BY_ME
        end

        context 'Ticket List with invalid filters' do
          it 'returns list with default filters applied' do
            get 'index', params: { page: 1, wf_filter: Faker::Lorem.words(number: 1).join,
                                   wf_order: Faker::Lorem.words(number: 1).join,
                                   wf_order_type: Faker::Lorem.words(number: 1).join },
                         format: :json
            expect(response).to have_http_status(:ok)
            json = parse_json(response)
            expect(json['tickets'].size).to eq(10)
          end
        end

        context 'Ticket List with invalid pagination parameters' do
          it 'sanitise the invalid pagination parameter using to_i method' do
            get 'index', params: { page: '1invalid string', per_page: '1invalid_string', wf_filter: Faker::Lorem.words(number: 1).join,
                                   wf_order: Faker::Lorem.words(number: 1).join,
                                   wf_order_type: Faker::Lorem.words(number: 1).join },
                         format: :json
            expect(response).to have_http_status(:ok)
          end
        end

        context 'Ticket List with specific client :' do
          it 'returns specific client tickets' do
            user = add_new_user(@account, { workspace_id: client2.display_id })
            client2.make_current
            user.ticket_workspace_head = true
            user.save!
            login_as(user)
            generate_tickets(5, { status: Helpdesk::TicketStatus::DEFAULT_STATUSES.invert['Closed'], workspace_id: client2.display_id })
            get 'index', params: { page: 1, wf_filter: wf_filter, requested_by: client2.display_id }, format: :json
            expect(response).to have_http_status(:ok)
            json = parse_json(response)
            expect(json['tickets'].size).to eq(5)
          end
        end

        context 'when request format is html' do
          it 'responds with ticket show page' do
            stub_v2
            get :index, format: :html
            expect(response).to have_http_status(:ok)
            response.should render_template 'support_v2'
          end
        end
      end
    end
  end

  describe '#show' do
    context 'when the account mode is msp', account_mode: :msp do
      let(:client) { create_client(primary: false) }

      before do
        client.make_current
        login_as(user)
      end

      context 'when the user does not have access to the ticket' do
        let(:user) { add_new_user(@account, { workspace_id: client.display_id, ticket_workspace_head: false }) }

        it 'returns forbidden status' do
          ticket = create_ticket(workspace_id: client.display_id)
          get :show, params: { id: ticket.display_id }, format: :json
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when the user have access to the ticket' do
        let(:user) { add_new_user(@account, { workspace_id: client.display_id, ticket_workspace_head: true }) }

        it 'returns ticket' do
          ticket = create_ticket(workspace_id: client.display_id, requester_id: user.id)
          get :show, params: { id: ticket.display_id }, format: :json
          expect(response).to have_http_status(:ok)
        end
      end
    end
  end

  describe '#create' do
    context 'when logged in' do
      it 'creates a ticket' do
        @user = create_dummy_customer
        log_in(@user)
        post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: @user.email,
                                                  description: Faker::Lorem.sentence } }, format: :json
        expect(parse_json(response).keys).to match_array(@create_ticket_keys)
        ticket_id = parse_json(response)['id']
        expect(@account.tickets.find_by(display_id: ticket_id)).to be_truthy
        expect(response).to have_http_status(:created)
      end
      context 'when ticket save fails' do
        it 'returns unprocessable_entity' do
          @user = create_dummy_customer
          log_in(@user)
          allow_any_instance_of(Helpdesk::Ticket).to receive(:save).and_return(false)
          post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: @user.email,
                                                    description: Faker::Lorem.sentence } }, format: :json
          expect(response).to have_http_status(:unprocessable_entity)
        end
      end
    end
    context 'when logged out' do
      context 'when anonymous_tickets is enabled' do
        context 'when captcha is valid' do
          it 'creates a ticket' do
            @user = create_dummy_customer
            @account.reload.features.anonymous_tickets.create
            allow_any_instance_of(Support::V2::TicketsController).to receive(:verify_recaptcha).and_return(true)
            post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: @user.email,
                                                      description: Faker::Lorem.sentence } }, format: :json
            expect(parse_json(response).keys).to match_array(@create_ticket_keys)
            ticket_id = parse_json(response)['id']
            expect(@account.tickets.find_by(display_id: ticket_id)).to be_truthy
            expect(response).to have_http_status(:created)
          end
        end
        context 'when captcha fails' do
          it 'responds with error' do
            @user = create_dummy_customer
            @account.reload.features.anonymous_tickets.create
            allow_any_instance_of(Support::V2::TicketsController).to receive(:verify_recaptcha).and_return(false)
            post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: @user.email,
                                                      description: Faker::Lorem.sentence } }, format: :json
            expect(response).to have_http_status(:unprocessable_entity)
          end
        end
      end
      context 'when anonymous_tickets is disabled' do
        it 'returns unauthorized' do
          @account.reload.features.anonymous_tickets.destroy
          post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence,
                                                    description: Faker::Lorem.sentence } }, format: :json
          expect(response).to have_http_status(:unauthorized)
        end
      end
      context 'create a business rules with content fields' do
        it 'create ticket with hidden content field' do
          @account.features.business_rules.create
          @account.business_rules.destroy_all
          field_name = Faker::Lorem.characters(number: 10)
          ::Account.current.ticket_fields.custom_content_fields.destroy_all
          content_field = FactoryBot.build(:ticket_field, name: '#{field_name}_#{@account.id}', label: field_name, label_in_portal: field_name,
                                                          field_type: 'custom_content', editable_in_portal: 1, field_options: { content_details: 'Hello World' })
          content_field.save!
          rule_data = { 'action_data': { 'action': [{ 'name': [content_field.name], 'property': 'hide' }] }, 'condition_data': { 'all': nil } }
          business_rule = FactoryBot.build(:business_rule, rule_data: rule_data, flags: 1)
          business_rule.save(validate: false)
          ticket_owner = create_dummy_customer
          log_in(ticket_owner)
          post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence,
                                                 description: Faker::Lorem.sentence } }, format: :json
          @account.features.business_rules.destroy
        end
      end
    end

    context 'when ticket created from mobile' do
      it 'sets ticket source as phone' do
        @user = create_dummy_customer
        log_in(@user)
        allow_any_instance_of(Support::V2::TicketsController).to receive(:is_native_mobile?).and_return(true)
        post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: @user.email,
                                                  description: Faker::Lorem.sentence, source: '3' } }, format: :json
        expect(response).to have_http_status(:created)
        expect(@account.tickets.find_by(display_id: parse_json(response)['id']).source).to be(TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone])
      end
    end

    context 'when account mode is MSP', account_mode: :msp do
      context 'when logged out' do
        let(:portal1) { create_portal }

        before do
          @account.features.anonymous_tickets.create
          allow(Portal).to receive(:current).and_return(portal1)
        end

        after { @account.features.anonymous_tickets.destroy }

        context 'when portal has single client' do
          let(:client_email_domain) { unique_test_email_domain('client') }
          let!(:client) { create_client(primary: false, support_portal_id: portal1.id, email_domains: client_email_domain) }
          let(:user_name) { Faker::Name.first_name }
          let(:user) { add_new_user(@account, { workspace_id: client.display_id, email: "#{user_name}@#{client_email_domain}", name: user_name }) }
          let(:contact_email) { user.email }

          context 'when client has domain restrictions' do
            before do
              user
              User.reset_current
              @account.user_sessions.find.destroy
            end

            context 'when contact email matches email domain' do
              context 'when contact email is an existing user' do
                it 'creates a ticket' do
                  post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence,
                                                            email: contact_email,
                                                            description: Faker::Lorem.sentence, workspace_id: client.display_id } }, format: :json
                  expect(response).to have_http_status(:created)
                  ticket_id = parsed_response['id']
                  expect(@account.tickets.find_by(display_id: ticket_id)).to be_truthy
                end
              end

              context 'when contact email is not an existing user' do
                let(:new_user_email) { "#{Faker::Name.first_name.downcase}@#{client_email_domain}" }

                it 'creates a ticket' do
                  post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence,
                                                            email: new_user_email,
                                                            description: Faker::Lorem.sentence, workspace_id: client.display_id } }, format: :json
                  expect(response).to have_http_status(:created)
                  ticket_id = parsed_response['id']
                  expect(@account.tickets.find_by(display_id: ticket_id)).to be_truthy
                end
              end
            end

            context 'when contact email does not match email domain' do
              let(:new_client_email_domain) { unique_test_email_domain('new-client') }
              let(:new_client) { create_client(primary: false, email_domains: new_client_email_domain) }
              let(:new_client_user_name) { Faker::Name.first_name }
              let(:new_user) { add_new_user(@account, { workspace_id: new_client.display_id, email: "#{new_client_user_name}@#{new_client_email_domain}", name: new_client_user_name }) }
              let(:contact_email) { new_user.email }

              before do
                new_user
                User.reset_current
                @account.user_sessions.find.destroy
              end

              context 'when user is an existing user' do
                it 'returns unprocessable_entity' do
                  post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence,
                                                            email: contact_email,
                                                            description: Faker::Lorem.sentence, workspace_id: client.display_id } }, format: :json
                  expect(response).to have_http_status(:unprocessable_entity)
                  expect(parsed_response['error']['requester'][0]).to eq('support_portal_invalid_contact')
                end
              end
            end
          end

          context 'when client does not have domain restrictions' do
            let!(:client_without_restriction) { create_client(primary: false, support_portal_id: portal1.id) }
            let(:client_without_restriction_user) { add_new_user(@account, { workspace_id: client_without_restriction.display_id, email: "#{Faker::Name.first_name}@#{unique_test_email_domain('unrestricted-user')}", name: Faker::Name.first_name }) }
            let(:contact_email) { client_without_restriction_user.email }

            before do
              client_without_restriction_user
              User.reset_current
              @account.user_sessions.find.destroy
            end

            context 'when contact email is an existing user' do
              it 'creates a ticket' do
                post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: contact_email, description: Faker::Lorem.sentence, workspace_id: client_without_restriction.display_id } }, format: :json
                expect(response).to have_http_status(:created)
                ticket_id = parsed_response['id']
                expect(@account.tickets.find_by(display_id: ticket_id)).to be_truthy
              end
            end

            context 'when contact email is not an existing user' do
              let(:contact_email) { Faker::Internet.email }

              it 'creates a ticket' do
                contact_email = Faker::Internet.email
                post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: contact_email, description: Faker::Lorem.sentence, workspace_id: client_without_restriction.display_id } }, format: :json
                expect(response).to have_http_status(:created)
                ticket_id = parsed_response['id']
                expect(@account.tickets.find_by(display_id: ticket_id)).to be_truthy
              end
            end

            context 'when contact matches domain of another client' do
              let(:another_client_email_domain) { unique_test_email_domain('another-client') }
              let(:another_client) { create_client(primary: false, support_portal_id: @account.main_portal.id, email_domains: another_client_email_domain) }
              let(:another_client_user_name) { Faker::Name.first_name }
              let(:another_client_user) { add_new_user(@account, { workspace_id: another_client.display_id, email: "#{another_client_user_name}@#{another_client_email_domain}", name: another_client_user_name }) }
              let(:contact_email) { another_client_user.email }

              before do
                another_client_user
                User.reset_current
                @account.user_sessions.find.destroy
              end

              it 'returns unprocessable_entity' do
                post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: contact_email, description: Faker::Lorem.sentence, workspace_id: nil } }, format: :json
                expect(response).to have_http_status(:unprocessable_entity)
                expect(parsed_response['error']['requester'][0]).to eq('support_portal_invalid_contact')
              end
            end
          end
        end

        context 'when portal has 2 clients' do
          context 'when one of the clients has domain restrictions' do
            let!(:client_with_restriction_email_domain) { unique_test_email_domain('restricted-client') }
            let!(:client_with_restriction) { create_client(primary: false, support_portal_id: portal1.id, email_domains: client_with_restriction_email_domain) }
            let!(:client_without_restriction) { create_client(primary: false, support_portal_id: portal1.id) }

            context 'when user email matches the domain restriction' do
              context 'when user is an existing user' do
                let(:user) { add_new_user(@account, { workspace_id: client_with_restriction.display_id, email: "#{Faker::Name.first_name}@#{client_with_restriction_email_domain}", name: Faker::Name.first_name }) }

                before do
                  user
                  User.reset_current
                end

                it 'creates a ticket' do
                  post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: user.email, description: Faker::Lorem.sentence, workspace_id: client_with_restriction.display_id } }, format: :json
                  expect(response).to have_http_status(:created)
                  ticket_id = parsed_response['id']
                  expect(@account.tickets.find_by(display_id: ticket_id)).to be_truthy
                  expect(parsed_response['workspace_id']).to eq(client_with_restriction.display_id)
                end
              end

              context 'when user is not an existing user' do
                let(:new_user_email) { "#{Faker::Name.first_name.downcase}@#{client_with_restriction_email_domain}" }

                it 'creates a ticket' do
                  post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: new_user_email, description: Faker::Lorem.sentence, workspace_id: client_with_restriction.display_id } }, format: :json
                  expect(response).to have_http_status(:created)
                  ticket_id = parsed_response['id']
                  expect(@account.tickets.find_by(display_id: ticket_id)).to be_truthy
                  expect(parsed_response['workspace_id']).to eq(client_with_restriction.display_id)
                end
              end
            end

            context 'when user email does not match the domain restriction' do
              context 'when user is an existing user' do
                let(:new_user) { add_new_user(@account, { workspace_id: client_without_restriction.display_id, email: "#{Faker::Name.first_name}@#{unique_test_email_domain('new-user')}", name: Faker::Name.first_name }) }

                before do
                  new_user
                  User.reset_current
                  @account.user_sessions.find.destroy
                end

                it 'creates ticket' do
                  post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: new_user.email, description: Faker::Lorem.sentence, workspace_id: client_without_restriction.display_id } }, format: :json
                  expect(response).to have_http_status(:created)
                  ticket_id = parsed_response['id']
                  expect(@account.tickets.find_by(display_id: ticket_id)).to be_truthy
                  expect(parsed_response['workspace_id']).to eq(client_without_restriction.display_id)
                end
              end

              context 'when user is not an existing user' do
                let(:new_user_email) { "#{Faker::Name.first_name.downcase}@#{unique_test_email_domain('new-user')}" }

                it 'creates ticket' do
                  post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: new_user_email, description: Faker::Lorem.sentence, workspace_id: client_without_restriction.display_id } }, format: :json
                  expect(response).to have_http_status(:created)
                  ticket_id = parsed_response['id']
                  expect(@account.tickets.find_by(display_id: ticket_id)).to be_truthy
                  expect(parsed_response['workspace_id']).to eq(client_without_restriction.display_id)
                end
              end
            end

            context 'when user email matches with domain restriction of another client' do
              let(:another_client_email_domain) { unique_test_email_domain('another-client') }
              let(:another_client) { create_client(primary: false, support_portal_id: @account.main_portal.id, email_domains: another_client_email_domain) }
              let(:another_client_user_name) { Faker::Name.first_name }
              let(:another_client_user) { add_new_user(@account, { workspace_id: another_client.display_id, email: "#{another_client_user_name}@#{another_client_email_domain}", name: another_client_user_name }) }

              before do
                another_client_user
                User.reset_current
                @account.user_sessions.find.destroy
              end

              it 'returns unprocessable_entity' do
                post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: another_client_user.email, description: Faker::Lorem.sentence, workspace_id: nil } }, format: :json
                expect(response).to have_http_status(:unprocessable_entity)
                expect(parsed_response['error']['requester'][0]).to eq('support_portal_invalid_contact')
              end
            end
          end

          context 'when both clients have domain restrictions' do
            let!(:client1_email_domain) { unique_test_email_domain('client1') }
            let!(:client1) { create_client(primary: false, support_portal_id: portal1.id, email_domains: client1_email_domain) }
            let!(:client2_email_domain) { unique_test_email_domain('client2') }
            let!(:client2) { create_client(primary: false, support_portal_id: portal1.id, email_domains: client2_email_domain) }

            context 'when user email matches the domain restriction of client1' do
              let(:user) { add_new_user(@account, { workspace_id: client1.display_id, email: "#{Faker::Name.first_name}@#{client1_email_domain}", name: Faker::Name.first_name }) }

              before do
                user
                User.reset_current
              end

              it 'creates a ticket in client1' do
                post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: user.email, description: Faker::Lorem.sentence, workspace_id: client1.display_id } }, format: :json
                expect(response).to have_http_status(:created)
                ticket_id = parsed_response['id']
                expect(@account.tickets.find_by(display_id: ticket_id)).to be_truthy
                expect(parsed_response['workspace_id']).to eq(client1.display_id)
              end
            end

            context 'when user email matches the domain restriction of client2' do
              let(:user) { add_new_user(@account, { workspace_id: client2.display_id, email: "#{Faker::Name.first_name}@#{client2_email_domain}", name: Faker::Name.first_name }) }

              before do
                user
                User.reset_current
                @account.user_sessions.find.destroy
              end

              it 'creates a ticket in client2' do
                post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: user.email, description: Faker::Lorem.sentence, workspace_id: client2.display_id } }, format: :json
                expect(response).to have_http_status(:created)
                ticket_id = parsed_response['id']
                expect(@account.tickets.find_by(display_id: ticket_id)).to be_truthy
                expect(parsed_response['workspace_id']).to eq(client2.display_id)
              end
            end

            context 'when user email does not match the domain restriction of either client' do
              let(:new_user_email) { "#{Faker::Name.first_name.downcase}@#{unique_test_email_domain('unmatched')}" }

              it 'returns unprocessable_entity' do
                post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: new_user_email, description: Faker::Lorem.sentence, workspace_id: nil } }, format: :json
                expect(response).to have_http_status(:unprocessable_entity)
                expect(parsed_response['error']['requester'][0]).to eq('support_portal_invalid_contact')
              end
            end

            context 'when user email matches the domain restriction of another client' do
              let(:another_client_email_domain) { unique_test_email_domain('another-client') }
              let(:another_client) { create_client(primary: false, support_portal_id: @account.main_portal.id, email_domains: another_client_email_domain) }
              let(:another_client_user_name) { Faker::Name.first_name }
              let(:another_client_user) { add_new_user(@account, { workspace_id: another_client.display_id, email: "#{another_client_user_name}@#{another_client_email_domain}", name: another_client_user_name }) }

              before do
                another_client_user
                User.reset_current
                @account.user_sessions.find.destroy
              end

              it 'returns unprocessable_entity' do
                post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: another_client_user.email, description: Faker::Lorem.sentence, workspace_id: client1.display_id } }, format: :json
                expect(response).to have_http_status(:unprocessable_entity)
                expect(parsed_response['error']['requester'][0]).to eq('support_portal_invalid_contact')
              end
            end
          end
        end

        context 'when portal has more than 2 clients' do
          let!(:client1_email_domain) { unique_test_email_domain('client1') }
          let!(:client1) { create_client(primary: false, support_portal_id: portal1.id, email_domains: client1_email_domain) }
          let!(:client2) { create_client(primary: false, support_portal_id: portal1.id) }
          let!(:client3) { create_client(primary: false, support_portal_id: portal1.id) }

          context 'when only 1 client has domain restrictions' do
            context 'when user email matches the domain restriction of client1' do
              let(:user) { add_new_user(@account, { workspace_id: client1.display_id, email: "#{Faker::Name.first_name}@#{client1_email_domain}", name: Faker::Name.first_name }) }

              before do
                user
                User.reset_current
                @account.user_sessions.find.destroy
              end

              it 'creates a ticket in client1' do
                post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: user.email, description: Faker::Lorem.sentence, workspace_id: client1.display_id } }, format: :json
                expect(response).to have_http_status(:created)
                ticket_id = parsed_response['id']
                expect(@account.tickets.find_by(display_id: ticket_id)).to be_truthy
                expect(parsed_response['workspace_id']).to eq(client1.display_id)
              end
            end

            context 'when user email does not match the domain restriction of client1' do
              let(:new_user_email) { "#{Faker::Name.first_name.downcase}@#{unique_test_email_domain('unmatched')}" }

              context 'when user does not exist in any of the domain less clients' do
                it 'creates ticket in default client' do
                  post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: new_user_email, description: Faker::Lorem.sentence, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }, format: :json
                  expect(response).to have_http_status(:created)
                  ticket_id = parsed_response['id']
                  expect(@account.tickets.find_by(display_id: ticket_id)).to be_truthy
                  expect(parsed_response['workspace_id']).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                end
              end

              context 'when user already exists in any client without domain' do
                let!(:client2_user) { add_new_user(@account, { workspace_id: client2.display_id, email: "#{Faker::Name.first_name}@#{unique_test_email_domain('client2-user')}", name: Faker::Name.first_name }) }

                it 'creates ticket in that particular client' do
                  post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: client2_user.email, description: Faker::Lorem.sentence, workspace_id: client2.display_id } }, format: :json
                  expect(response).to have_http_status(:created)
                  ticket_id = parsed_response['id']
                  expect(@account.tickets.find_by(display_id: ticket_id)).to be_truthy
                  expect(parsed_response['workspace_id']).to eq(client2.display_id)
                end
              end
            end

            context 'when user email matches the domain restriction of another client' do
              let(:another_client_email_domain) { unique_test_email_domain('another-client') }
              let(:another_client) { create_client(primary: false, support_portal_id: @account.main_portal.id, email_domains: another_client_email_domain) }
              let(:another_client_user_name) { Faker::Name.first_name }
              let(:another_client_user) { add_new_user(@account, { workspace_id: another_client.display_id, email: "#{another_client_user_name}@#{another_client_email_domain}", name: another_client_user_name }) }

              before do
                another_client_user
                User.reset_current
                @account.user_sessions.find.destroy
              end

              it 'returns unprocessable_entity' do
                post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: another_client_user.email, description: Faker::Lorem.sentence, workspace_id: nil } }, format: :json
                expect(response).to have_http_status(:unprocessable_entity)
                expect(parsed_response['error']['requester'][0]).to eq('support_portal_invalid_contact')
              end
            end
          end
        end

        context 'when workspace_id is not belonging to current portal' do
          let!(:client1_email_domain) { unique_test_email_domain('client1') }
          let!(:client1) { create_client(primary: false, support_portal_id: portal1.id, email_domains: client1_email_domain) }
          let!(:client2) { create_client(primary: false, support_portal_id: portal1.id) }
          let!(:client3) { create_client(primary: false) }

          context 'when user is valid' do
            let(:user) { add_new_user(@account, { workspace_id: client3.display_id, name: Faker::Name.first_name }) }

            before do
              user
              User.reset_current
              @account.user_sessions.find.destroy
            end

            it 'returns unprocessable_entity' do
              post :create, params: { helpdesk_ticket: { subject: Faker::Lorem.sentence, email: user.email, description: Faker::Lorem.sentence, workspace_id: client3.display_id } }, format: :json
              expect(response).to have_http_status(:unprocessable_entity)
              expect(parsed_response['error']['requester'][0]).to eq('support_portal_invalid_contact')
            end
          end
        end
      end
    end
  end

  # GET assets owned by users
  describe 'Associate Asset :' do
    before(:each) do
      @user = create_dummy_customer
      @user.config_items.destroy_all
      log_in(@user)
    end

    before(:each) do
      RequestStore.store.delete(:requester_portal_asset_type_fields)
    end

    context 'My Assets with asset association enhancement enabled' do
      before_all do
        @account.ci_types.hardware.ci_type_fields.where(field_type: 'custom_text').destroy_all
        @default_level_field = @account.ci_types.hardware.ci_type_fields.find_by(field_type: 'default_acquisition_date')
        @custom_level_field = create_ci_type_field({ ci_type_id: @account.ci_types.hardware.id, field_type: 'custom_text' })
        default_type_fields = @account.ci_types.hardware.ci_type_fields.where(field_type: Cmdb::AssetAssociationConfigFields::DEFAULT_TYPE_FIELDS)
        @asset_state = default_type_fields.detect { |fields| fields.field_type == 'default_asset_state' }
        @serial_number = default_type_fields.detect { |fields| fields.field_type == 'default_serial_number' }
        @asset_field_keys = %w[id display_id name asset_tag ci_type_name]
        acquisition_date = 1.year.from_now
        @level_field_attributes = { "#{@default_level_field.name}": acquisition_date, "#{@custom_level_field.name}": 'Test text' }.stringify_keys!
      end

      before(:each) do
        5.times { create_config_item(user_id: @user.id, ci_type_id: @account.ci_types.hardware.id, level_field_attributes: @level_field_attributes) }
      end

      let(:assets) { @user.config_items.order(display_id: 'desc') }

    end

    context 'My Assets, when cmdb feature not enabled' do
      it 'return forbidden' do
        @account.features.cmdb.destroy
        get :user_assets, format: :json
        expect(response).to have_http_status(:forbidden)
        @account.reload.features.cmdb.create
      end
    end
  end

  context '#new' do

    context 'when loading ticket fields for MSP account', account_mode: :msp do
      before do
        ::Helpdesk::TicketField.where(account_id: @account.id).each do |field|
          mapping = ::Helpdesk::TicketFieldWsMapping.find_by(
            position: field.position,
            field_id: field.id,
            workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
          )

          ::Helpdesk::TicketFieldWsMapping.create(
            position: field.position,
            field_id: field.id,
            workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
          ) unless mapping
        end
        ticket = create_ticket({ workspace_id: @account.msp_client.display_id })
        @user = ticket.requester
      end

      it 'loads fields when workspace_id is passed explicitly' do
        get :new, params: { workspace_id: Client::MSP_CLIENT_DISPLAY_ID }, format: :json
        expect(parsed_response.keys).to match_array(@new_ticket_keys)
        expect(response).to have_http_status(:ok)
      end

      it 'loads fields using current_user with no workspace_id and no member_workspaces' do
        @user.make_current
        get :new, format: :json
        expect(parsed_response.keys).to match_array(@new_ticket_keys)
        expect(response).to have_http_status(:ok)
      end

      it 'loads fields using current_user with no workspace_id and with member_workspaces' do
        @user.make_current
        @user.workspace_users.create(workspace_id: Client::MSP_CLIENT_DISPLAY_ID)
        get :new, format: :json
        expect(parsed_response.keys).to match_array(@new_ticket_keys)
        expect(response).to have_http_status(:ok)
      end

      context 'when default agent field is editable in portal' do
        before do
          @account.ticket_fields.find_by(field_type: 'default_agent').update(editable_in_portal: true)
        end

        it 'includes current user in the agent dropdown choices' do
          get :new, params: { workspace_id: Client::MSP_CLIENT_DISPLAY_ID }, format: :json
          expect(response).to have_http_status(:ok)
          default_agent_field = parsed_response['ticket_fields'].find { |field| field['field_type'] == 'default_agent' }
          expect(default_agent_field['choices']).to include([@agent.name, @agent.id])
        end

        context 'when msp_client_acl is enabled' do
          before do
            @account.enable_msp_client_acl!
          end

          after do
            @account.clear_msp_client_acl!
          end

          let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
          let(:client) { create_client }
          let(:it_supervisor_role) { @account.roles.find_by(name: Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME) }
          let!(:user) { add_agent(@account, { role: it_supervisor_role.id, user_roles_attributes: user_role_attributes }) }

          context 'when user has access to all clients' do
            let(:user_role_attributes) do
              [
                { role_id: it_supervisor_role.id, workspace_id: global_workspace_id },
              ]
            end

            it 'includes them in the agent dropdown choices' do
              get :new, params: { workspace_id: client.display_id }, format: :json
              expect(response).to have_http_status(:ok)
              default_agent_field = parsed_response['ticket_fields'].find { |field| field['field_type'] == 'default_agent' }
              expect(default_agent_field['choices']).to include([user.name, user.id])
            end
          end

          context 'when user has access to only one client' do
            let(:user_role_attributes) do
              [
                { role_id: it_supervisor_role.id, workspace_id: client.display_id },
              ]
            end

            it 'includes them in the agent dropdown choices' do
              get :new, params: { workspace_id: client.display_id }, format: :json
              expect(response).to have_http_status(:ok)
              default_agent_field = parsed_response['ticket_fields'].find { |field| field['field_type'] == 'default_agent' }
              expect(default_agent_field['choices']).to include([user.name, user.id])
            end
          end

          context 'when user has access to a different client' do
            let(:new_client) { create_client }

            let(:user_role_attributes) do
              [
                { role_id: it_supervisor_role.id, workspace_id: new_client.display_id },
              ]
            end

            it 'does not include them in the agent dropdown choices' do
              get :new, params: { workspace_id: client.display_id }, format: :json
              expect(response).to have_http_status(:ok)
              default_agent_field = parsed_response['ticket_fields'].find { |field| field['field_type'] == 'default_agent' }
              expect(default_agent_field['choices']).not_to include([user.name, user.id])
            end
          end
        end
      end

      context 'when default agent field is not editable in portal' do
        it 'does not include the agent field in the ticket fields response' do
          @account.ticket_fields.find_by(field_type: 'default_agent').update(editable_in_portal: false)
          get :new, params: { workspace_id: Client::MSP_CLIENT_DISPLAY_ID }, format: :json
          expect(response).to have_http_status(:ok)
          default_agent_field = parsed_response['ticket_fields'].find { |field| field['field_type'] == 'default_agent' }
          expect(default_agent_field).to be_nil
        end
      end
    end

    it 'load ticket field with single workspace' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      ::Helpdesk::TicketField.where(account_id: @account.id).each do |field|
        mapping = ::Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: 2)
        ::Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: 2) unless mapping
      end
      ticket = create_ticket({ workspace_id: 2 })

      get :new, format: :json
      expect(parse_json(response).keys).to match_array(@new_ticket_keys)
      expect(response).to have_http_status(:ok)
    ensure
      ticket&.destroy
    end

    it 'loads the ticket field' do
      allow_any_instance_of(::Workspace).to receive(:priority_matrix_values_from_cache).and_return(::Account.current.priority_matrix_values_from_cache)
      ::Helpdesk::TicketField.where(account_id: @account.id).each do |field|
        mapping = ::Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: @account.workspaces.primary_workspace&.display_id)
        ::Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: @account.workspaces.primary_workspace&.display_id) unless mapping
      end
      ticket = create_ticket({ workspace_id: @account.workspaces.primary_workspace&.display_id })

      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      allow_any_instance_of(::Account).to receive(:global_workspace_from_cache).and_return(@account)
      get :new, format: :json
      expect(parse_json(response).keys).to match_array(@new_ticket_keys)
      expect(response).to have_http_status(:ok)
    ensure
      ticket.destroy if ticket
    end

    context 'when user does not have access to multiple workspaces' do
      it 'does not load the workspace field' do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        allow_any_instance_of(::Account).to receive(:ticket_fields_from_cache).and_return(@account.ticket_fields)
        ws_info = {
          workspace_info: [
            { workspace_id: Workspace.primary_workspace.display_id, observer_of: [], member_of: [], roles: [] },
          ],
        }
        draft_ws_member = add_test_esm_agent(@account, ws_info)
        draft_ws_member.make_current
        allow(User).to(receive(:current).and_return(draft_ws_member))
        get :new, format: :json
        expect(parse_json(response).keys).not_to include('workspace_field')
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when user has access to multiple workspaces' do
      it 'loads the workspace field' do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
        allow_any_instance_of(::Account).to receive(:ticket_fields_from_cache).and_return(@account.ticket_fields)
        draft_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:draft])
        ws_info = {
          workspace_info: [
            { workspace_id: draft_workspace.display_id, observer_of: [], member_of: [], roles: [] },
          ],
        }
        draft_ws_member = add_test_esm_agent(@account, ws_info)
        draft_ws_member.make_current
        allow(User).to(receive(:current).and_return(draft_ws_member))
        get :new, format: :json
        expect(parse_json(response).keys).to include('workspace_field')
        expect(response).to have_http_status(:ok)
      end
    end
  end

  context 'when workspace_id is passed in params and workspace field is not editable' do
    it 'throws 403 forbidden error' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      create_ticket_workspace_default_field
      get :new, params: { workspace_id: 3 }, format: :json
      expect(response).to have_http_status(:forbidden)
    end
  end

  context 'when workspace_id is equal to primary workspace id' do
    it 'loads the ticket field and returns 200 response' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      get :new, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :json
      expect(response).to have_http_status(:no_content)
    end
  end

  describe '#new' do
    context 'when anonymous_tickets is enabled' do
      it 'loads the ticket field' do
        @account.reload.features.anonymous_tickets.create
        get :new, format: :json
        expect(parse_json(response).keys).to match_array(@new_ticket_keys)
        expect(response).to have_http_status(:ok)
      end
    end
    context 'when anonymous_tickets is disabled' do
      it 'returns unauthorized' do
        @account.reload.features.anonymous_tickets.destroy
        get :new, format: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe '#business_rules' do
    context 'when business rules enabled' do
      it 'responds with rule details' do
        @account.features.business_rules.create
        log_in create_dummy_customer
        get :business_rules, params: { form_type: 'new_form' }, format: :json
        expect(response).to have_http_status(:ok)
        expect(parse_json(response).keys).to match_array(@business_rules_key)
        @account.features.business_rules.destroy
      end
    end

    context 'with workspace scenarios' do
      let(:workspace) { create_workspace }
      let(:user) { create_dummy_customer }
      before do
        @account.features.business_rules.create
        log_in user
      end

      after do
        @account.features.business_rules.destroy
      end

      it 'includes workspace data when found' do
        get :business_rules, params: { form_type: 'new_form', workspace_id: workspace.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        response_data = parse_json(response)
        expect(response_data['workspace']).to be_present
      end

      it 'includes empty workspace when not found' do
        get :business_rules, params: { form_type: 'new_form', workspace_id: 99999 }, format: :json
        expect(response).to have_http_status(:ok)
        response_data = parse_json(response)
        expect(response_data['workspace']).to eq({})
      end
    end

    context 'with portal scenarios' do
      let(:user) { create_dummy_customer }
      before do
        @account.features.business_rules.create
        log_in user
      end

      after do
        @account.features.business_rules.destroy
      end

      it 'covers safe navigation when main_portal_from_cache is nil' do
        portal = create_portal
        allow(controller).to receive(:current_portal).and_return(portal)
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:main_portal_from_cache).and_return(nil)

        get :business_rules, params: { form_type: 'new_form' }, format: :json

        expect(response).to have_http_status(:ok)
        response_data = parse_json(response)
        expect(response_data['systemData']['portal']).to eq(portal.id.to_s)
      end

      it 'covers safe navigation when current_portal is nil' do
        # Mock current_portal to return nil directly
        allow(controller).to receive(:current_portal).and_return(nil)
        allow(nil).to receive(:make_current)
        allow(nil).to receive(:try_it_out?).and_return(false)

        get :business_rules, params: { form_type: 'new_form' }, format: :json

        expect(response).to have_http_status(:ok)
        response_data = parse_json(response)
        expect(response_data['systemData']['portal']).to eq('')
      end
    end
  end

  describe '#update' do
    context 'when logged in' do
      context 'when ticket is found' do
        it 'updates a ticket' do
          ticket_owner = create_dummy_customer
          ticket = create_ticket(requester_id: ticket_owner.id,
                                 status: ::Ticket::TicketField::TicketStatus::PENDING)
          log_in(ticket_owner)
          put :update, params: { id: ticket.display_id, helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::RESOLVED } }, format: :json
          expect(response).to have_http_status(:ok)
        end
        it 'updates a ticket with date time field' do
          ticket_owner = create_dummy_customer
          log_in(ticket_owner)
          date_field = create_custom_field('test_tkt_custom_dateonly_field', 'date', { date_only: false })
          ticket = create_ticket(requester_id: ticket_owner.id,
                                 status: ::Ticket::TicketField::TicketStatus::PENDING)
          date = 2.business_days.from_now
          put :update, params: { id: ticket.display_id, helpdesk_ticket: { custom_field: { "#{date_field.name}_date" => date } } }, format: :json
          ticket = account.tickets.find(ticket.id)
          expect(response).to have_http_status(:ok)
          expect(ticket.custom_field[date_field.name].to_time.strftime('%Y-%m-%d')).to eql(date.strftime('%Y-%m-%d'))
        ensure
          date_field&.destroy
          ticket&.destroy
        end
        it 'updates a ticket with dependent field' do
          ticket_owner = create_dummy_customer
          log_in(ticket_owner)
          primary_ws = Workspace.primary_workspace
          primary_ws.clear_ticket_fields_from_cache
          options = {}
          options[:field_choices] = [
            { 'label' => 'choice 1', 'position' => '0', 'nested_options' => [
              { 'label' => 'sub choice 1',
                'position' => '0',
                'nested_options' => [{ 'label' => 'item choice 1', 'position' => '0' }] },
            ] },
            { 'label' => 'choice 2', 'position' => '0', 'nested_options' => [
              { 'label' => 'sub choice 1',
               'position' => '0',
               'nested_options' => [{ 'label' => 'item choice 1', 'position' => '0' }] },
            ] },
          ]
          dependent_tkt_field = create_dependent_custom_field(%w(category_1 sub_category_1 item_category_1), options, primary_ws.id)
          level_1_name = dependent_tkt_field.name
          level_2_name = dependent_tkt_field.nested_fields.first.name
          level_3_name = dependent_tkt_field.nested_fields.last.name
          ticket = create_ticket(requester_id: ticket_owner.id,
                                 status: ::Ticket::TicketField::TicketStatus::PENDING)
          custom_field_params = { level_1_name => 'choice 1', level_2_name => 'sub choice 1', level_3_name => 'item choice 1' }
          put :update, params: { id: ticket.display_id, helpdesk_ticket: { custom_field: custom_field_params } }, format: :json
          ticket = account.tickets.find(ticket.id)
          expect(response).to have_http_status(:ok)
          expect(ticket.custom_field[level_1_name]).to eql(custom_field_params[level_1_name])
          expect(ticket.custom_field[level_2_name]).to eql(custom_field_params[level_2_name])
          expect(ticket.custom_field[level_3_name]).to eql(custom_field_params[level_3_name])
        ensure
          dependent_tkt_field&.destroy
          ticket&.destroy
        end
        it 'should return 422 status response instead of 500 when sending params as empty' do
          ticket_owner = create_dummy_customer
          ticket = create_ticket(requester_id: ticket_owner.id,
                                 status: ::Ticket::TicketField::TicketStatus::PENDING)
          log_in(ticket_owner)
          put :update, params: { id: ticket.display_id }, format: :json
          expect(response.status).to eq(422)
        end
        context 'when business rule validation fails ' do
          it 'responds with error' do
            ::Account.current.features.business_rules.create
            ::Account.current.business_rules.destroy_all
            rule_data = { 'action_data': { 'action': [{ 'name': ['category'], 'property': 'mandate' }] }, 'condition_data': { 'all': nil } }
            business_rule = FactoryBot.build(:business_rule, rule_data: rule_data, flags: 1)
            business_rule.save(validate: false)
            ticket_owner = create_dummy_customer
            ticket = create_ticket(requester_id: ticket_owner.id,
                                   status: ::Ticket::TicketField::TicketStatus::PENDING)
            ticket.category = nil
            ticket.save!
            log_in(ticket_owner)
            allow_any_instance_of(Helpdesk::Ticket).to receive(:errors).and_return({ business_rules: ['Business Rules voilates - category is mandatory'] })
            allow_any_instance_of(Support::V2::TicketsController).to receive(:business_rules_enabled?).and_return(true)
            put :update, params: { id: ticket.display_id, helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::RESOLVED } }, format: :json
            expect(response).to have_http_status(:unprocessable_entity)
          end
        end
      end
      context 'when ticket is not found' do
        it 'returns not found' do
          log_in(create_dummy_customer)
          put :update, params: { id: -1, helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::RESOLVED } }, format: :json
          expect(response).to have_http_status(:not_found)
        end
      end
      context 'when ticket save fails' do
        it 'returns unprocessable_entity' do
          ticket_owner = create_dummy_customer
          ticket = create_ticket(requester_id: ticket_owner.id,
                                 status: ::Ticket::TicketField::TicketStatus::PENDING)
          log_in(ticket_owner)
          allow_any_instance_of(Helpdesk::Ticket).to receive(:save).and_return(false)
          put :update, params: { id: ticket.display_id, helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::RESOLVED } }, format: :json
          expect(response).to have_http_status(:unprocessable_entity)
        end
      end
    end
    context 'when logged out' do
      it 'returns unauthorized' do
        put :update, params: { id: -1, helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::RESOLVED } }, format: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe '#parent' do
    context 'when ticket is a child,' do
      it 'returns its parent' do
        ticket_owner = create_dummy_customer
        parent = create_ticket(requester_id: ticket_owner.id, status: ::Ticket::TicketField::TicketStatus::PENDING)
        child = create_ticket(requester_id: ticket_owner.id, status: ::Ticket::TicketField::TicketStatus::PENDING)
        parent.minor_tickets_association.build(minor_ticket_id: child.id).save!
        log_in(ticket_owner)
        get :parent, params: { id: child.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(parse_json(response).keys).to match_array(@association_keys)
      end
    end
  end

  describe '#children' do
    context 'when ticket is parent,' do
      it 'returns its children' do
        ticket_owner = create_dummy_customer
        parent = create_ticket(requester_id: ticket_owner.id, status: ::Ticket::TicketField::TicketStatus::PENDING)
        2.times do
          child = create_ticket(requester_id: ticket_owner.id, status: ::Ticket::TicketField::TicketStatus::PENDING)
          parent.minor_tickets_association.build(minor_ticket_id: child.id).save!
        end
        log_in(ticket_owner)
        get :children, params: { id: parent.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(parse_json(response).first.keys).to match_array(@association_keys)
      end
    end
  end

  describe 'with restricted group' do
    before_all do
      @group_role = create_ticket_group_role
      @account.features.secret_groups.create
      @first_department, @second_department = create_itil_department, create_itil_department
      @restricted_group_agent = add_agent(@account, { role: @group_role.id, department_head: true, department_users_attributes: { department_id: @first_department.id } })
      @non_restricted_group_agent = add_agent(@account, { department_head: true, department_users_attributes: { department_id: @first_department.id } })
      @restricted_group = create_group_with_agents(@account, restricted: true, agent_list: [@restricted_group_agent.id], leader_list: [@restricted_group_agent.id])
      @restricted_not_part = create_group_with_agents(@account, restricted: true, agent_list: [@restricted_group_agent.id], leader_list: [@restricted_group_agent.id])
      @non_restricted_group = create_group_with_agents(@account, { restricted: false, agent_list: [@non_restricted_group_agent.id] })
      @first_department_restricted_group_ticket = create_ticket({ department_id: @first_department.id }, @restricted_group)
      @first_department_unrestricted_group_ticket = create_ticket({ department_id: @first_department.id }, @non_restricted_group)
      @first_department_ungrouped_ticket = create_ticket({ department_id: @first_department.id })
      @first_dept_req = add_new_user(@account, { active: true, department_head: true, department_users_attributes: { department_id: @first_department.id } })
      @second_dept_req = add_new_user(@account, { active: true, department_head: true, department_users_attributes: { department_id: @second_department.id } })
      @first_dept_restricted_not_part_of_ticket = create_ticket({ requester_id: @restricted_group_agent.id, department_id: @first_department.id }, @restricted_not_part)
    end

    context('index') do
      it 'should list tickets from restricted groups if the agent is part of the restricted group' do
        log_in(@restricted_group_agent)
        get :index, format: :json, params: { requested_by: ::Ticket::TicketsFilter::REQUESTED_BY_ALL }
        expected_tickets = [@first_department_restricted_group_ticket.id, @first_dept_restricted_not_part_of_ticket.id, @first_department_unrestricted_group_ticket.id, @first_department_ungrouped_ticket.id]
        expect(assigns[:tickets][:list].map(&:id)).to match_array(expected_tickets)
      end

      it 'should handle coverage for cases for secret groups index optimization' do
        log_in(@restricted_group_agent)
        allow_any_instance_of(::Account).to receive(:mee_secret_groups_index_optimization?).and_return(true)
        allow_any_instance_of(::Account).to receive(:msp_account?).and_return(true)
        allow_any_instance_of(::Account).to receive(:secret_groups_enabled?).and_return(true)
        get :index, format: :json, params: { requested_by: ::Ticket::TicketsFilter::REQUESTED_BY_ALL }
        expected_tickets = [@first_department_restricted_group_ticket.id, @first_dept_restricted_not_part_of_ticket.id, @first_department_unrestricted_group_ticket.id, @first_department_ungrouped_ticket.id]
        expect(assigns[:tickets][:list].map(&:id)).to match_array(expected_tickets)
      end

      it 'should list tickets from restricted groups if the agent is part of the restricted group' do
        log_in(@second_dept_req)
        restricted_ticket = create_ticket({ requester_id: @second_dept_req.id, department_id: @second_department.id }, @restricted_group)
        get :index, format: :json, params: { requested_by: ::Ticket::TicketsFilter::REQUESTED_BY_ALL }
        expect(assigns[:tickets][:list].map(&:id)).to match_array([restricted_ticket.id])
      end

    end

    context('show') do
      it 'should not show ticket from restricted groups if agent is not part of restricted group' do
        ticket = @first_department_restricted_group_ticket
        customer = add_new_user(@account)
        deny = ->(user, tkt) { user&.id == customer.id && tkt.respond_to?(:id) && tkt.id == ticket.id }
        allow_any_instance_of(User).to receive(:has_customer_ticket_permission?).and_wrap_original do |m, tkt|
          deny.call(m.receiver, tkt) ? false : m.call(tkt)
        end
        log_in(customer)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:forbidden)
      end

      it 'should show ticket from restricted group if agent is part of the restricted group' do
        log_in(@restricted_group_agent)
        get :show, params: { id: @first_department_restricted_group_ticket.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(assigns(:ticket).id).to eq(@first_department_restricted_group_ticket.id)
      end

      it 'should not show ticket from restricted groups if requester has can_see_associated_permissions' do
        ticket = @first_department_restricted_group_ticket
        user = @second_dept_req
        deny = ->(u, tkt) { u&.id == user.id && tkt.respond_to?(:id) && tkt.id == ticket.id }
        allow_any_instance_of(User).to receive(:has_customer_ticket_permission?).and_wrap_original do |m, tkt|
          deny.call(m.receiver, tkt) ? false : m.call(tkt)
        end
        log_in(user)
        get :show, params: { id: ticket.display_id }, format: :json
        expect(response).to have_http_status(:forbidden)
      end

      it 'should show tickets from restricted groups if created by the the requester' do
        stub_v2
        created_ticket = create_ticket({ requester_id: @first_dept_req.id, department_id: @first_department.id }, @restricted_group)
        create_ticket_workspace_default_field
        log_in(@first_dept_req)
        get :show, params: { id: created_ticket.display_id }, format: :html
        expect(response).to have_http_status(:ok)
        expect(assigns(:ticket).id).to eq(created_ticket.id)
      end

      it 'should show tickets from associated departments requester in non restricted groups' do
        stub_v2
        created_ticket = create_ticket({ department_id: @first_department.id }, @non_restricted_group)
        log_in(@first_dept_req)
        get :show, params: { id: created_ticket.display_id }, format: :html
        response.should_not redirect_to support_login_path
        expect(assigns(:ticket).id).to eq(created_ticket.id)
      end

      it 'should show ticket from restricted groups if requester has can_see_associated_permissions' do
        stub_v2
        ticket = @first_department_restricted_group_ticket
        user = @second_dept_req
        deny = ->(u, tkt) { u&.id == user.id && tkt.respond_to?(:id) && tkt.id == ticket.id }
        allow_any_instance_of(User).to receive(:has_customer_ticket_permission?).and_wrap_original do |m, tkt|
          deny.call(m.receiver, tkt) ? false : m.call(tkt)
        end
        log_in(user)
        get :show, params: { id: ticket.display_id }, format: :html
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  context '#export' do
    it 'responds tickets with workspace meta to render workspace fields' do
      workspace = @account.workspaces.create({ name: 'IT', account_id: @account.id, display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1 })
      ::Helpdesk::TicketField.where(account_id: @account.id).each do |field|
        mapping = ::Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: @account.workspaces.primary_workspace&.display_id)
        ::Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: @account.workspaces.primary_workspace&.display_id) unless mapping
      end
      ticket = create_ticket({ workspace_id: @account.workspaces.primary_workspace&.display_id })
      log_in(ticket.requester)

      get 'index', params: { page: 1, wf_filter: 'open_or_pending' }, format: :json
      expect(response).to have_http_status(:ok)
      json = parse_json(response)
      expect(json['workspaces']).to be_present
      expect(json['workspaces']).to match_array([@account.workspaces.primary_workspace&.display_id])
    ensure
      ticket&.destroy
      workspace&.destroy
    end
  end

  describe '#validate_workspace_id' do
    let(:workspace) { @account.workspaces.create({ name: 'IT', account_id: @account.id, display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1 }) }
    let(:draft_workspace) { @account.workspaces.create({ name: 'HR', account_id: @account.id, display_id: 3, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1 }) }

    before do
      @user = create_dummy_customer
      log_in(@user)
    end

    describe 'POST #create' do
      context 'when workspace_id is present and valid' do
        it 'should create a new ticket' do
          begin
            now = (Time.now.to_f * 1000).to_i
            post :create, params: { helpdesk_ticket: { workspace_id: 2, email: @user.email,
                                                      subject: "New Ticket #{now}",
                                                      description: 'Test description' } }, format: :json
            expect(response).to have_http_status(:created)
          end
        end

        it 'return error if workspace is in draft state' do
          workspace = Workspace.new(id: 2, display_id: 3, primary: 0, name: 'HR', restricted: false, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:it])
          allow_any_instance_of(::Account).to receive(:workspaces_from_cache_by_display_ids[3]).and_return(workspace)
          post :create, params: { helpdesk_ticket: { workspace_id: 3, subject: 'Test', email: @user.email, description: 'Test description' } }, format: :json
          expect(response).to have_http_status(:unprocessable_entity)
        end

        it 'should create ticket in draft workspace if agent is a draft workspace member' do
          @draft_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:draft])
          ws_info = {
            workspace_info: [
              { workspace_id: @draft_workspace.display_id, observer_of: [], member_of: [], roles: [] },
            ],
          }
          @draft_ws_member = add_test_esm_agent(@account, ws_info)
          @draft_ws_member.make_current
          allow(User).to(receive(:current).and_return(@draft_ws_member))
          post :create, params: { helpdesk_ticket: { workspace_id: @draft_workspace.display_id, subject: 'Test', email: @draft_ws_member.email, description: 'Test description' } }, format: :json
          expect(response).to have_http_status(:created)
        end
      end

      context 'when workspace_id is invalid' do
        it 'return error when workspace_id is invalid' do
          post :create, params: { helpdesk_ticket: { workspace_id: 'invalid', subject: 'Test', email: @user.email, description: 'Test description' } }, format: :json
          expect(response).to have_http_status(:unprocessable_entity)
        end
      end

      context 'when workspace does not exist' do
        it 'returns an error' do
          allow_any_instance_of(::Account).to receive(:workspaces_from_cache_by_display_ids[6]).and_return(nil)
          post :create, params: { helpdesk_ticket: { workspace_id: 6, subject: 'Test', email: @user.email, description: 'Test description' } }, format: :json
          expect(response).to have_http_status(:unprocessable_entity)
        end
      end

      context 'when account mode is MSP', account_mode: :msp do
        context 'when contact belongs to given client' do
          let(:client) { create_client(primary: false) }
          let(:user) { add_new_user(@account, { workspace_id: client.display_id, ticket_workspace_head: true }) }

          before { login_as(user) }

          it 'should create a new ticket' do
            post :create, params: { helpdesk_ticket: { email: user.email, subject: Faker::Lorem.word, description: Faker::Lorem.sentence } }, format: :json
            expect(response).to have_http_status(:created)
          end
        end

        context 'when contact does not belong to the client' do
          let(:client1) { create_client(primary: false) }
          let(:client2) { create_client(primary: false) }
          let(:client1_user) { add_new_user(@account, { workspace_id: client1.display_id }) }
          let(:client2_user) { add_new_user(@account, { workspace_id: client2.display_id, ticket_workspace_head: true }) }

          before do
            client2.make_current
            login_as(client2_user)
          end

          it 'should not create a new ticket' do
            post :create, params: { helpdesk_ticket: { email: client1_user.email, subject: Faker::Lorem.word, description: Faker::Lorem.sentence } }, format: :json
            expect(response).to have_http_status(:unprocessable_entity)
            expect(parsed_response['error']['requester']).to include('support_portal_invalid_contact')
          end
        end

        context 'when invalid workspace_id is provided' do
          let(:client1) { create_client(primary: false, state: Workspace::WORKSPACE_STATE[:inactive]) }
          let(:client1_user) { add_new_user(@account, { workspace_id: client1.display_id }) }

          it 'should not create a new ticket' do
            post :create, params: { helpdesk_ticket: { workspace_id: client1.display_id, email: client1_user.email, subject: Faker::Lorem.word, description: Faker::Lorem.sentence } }, format: :json
            expect(response).to have_http_status(:unprocessable_entity)
            expect(parsed_response['error']['mandatory']).to include('Please specify a valid client ID.')
          end
        end
      end
    end
  end
  describe '#day_pass_revamp' do
    context 'when day pass revamp is enabled' do
      it 'should redirect to agents portal if day pass is consumed' do
        allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(true)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:accessible_in_helpdesk?).and_return(true)
        @user = create_dummy_customer
        log_in(@user)
        ticket = create_ticket
        get :show, params: { id: ticket.display_id }, format: :html
        expect(response.body).to include('redirected')
      end
      it 'should show support portal if day pass is not consumed' do
        allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:accessible_in_helpdesk?).and_return(true)
        @user = create_dummy_customer
        log_in(@user)
        ticket = create_ticket
        get :show, params: { id: ticket.display_id }, format: :html
        expect(response.body).not_to include('redirected')
      end
    end
  end

  context 'create a business rules with disabled fields' do
    it 'Update date custom field with BR enabled for disabled decimal field' do
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:set_priority_matrix).and_return(true))
      workspace = @account.workspaces.create({ name: 'IT', account_id: @account.id, display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1 })
      ticket = create_ticket({ workspace_id: workspace.display_id })
      workspace.make_current
      field = create_custom_field(Faker::Lorem.word, 'decimal')
      put :update, params: { id: ticket.display_id, helpdesk_ticket: { custom_field: { "#{field.name}" => 87678.6 } } }, format: :json
      @account.features.business_rules.create
      @account.business_rules.destroy_all
      workspace.make_current
      date_field = create_custom_field(Faker::Lorem.word, 'date', { date_only: false })
      rule_data = { 'action_data': { 'action': [{ 'name': [field.name], 'property': 'disable' }] }, 'condition_data': { 'all': nil } }
      business_rule = FactoryBot.build(:business_rule, rule_data: rule_data, flags: 1, module_type: 1, form_type: 2, rule_type: 3)
      business_rule.save(validate: false)
      put :update, params: { id: ticket.display_id, helpdesk_ticket: { custom_field: { "#{date_field.name}_date" => 2.business_days.from_now } } }, format: :json
      allow_any_instance_of(Helpdesk::Ticket).to(receive(field.name).and_return(87678.6))
      put :update, params: { id: ticket.display_id, helpdesk_ticket: { custom_field: { "#{date_field.name}_date" => 2.business_days.from_now } } }, format: :json
      expect(response).to have_http_status(:ok)
      @account.features.business_rules.destroy
    end

    it 'Update date custom field with BR enabled for disabled text field' do
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:set_priority_matrix).and_return(true))
      workspace = @account.workspaces.create({ name: 'IT', account_id: @account.id, display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1 })
      ticket = create_ticket({ workspace_id: workspace.display_id })
      workspace.make_current
      field = create_custom_field(Faker::Lorem.word, 'text')
      put :update, params: { id: ticket.display_id, helpdesk_ticket: { custom_field: { "#{field.name}" => Faker::Lorem.word } } }, format: :json
      @account.features.business_rules.create
      @account.business_rules.destroy_all
      workspace.make_current
      date_field = create_custom_field(Faker::Lorem.word, 'date', { date_only: false })
      rule_data = { 'action_data': { 'action': [{ 'name': [field.name], 'property': 'disable' }] }, 'condition_data': { 'all': nil } }
      business_rule = FactoryBot.build(:business_rule, rule_data: rule_data, flags: 1, module_type: 1, form_type: 2, rule_type: 3)
      business_rule.save(validate: false)
      allow_any_instance_of(BusinessRules::Executor::Ticket).to(receive(:load_field_props).and_return(nil))
      put :update, params: { id: ticket.display_id, helpdesk_ticket: { custom_field: { "#{date_field.name}_date" => 2.business_days.from_now } } }, format: :json
      expect(response).to have_http_status(:ok)
      @account.features.business_rules.destroy
    end
  end

  context '# csat response' do
    it 'should load survey response from survey serv' do
      ticket = create_ticket
      create_csat_survey_result(ticket)
      log_in(ticket.requester)
      allow_any_instance_of(Csat::Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: { survey: {}, response: {} }))
      get :csat_response, params: { id: ticket.display_id, result_id: ticket.survey_results.last.id }, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'should not load survey response from survey serv' do
      ticket = create_ticket
      create_csat_survey_result(ticket)
      log_in(ticket.requester)
      allow_any_instance_of(Csat::Proxy).to receive(:call).and_return(fd_response_builder(status: 400, body: { success: false }))
      get :csat_response, params: { id: ticket.display_id, result_id: ticket.survey_results.last.id }, format: :json
      expect(response).to have_http_status(:ok)
      expect(parsed_response['success']).to be_falsey
    end

    it 'should not load survey response from survey serv when invalid survey reuslt is sent' do
      ticket = create_ticket
      create_csat_survey_result(ticket)
      log_in(ticket.requester)
      get :csat_response, params: { id: ticket.display_id, result_id: Time.now.to_i }, format: :json
      expect(response).to have_http_status(404)
    end

    it 'should not load survey response when requester is not valid' do
      ticket = create_ticket
      create_csat_survey_result(ticket)
      user = add_new_user(@account)
      log_in(user)
      get :csat_response, params: { id: ticket.display_id, result_id: ticket.survey_results.last.id }, format: :json
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'requested item attachment cases' do
    before_all do
      create_ticket_workspace_default_field
    end

    let(:category) { @account.catalog_categories.first || create_service_category }
    let(:service_item) { create_service_item(category.id) }

    context 'itsm_sr_item_attachment enabled' do
      before(:each) do
        allow_any_instance_of(::Account).to receive(:itsm_sr_item_attachment?).and_return(true)
      end
      context 'mobile cases' do
        before(:each) do
          allow_any_instance_of(Support::V2::TicketsController).to receive(:is_native_mobile?).and_return(true)
        end
        it 'should not return requested item attachment at the ticket level' do
          service_request = create_service_request(requester_id: @user.id)
          req_item = create_catalog_requested_item(service_request.id, service_item.id, 1)
          req_item.attachments << build_attachment
          req_item.save!
          log_in(@user)
          get :show, params: { id: service_request.display_id, request_item_attachments: false }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['ticket']['attachments']).to be_empty
          expect(parsed_response['ticket']['requested_catalog_items'].first['attachments']).to be_present
        ensure
          service_request.destroy
        end
      end
    end
  end

  describe 'POST #create for MSP' do
    before do
      @user = create_dummy_customer
      log_in(@user)
    end

    describe '#validate_contact_and_client for msp' do
      before do
        allow_any_instance_of(::Account).to receive(:msp?).and_return(true)
        allow_any_instance_of(::Account).to receive(:mode).and_return('msp')
      end

      it 'returns an invalid_contact response' do
        deactivated_user = add_new_user(@account)
        allow(deactivated_user).to receive(:deactivated_requester?).and_return(true)
        now = (Time.now.to_f * 1000).to_i
        post :create, params: { helpdesk_ticket: { workspace_id: 2, email: deactivated_user.email,
                                                  subject: "New Ticket #{now}",
                                                  description: 'Test description' } }, format: :json
        expect(response.body).to include('support_portal_invalid_contact')
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  def unique_test_email_domain(prefix = 'test')
    "#{prefix}-#{SecureRandom.hex(8)}.example.com"
  end

  def create_portal(portal_url = "#{Faker::Internet.domain_name}.com")
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    portal = Portal.new({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: portal_url })
    portal.save!
    portal.reload
  end

  describe '#workspace_data' do
    let(:controller) { described_class.new }
    let(:workspace) { create_workspace }
    let(:display_id) { workspace.display_id }

    before do
      allow(controller).to receive(:current_account).and_return(@account)
    end

    it 'should return the workspace by display_id' do
      expect(@account.workspaces).to receive(:find_by).with(display_id: display_id).and_return(workspace)

      result = controller.send(:workspace_data, display_id)
      expect(result).to eq(workspace)
    end

    it 'should return nil when workspace is not found' do
      allow(@account.workspaces).to receive(:find_by).with(display_id: display_id).and_return(nil)

      result = controller.send(:workspace_data, display_id)
      expect(result).to be_nil
    end

    it 'should work with string display_id' do
      string_display_id = display_id.to_s
      expect(@account.workspaces).to receive(:find_by).with(display_id: string_display_id).and_return(workspace)

      result = controller.send(:workspace_data, string_display_id)
      expect(result).to eq(workspace)
    end

    it 'should work with integer display_id' do
      integer_display_id = display_id.to_i
      expect(@account.workspaces).to receive(:find_by).with(display_id: integer_display_id).and_return(workspace)

      result = controller.send(:workspace_data, integer_display_id)
      expect(result).to eq(workspace)
    end
  end
end
