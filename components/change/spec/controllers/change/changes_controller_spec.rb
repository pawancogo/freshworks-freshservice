# frozen_string_literal: true
require_relative('../../../spec/spec_helper')
require("#{Rails.root}/spec/support/itil/admin_helper.rb")
require_relative('../../../spec/spec_helper')
require(Rails.root.join('components/itil/spec/helpers/itil/pcr_advanced_export_helper.rb'))
require_relative 'shared_examples_changes_controller_spec.rb'

RSpec.describe Change::ChangesController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }
  include(Change::ChangesTestHelper)
  include(JsonPattern)
  include(Itil::AdminHelper)
  include(StateFlowsHelper)
  include(SearchStubHelper)
  include(AttachmentHelper)
  include(Cmdb::CmdbTestHelper)
  include(WorkloadHelper)
  include WorkspaceHelper
  include ::WorkspacesHelper
  include Itil::AdminHelper
  include ::Itil::ItilModuleHelper
  include ::Itil::ProblemHelper
  include ::Itil::ReleaseHelper
  include Itil::ChangeHelper
  include ::TicketHelper
  include AccountHelper
  include Itil::ModulesAssociationHelper
  include StateFlowHelper
  include ::Itil::FilterHelper
  include ::Itil::PcrAdvancedExportHelper
  include Itil::ApprovalsMicroserviceHelper
  include ::Utils::Freshquery
  include ::Itil::BoLegoHelper
  include BusinessRulesHelper

  let_it_be(:change_access_agent) do
    test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_ci view_changes manage_changes delete_changes edit_changes move_changes])
    primary_workspace = Workspace.primary_workspace
    ws_info = {
      workspace_info: [
        { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
        { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    add_test_esm_agent(@account, ws_info)
  end

  before do
    setup
    Sidekiq::Worker.clear_all
    log_in(change_access_agent)
    allow_any_instance_of(described_class).to receive(:api_current_user).and_return(change_access_agent)
  end
  def wrap_cname(params)
    { change: params }
  end
  def change
    change = (Itil::Change.last or create_change(change_params))
    change
  end
  def requester
    user = (User.where("id != #{@agent.id} and helpdesk_agent = false and deleted = 0 and blocked = 0").last or add_new_user(@account))
    user
  end
  def permissible_ticket
    @account.tickets.permissible(@agent).visible.first
  end
  def permissible_change
    @account.itil_changes.permissible(@agent).latest.first
  end
  def set_agent_locale_to_english
    @agent.language = 'en'
    @agent.save
  end
  def set_agent_locale_to_french
    @agent.language = 'fr'
    @agent.save
  end

  def create_entity
    create_change
  end

  def module_type
    'change'
  end

  def stub_change_search_list(change_ids)
    result_hash = { 'total' => change_ids.count, 'results' => change_ids }.to_json
    req_client = Response.new('')
    req_client.status = 200
    req_client.body = result_hash
    allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
    stub_private_api
    set_authorization_nil
  end

  def update_change_params_hash(params_hash = {})
    agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
    subject = params_hash[:subject] || Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    @update_group ||= create_group_with_agents(@account, agent_list: ([agent.id]))
    params_hash = { requester_id: requester.id, impact: 1, risk: 1, change_type: 1, description: description, subject: subject, priority: 1, agent_id: agent.id, status: 1, planned_start_date: '2018-01-10T00:00:00Z', planned_end_date: '2018-01-11T00:00:00Z', group_id: @update_group.id }
    params_hash
  end

  def my_filter
    @account.change_filters.find_by(name: 'My Changes', model_class_name: 'Itil::Change')
  end

  def create_perso_column_view
    cpv = @agent.change_personalised_columns_view.new(data_set: ({ columns: ({ requester: 1, ticket_subject: 2, display_id: 2, state: 3, sla_status: 4, department_name: 5, status_approval: 6 }) }), workspace_id: 2)
    cpv.save
  end

  def default_planning_fields(plan_name = 'change_reason', attachments = [], shared_attachments = [])
    {
      planning_fields: {
        "#{plan_name}": { 'description': plan_name, attachments: attachments, shared_attachments: shared_attachments }
      }
    }
  end

  def numeric_description(plan_name = 'change_reason')
    { planning_fields: { "#{plan_name}": { 'description': 200 } } }
  end

  def inline_attachment_description(plan_name = 'change_reason', inline_content = '')
    { planning_fields: { "#{plan_name}": { 'description': inline_content } } }
  end

  def invalid_planning_params(plan_name = 'test')
    { planning_fields: { "#{plan_name}": { test: 1, desc: 'sed', attachments: 1 } } }
  end

  def custom_planning_fields(plan_name, attachments = [], shared_attachments = [])
    custom_hash = default_planning_fields
    custom_hash[:planning_fields].merge!({
      custom_fields: {
        "#{plan_name}": { 'description': plan_name, attachments: attachments, shared_attachments: shared_attachments }
      }
    })
    custom_hash
  end

  def invalid_cf_planning_field(plan_name)
    default_planning_fields[:planning_fields].merge({
      custom_fields: {
        "#{plan_name}": { test: 1, desc: 'sed', attachments: 1 }
      }
    })
  end

  def collision_params(page = 'details', value = '1', start_date = '2023-09-27T04:30:00Z', end_date = '2023-09-28T04:30:00Z')
    qp = { planned_start_date: start_date, planned_end_date: end_date, type: 'CHANGE' }
    if page.eql?('details')
      qp.merge!({ change_id: value })
    elsif page.eql?('itam_service_new_page')
      qp.merge!({ assets: value, resources: value, business_services: value, devices: value })
    else
      qp.merge!({ item_ids: value })
    end
    qp
  end

  def valid_collision_param(test_model)
    {
      change_id: test_model.display_id,
      planned_start_date: (test_model.planned_start_date - 1.day).iso8601,
      planned_end_date: (test_model.planned_start_date + 1.day).iso8601,
      type: 'CHANGE'
    }
  end

  def default_order_fields
    %w(created_at updated_at priority status subject requester_name change_type_name department_name risk impact planned_start_date planned_end_date approval_status_name workspace_name change_window_name requester_location_name requester_vip category sub_category item_category)
  end

  setup :activate_authlogic

  let(:user) { add_test_agent(@account) }

  def change_params
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    @create_group ||= create_group_with_agents(@account, agent_list: [@agent.id])
    params_hash = { email: email, description: description, subject: subject,
                    priority: 1, status: 1, change_type: 1, impact: 1, risk: 1, planned_start_date: '2018-01-10T00:00:00Z', agent_id: @agent.id,
                    planned_end_date: '2018-01-11T00:00:00Z', group_id: @create_group.id }
    params_hash
  end

  def wrap_cname(params)
    {change: params}
  end

  def mock_admin_user
    allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
    allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
  end

  def error_object_json(field, message, code = 'invalid_date_params')
    {
      field: field,
      message: message,
      code: code
    }
  end

  def move_ws_values
    # Align with Workspace.primary_workspace so params match the account’s primary row (not only PRIMARY_WORKSPACE_DISPLAY_ID).
    pw_id = Workspace.primary_workspace.display_id
    @group = create_group(@account, workspace_id: pw_id)
    @agent_group = @agent.agent_groups.create(group_id: @group.id, observer: false, workspace_id: pw_id)
    @move_change = create_change(workspace_id: pw_id)
    @move_params = { workspace_id: pw_id, group_id: @group.id, owner_id: @agent_group.user_id }
  end

  def destroy_move_ws_values
    @group&.destroy
    @agent_group&.destroy
    @move_change&.destroy
  end

  def create_entity
    create_change
  end

  class Response
    attr_accessor :code, :body, :status

    def initialize(code = 200, body = {}, status = 200)
      @code = code
      @body = body
      @status = status
    end
  end

  it_behaves_like 'itil_activities_and_export', module_name: :change

  describe '#refresh_impacted_services' do
    before(:each) do
      stub_private_api
    end

    it 'should verify refresh impacted services' do
      get :refresh_impacted_services, construct_params({ id: change.display_id, type: 'CHANGE' })
      expect(response).to have_http_status(202)
    end

    it 'should refresh the added impacted services when itam_powered_from_device42 flag is enabled' do
      @account.enable_itam_powered_from_device42!
      get :refresh_impacted_services, construct_params({ id: change.display_id, type: 'CHANGE' })
      expect(response).to have_http_status(202)
    ensure
      @account.clear_itam_powered_from_device42!
    end

    it 'should verify refresh impacted services when invalid changes sent' do
      get :refresh_impacted_services, construct_params({ id: Time.now.to_i, type: 'CHANGE' })
      expect(response).to have_http_status(404)
    end

    it 'should verify permission' do
      agent = create_dummy_customer
      log_in(agent)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
      custom_role = create_role({ name: 'Restricted changee role', privilege_list: user.abilities - [:edit_changes] })
      restricted_user = add_agent(@account, { role_ids: ["#{custom_role.id}"], privileges: custom_role.privileges })
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
      get :refresh_impacted_services, construct_params({ id: change.display_id, type: 'CHANGE' })
      expect(response).to have_http_status(403)
    end
  end

  describe '#ember index' do
    context 'private' do
      before { setup }

      let(:change) { create_change(planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 1.hour)) }

      before(:each) do
        stub_private_api
        stub_change_search_list(@account.itil_changes.where(deleted: false).ids)
      end

      it 'should return 400 with invalid params private' do
        index_params = build_private_index_params(filter: 'x')
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(400)
      end

      it 'should return 400 with invalid params value private' do
        index_params = build_private_index_params(order_by: 12)
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(400)
      end

      it 'should filter changes with valid default filter params private' do
        index_params = build_private_index_params(filter: 'all')
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(200)
      end

      it 'should filter changes with valid custom filter params private' do
        my_change_filter = @account.change_filters.find_by(name: 'My Changes', model_class_name: 'Itil::Change')
        index_params = build_private_index_params(filter: my_change_filter.id)
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(200)
      end

      it 'should filter changes with default filter private' do
        index_params = build_private_index_params
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(200)
      end

      it 'should filter changes with deleted default filter private' do
        index_params = build_private_index_params(filter: 'deleted')
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(200)
      end

      it 'should filter changes with requester filter private' do
        user = add_new_user(@account)
        chag = @account.itil_changes.first
        chag.update(requester_id: user.id)
        index_params = build_private_index_params(requester_id: user.id)
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['changes'].first['requester_id']).to(eq(user.id))
      end

      it 'should filter changes with requester email private' do
        user = add_new_user(@account)
        chn = @account.itil_changes.first
        chn.update(requester_id: user.id)
        index_params = build_private_index_params(email: user.email)
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['changes'].first['requester_id']).to(eq(user.id))
      end

      it 'should filter changes with filter and requester private' do
        user = add_new_user(@account)
        chn = @account.itil_changes.first
        chn.update(requester_id: user.id, status: 6)
        index_params = build_private_index_params(filter: 'my_open', requester_id: user.id)
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['changes'].size).to(eq(1))
        Itil::Change.where(deleted: 0).first.update(requester_id: user.id, status: 1)
        index_params = build_private_index_params(filter: 'my_open', requester_id: user.id)
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['changes'].size).to(eq(1))
      end

      it 'should filter changes with responder filter in query hash private' do
        chn = @account.itil_changes.first
        chn.owner = @agent
        chn.save!
        index_params = build_private_index_params(query_hash: [{ condition: 'agent_id', operator: 'is_in', type: 'default', value: ([@agent.id.to_s]) }].to_json)
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        chn_count = @account.itil_changes.where(owner_id: @agent.id, deleted: false).count
        expect(chn_count).to(eq(response['changes'].size))
      end

      it 'should filter changes with mw_id filter in query hash private' do
        mw = create_change_window
        @account.itil_changes.first.update(change_window_id: mw.id)
        index_params = build_private_index_params(query_hash: [{ condition: 'change_window_id', operator: 'is_in', type: 'default', value: ([mw.id]) }].to_json)
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(1).to(eq(response['changes'].size))
      end

      it 'should filter changes with custom field with name as deleted' do
        set_authorization_nil
        custom_nested_field = create_custom_field('change', { field_type: 'nested_field', label: 'deleted' })
        chn = create_change
        chn.custom_field.update("#{custom_nested_field.column_name}".to_sym => custom_nested_field.reload.choices.first[0])
        index_params = build_private_index_params(query_hash: [{ condition: 'deleted', operator: 'is', type: 'custom_field', value: custom_nested_field.reload.choices.first[0] }].to_json)
        stub_change_search_list([chn.id])
        get :index, params: controller_params(index_params, true)[:params]
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['changes'].size).to(eq(1))
        expect(response['changes'][0]['id']).to be_eql(chn.display_id)
      ensure
        custom_nested_field.destroy
      end

      it 'should filter changes with department filter in query hash private' do
        dept = Itil::Department.create!({ name: Faker::Lorem.characters(number: 15) })
        chn = @account.itil_changes.first
        chn.department = dept
        chn.save!
        index_params = build_private_index_params(query_hash: [{ condition: 'department_id', operator: 'is_in', type: 'default', value: ([dept.id.to_s]) }].to_json)
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        chn_count = @account.itil_changes.where(department_id: dept.id, deleted: false).count
        expect(chn_count).to(eq(response['changes'].size))
      end

      it 'should fetch only count from es private' do
        index_params = build_private_index_params(only: 'count')
        chn_count = @account.itil_changes.where(deleted: false).count
        allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to(receive(:fetch_count).and_return('total' => chn_count))
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(chn_count).to(eq(response['count']))
      end

      it 'should fetch only count from es for default filter private' do
        index_params = build_private_index_params(filter: 'deleted', only: 'count')
        chn_count = @account.itil_changes.where(deleted: true).count
        allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to(receive(:fetch_count).and_return('total' => chn_count))
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(chn_count).to(eq(response['count']))
      end

      it 'should fetch only count from db when es fails private' do
        index_params = build_private_index_params(only: 'count')
        chn_count = @account.itil_changes.where(deleted: false).count
        expect_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to receive(:fetch_count).and_raise('all_changes')
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(chn_count).to(eq(response['count']))
      end

      it 'should fetch only adjacent items list of ids' do
        create_change
        index_params = build_private_index_params(only: 'adjacent_items')
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response.key?('changes')).to(eq(true))
        response['changes'].each do |obj|
          expect(obj.keys.count).to(eq(1))
        end
      end

      it 'should filter changes with department filter in query hash with only adjacent items' do
        dept = Itil::Department.first || Itil::Department.create!({ name: Faker::Lorem.characters(number: 15) })
        chn = @account.itil_changes.first
        chn.department = dept
        chn.save!
        index_params = build_private_index_params(query_hash: [{ condition: 'department_id', operator: 'is_in', type: 'default', value: ([dept.id.to_s]) }].to_json, only: 'adjacent_items')
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response.key?('changes')).to(eq(true))
        response['changes'].each do |obj|
          expect(obj.keys.count).to(eq(1))
        end
        chn_count = @account.itil_changes.where(department_id: dept.id, deleted: false).count
        expect(chn_count).to(eq(response['changes'].size))
      end

      it 'should filter changes without personalised columns private' do
        @agent.problem_personalised_columns_view.destroy if @agent.problem_personalised_columns_view
        set_authorization_nil
        get(:index, controller_params(build_private_index_params))
        assert_response(200)
      end

      it 'should filter changes with monitored_by filter params' do
        set_authorization_nil
        index_params = build_private_index_params(filter: 'monitored_by')
        get(:index, params: controller_params(index_params, true)[:params])
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should return 400 with invalid include params private' do
        index_params = build_private_index_params(include: 'x, y, z')
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(400)
      end

      it 'should sideload include for problems with valid include params private' do
        index_params = build_private_index_params(include: 'agent, requester, department, group')
        set_authorization_nil
        get(:index, controller_params(index_params, true))
        assert_response(200)
      end

      it 'should sideload include for problems with valid include params without ember private' do
        index_params = build_private_index_params(include: 'requester')
        index_params.delete(:filter)
        get(:index, controller_params(index_params, true))
        assert_response(200)
      end
    end

    context 'private' do
      before(:each) do
        stub_private_api
        stub_change_search_list(@account.itil_changes.where(deleted: false).limit(30).ids)
        @mocked_personalised_columns_association = instance_double('ChangePersonalisedColumnsViews')
        allow_any_instance_of(User).to receive(:change_personalised_columns_view).and_return(@mocked_personalised_columns_association)
        @mocked_personalised_columns_view = instance_double('ChangePersonalisedColumnsView')
        allow(@mocked_personalised_columns_association).to(receive(:in_workspace).and_return([@mocked_personalised_columns_view]))
      end

      it 'should filter changes with personalised columns private API - custom bo field included' do
        allow(LookupFields::ViewHandler).to receive(:bo_value).and_return([{id: 1, value: 'lookup'}])
        test_bo, local_entity = create_test_bo
        custom_lookup_field = create_change_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
        create_change(custom_field: { "#{custom_lookup_field.name}" => local_entity.id })
        set_authorization_nil
        columns = { 'columns' => { requester: 1, ticket_subject: 2, display_id: 3, state: 4, "#{custom_lookup_field.name}": 5 }}
        allow(@mocked_personalised_columns_view).to(receive(:data_set).and_return(columns))
        get :index, controller_params(build_private_index_params)
        assert_response(200)
        expect(parsed_response['changes'][0]['custom_fields'].keys).to include("#{custom_lookup_field.field_display_name}")
      end

      it 'should filter changes with personalised columns private API - custom bo field not included' do
        allow(LookupFields::ViewHandler).to receive(:bo_value).and_return([{id: 1, value: 'lookup'}])
        test_bo, local_entity = create_test_bo
        custom_lookup_field = create_change_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
        create_change(custom_field: { "#{custom_lookup_field.name}" => local_entity.id })
        set_authorization_nil
        columns = { 'columns' => { requester: 1, ticket_subject: 2, display_id: 3, state: 4 }}
        allow(@mocked_personalised_columns_view).to(receive(:data_set).and_return(columns))
        get :index, controller_params(build_private_index_params)
        assert_response(200)
        expect(parsed_response['changes'][0]['custom_fields'].keys).to_not include("#{custom_lookup_field.field_display_name}")
      end
    end

    context 'change_filters_v2' do
      it('index with advanced query hash') do
        change_ids, change_display_ids = [], []
        3.times do
          change = create_change
          (change_ids << change.id)
          change_display_ids << change.display_id
        end
        stub_change_search_list(change_ids)
        advanced_query_hash = {
          all: [{ condition: 'owner_id', operator: 'is_in', type: 'default', value: ([@agent.id.to_s]) }],
          any: [{ condition: 'status', operator: 'is_in', tye: 'default', value: [2, 3] }]
        }.to_json
        index_params = build_private_index_params(advanced_query_hash: advanced_query_hash)
        get(:index, controller_params(index_params, true))
        assert_response(200)
      end

      it('index with advanced query hash should throw 400 for invalid format nested fields') do
        advanced_query_hash = {
          any: [{ condition: 'category', operator: 'is_in', type: 'default', value: ['Hardware'], nested_fields: [1, 2] }]
        }.to_json
        index_params = build_private_index_params(advanced_query_hash: advanced_query_hash)
        get(:index, controller_params(index_params, true))
        assert_response(400)
      end

      it('index with advanced query hash should throw 400 for invalid conditions nested fields') do
        advanced_query_hash = {
          any: [{ condition: 'category', operator: 'is_in', type: 'default', value: ['Hardware'], nested_fields: [{ condition: 'sub_cat', operator: 'is_in', type: 'default', value: ['Computer'] }, { condition: 'item_cat', operator: 'is_in', type: 'default', value: ['Mac'] }] }]
        }.to_json
        index_params = build_private_index_params(advanced_query_hash: advanced_query_hash)
        get(:index, controller_params(index_params, true))
        assert_response(400)
      end

      it('index with advanced query hash nested fields should be accepted as nested conditions') do
        change_ids, change_display_ids = [], []
        3.times do
          change = create_change
          (change_ids << change.id)
          change_display_ids << change.display_id
        end
        stub_change_search_list(change_ids)
        advanced_query_hash = {
          any: [{ condition: 'category', operator: 'is_in', type: 'default', value: ['Hardware'], nested_fields: [{ condition: 'sub_category', operator: 'is_in', type: 'default', value: ['Computer'] }, { condition: 'item_category', operator: 'is_in', type: 'default', value: ['Mac'] }] }]
        }.to_json
        index_params = build_private_index_params(advanced_query_hash: advanced_query_hash)
        get(:index, controller_params(index_params, true))
        assert_response(200)
      end

      it('index with advanced query hash and adjacent only') do
        change_ids, change_display_ids = [], []
        3.times do
          change = create_change
          (change_ids << change.id)
          change_display_ids << change.display_id
        end
        stub_change_search_list(change_ids)
        advanced_query_hash = {
          all: [{ condition: 'owner_id', operator: 'is_in', type: 'default', value: ([@agent.id.to_s]) }],
          any: [{ condition: 'status', operator: 'is_in', tye: 'default', value: [2, 3] }]
        }.to_json
        index_params = build_private_index_params(advanced_query_hash: advanced_query_hash, only: 'adjacent_items')
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['meta']['count']).to eq(3)
      end

      it('index with advanced query hash with lookup field filter') do
        change_ids, change_display_ids = [], []
        3.times do
          change = create_change
          (change_ids << change.id)
          change_display_ids << change.display_id
        end
        stub_change_search_list(change_ids)
        lf_field = create_change_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users] })
        mf_field = create_change_multi_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users] })
        advanced_query_hash = {
          all: [{ condition: lf_field.field_display_name, operator: 'is_not_in', type: 'custom_field', value: [{ 'id' => @agent.id.to_s }, { 'id' => '-1' }], datasource: 5 },
                { condition: mf_field.field_display_name, operator: 'is_in', type: 'custom_field', value: [{ 'id' => @agent.id.to_s }, { 'id' => '-1' }], datasource: 5 }
        ]}.to_json
        index_params = build_private_index_params(advanced_query_hash: advanced_query_hash, workspace_id: lf_field.workspace_id)
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['meta']['count']).to eq(3)
      end

      it('index with query hash with single lookup field filter unassigned') do
        change_ids, change_display_ids = [], []
        3.times do
          change = create_change
          (change_ids << change.id)
          change_display_ids << change.display_id
        end
        stub_change_search_list(change_ids)
        lf_field = create_change_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users] })
        query_hash = [{ condition: lf_field.field_display_name, operator: 'is_in', type: 'custom_field', value: [{ 'id' => @agent.id.to_s }, { 'id' => '-1' }], datasource: 5 }].to_json
        index_params = build_private_index_params(query_hash: query_hash, workspace_id: lf_field.workspace_id)
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['meta']['count']).to eq(3)
      end

      it('index with advanced query hash with multi dropdown field filter') do
        change_ids, change_display_ids = [], []
        3.times do
          change = create_change
          (change_ids << change.id)
          change_display_ids << change.display_id
        end
        stub_change_search_list(change_ids)
        mf_field = create_change_multiselect_dropdown_field
        advanced_query_hash = {
          all: [{ condition: mf_field.field_display_name, operator: 'is_in', type: 'custom_field', value: [mf_field.picklist_values.first.display_id, -1] }
        ]}.to_json
        index_params = build_private_index_params(advanced_query_hash: advanced_query_hash, workspace_id: mf_field.workspace_id)
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['meta']['count']).to eq(3)
      end

      it('index with advanced query hash with number/decimal field filter') do
        change_ids, change_display_ids = [], []
        3.times do
          change = create_change
          (change_ids << change.id)
          change_display_ids << change.display_id
        end
        stub_change_search_list(change_ids)
        number_field = create_custom_field('change', { field_type: 'custom_number' })
        decimal_field = create_custom_field('change', { field_type: 'custom_decimal' })
        Account.current.clear_change_fields_from_cache
        advanced_query_hash = {
          all: [{ condition: number_field.field_display_name, operator: 'is', type: 'custom_field', value: '123' },
                { condition: decimal_field.field_display_name, operator: 'is_not', type: 'custom_field', value: '456.78' }
        ]}.to_json
        index_params = build_private_index_params(advanced_query_hash: advanced_query_hash, workspace_id: decimal_field.workspace_id)
        get(:index, controller_params(index_params, true))
        assert_response(200)
      end

      it 'should exclude unassigned changes filter based on workspace privilege at group level' do
        @ws1 = @account.workspaces.create(
          name: 'Workspace1', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
          template_type: Workspace::TEMPLATE_TYPE[:it]
        )
        @view_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: ['view_changes'])
        group1 = create_group(@account, workspace_id: @ws1.display_id)
        group2 = create_group(@account, workspace_id: @ws1.display_id)
        requester = add_new_user(@account)
        ws_info = {
          workspace_info: [
            {workspace_id: @ws1.display_id, observer_of: [], member_of: [group1.id],
              roles: [{role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']}]}
          ]
        }
        allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return( { group: { ws:  [@ws1.id], gp: [0, group1.id]} })
        user = add_test_esm_agent(@account, { ws_info: ws_info })

        change1 = create_change({workspace_id: @ws1.display_id, requester_id: requester.id}, group1)
        change2 = create_change({workspace_id: @ws1.display_id, requester_id: requester.id}, group2)
        change_ids = [ change1.id, change2.id ]
        stub_change_search_list(change_ids)
        log_in(user)
        query_hash = [{ condition: 'owner_id', operator: 'is_in', type: 'default', value: ([@agent.id.to_s]) }].to_json
        index_params = build_private_index_params(query_hash: query_hash, workspace_id: @ws1.display_id)
        get(:index, controller_params(index_params, true))
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        query = "(((group_id:#{group1.id} OR (owner_id:#{User.current.id} AND group_id:0)) AND workspace_id:#{@ws1.id}))"
        expect(Object.new.extend(Dashboard::Search::QueryHelper).workspace_permission('change')).to eq(query)
      end
    end

    it_behaves_like 'advanced_filters_v2', module_name: :change

    context 'public' do
      it 'index with include should throw 400' do
        get :index, params: controller_params(type: 'CHANGE', include: 'stats')[:params]
        pattern = [bad_request_error_pattern('include', :invalid_field)]
        assert_response(400)
        match_json(pattern)
      end

      it 'index with query on invalid change type should throw 400' do
        get :index, params: controller_params({type: 'CHANGE', query: '"change_type: 199"'})[:params]
        assert_response(400)
        response_body = parse_response(response.body)
        expect(response_body['errors'][0]['code']).to eq('invalid_value')
        expect(response_body['errors'][0]['field']).to eq('change_type')
      end

      it 'index with query on valid change type should give 200' do
        valid_change_types = ::Itil::EnrichRfcFormFields::CHANGE_TYPE_CHOICES.map { |val| val[:option_id] }
        valid_change_types.each do |change_type_option|
          stub_search_response('change')
          get :index, params: controller_params({type: 'CHANGE', query: "\"change_type: #{change_type_option}\""})[:params]
          assert_response(200)
          response_body = parse_response(response.body)
          expect(response_body['changes']).to be_an(Array)
        end
      end
    end

    context 'mobile' do
      it 'index should return results' do
        change_ids, change_display_ids = [], []
        3.times do
          change = create_change
          (change_ids << change.id)
          change_display_ids << change.display_id
        end
        stub_change_search_list(change_ids)
        @request.user_agent = "#{AppConfig[:app_name]}_Native_Android"
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(User.find_by(id: @agent.id).mobile_auth_token, 'X')
        int_value = nil
        allow_any_instance_of(ApiApplicationController).to receive(:ember_source?).and_wrap_original do |f, *args|
          int_value = f.call(*args)
        end
        index_params = build_private_index_params
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['meta']['count']).to eq(3)
        expect(int_value).to eq(false)
      end
    end
  end

  # tabs API testcase starts.
  describe '#tabs' do
    context 'private' do
      before(:each) do
        stub_private_api
      end

      before(:each) do
        allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
      end

      it_behaves_like 'itil_tabs', module_name: :change

      context 'should verify tab response data with' do
        it 'associations' do
          problem = create_problem
          release = create_release
          ticket = create_ticket
          ticket_caused = create_ticket
          project = create_project
          chan = create_change
          chan.release = release
          chan.project_id = project['id']
          chan.save
          map_itil_records(chan, problem.id, :problem, :link)
          map_itil_records(chan, ticket.id, :ticket, :link)
          map_itil_records(chan, ticket_caused.id, :ticket_cause, :link)
          allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
          allow_any_instance_of(Account).to(receive(:features_included?).and_return(true))
          allow_any_instance_of(Account).to(receive(:features_included?).with(:project).and_return(true))
          allow_any_instance_of(Account).to(receive(:fr_app).and_return(true))
          allow_any_instance_of(ApplicationHelper).to receive(:associated_freshrelease_item_count).and_return(0)
          get :tabs, construct_params({ id: chan.display_id, type: 'CHANGE' })
          expect(JSON.parse(response.body)).to match_json_expression(tabs_response(chan))
        end

        it 'associations with archived tickets' do
          allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
          allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
          allow_any_instance_of(Account).to(receive(:features_included?).and_return(true))
          allow_any_instance_of(Account).to(receive(:features_included?).with(:cmdb).and_return(true))
          ticket = create_ticket(status: 5, requester_id: @agent.id)
          ticket_caused = create_ticket(status: 5, requester_id: @agent.id)
          map_itil_records(change, ticket.id, :ticket, :link)
          map_itil_records(change, ticket_caused.id, :ticket_cause, :link)
          Archive::TicketWorker.new.perform(ticket_id: ticket.id)
          Archive::TicketWorker.new.perform(ticket_id: ticket_caused.id)
          get :tabs, construct_params({ id: change.display_id, type: 'CHANGE' })
          expect(JSON.parse(response.body)).to match_json_expression(tabs_response(change))
        end

        it 'Should show the inventory_and_services tab and hide the impacted_services tab for the change' do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
          allow_any_instance_of(Account).to receive(:features_included?).and_call_original
          allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
          change.cmdb_requests.create!(item_id: Faker::Number.number(digits: 4), item_type: Itam::Cmdb::Request::ITEM_TYPE.values.sample)
          change.cmdb_requests.create!(item_id: Faker::Number.number(digits: 4), item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], added_by: Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser])
          get :tabs, params: { id: change.display_id, type: 'CHANGE', version: 'private' }, format: :json
          assert_response 200
          result = parse_response(@response.body)
          impacted_services_tab = result.find { |tab| tab['name'] == 'impacted_services' }
          expect(impacted_services_tab).to be_nil
          inventory_and_services_tab = result.find { |tab| tab['name'] == 'inventory_and_services' }
          expect(inventory_and_services_tab['count']).to eq(change.cmdb_requests.size)
          expect(result.to_s).not_to include('assets')
        end
      end

      it 'should verify tabs response data with devops' do
        allow_any_instance_of(Account).to receive(:devops_platform_enabled?).and_return(true)
        get :tabs, params: { id: change.display_id, type: 'CHANGE' }, format: :json
        expect(JSON.parse(response.body)).to match_json_expression(tabs_response(change))
      end
    end

    context 'Change Approvals Tab - Microservice Cases' do
      def client_type
        Approvals::V1::Private::Client
      end

      def service_name
        :Private
      end

      def rpc_name
        :ApprovalsCountByScope
      end

      before(:each) do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
        log_in(@agent)
      end

      it 'should render approvals tabs response' do
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object({ count: 1 }, client_output_class))
        get :tabs, params: { id: change.display_id, type: 'CHANGE' }, format: :json
        parsed_response = JSON.parse(response.body)
        expect(parsed_response.detect { |x| x['name'] == 'approvals' }['count']).to eq(1)
      end

      it 'should render approvals tabs response even when there is any error in microservice' do
        error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::NOT_FOUND, 'Account not found', { 'error_attribute' => 'Account not found' })
        GrpcMock.stub_request(rpc_endpoint).to_raise(error)
        get :tabs, params: { id: change.display_id, type: 'CHANGE' }, format: :json
        parsed_response = JSON.parse(response.body)
        expect(parsed_response.detect { |x| x['name'] == 'approvals' }['count']).to eq(0)
      end

      context 'when itsm_approvals_cancellation enabled' do
        def rpc_name
          :CancelRequestedApprovals
        end

        it 'should cancel the approval when change status changes' do
          allow_any_instance_of(Account).to receive(:itsm_cancel_approvals?).and_return(true)
          mocked_response_hash = multi_status_response(response: true)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          change = create_change
          change.update(deleted: true)
        end
      end
    end

    context 'when associations are nil' do
      it 'should verify tabs when associated count is nil' do
        curr_change = create_change
        get :tabs, construct_params({ id: curr_change.display_id, type: 'CHANGE' })
        association_pr = parsed_response.any? { |item| item['name'] == 'problem' || item['name'] == 'release' }
        expect(association_pr).to be_falsey
      end
    end
  end
  # tabs API testcase ends.

  describe '#show' do
    context 'private' do
      before(:each) do
        stub_private_api
      end

      context 'when itam_powered_from_device42 is enabled' do
        include_examples 'api for associated_cis_and_services_ids', module_name: :change, type: 'CHANGE'
      end

      context 'should verify response payload' do
        it 'without include params' do
          get :show, controller_params({id: change.display_id, type: 'CHANGE'})
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          change = @account.itil_changes.find_by(display_id: response_hash['change']['id'])
          expect(response_hash).to match_json_expression(Change::ChangeBlueprint.render_as_json(change, {view: :private_api_show, root: :change}))
        end

        it 'with include requester' do
          get :show, controller_params({id: change.display_id, type: 'CHANGE', include: 'requester'})
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          change = @account.itil_changes.find_by(display_id: response_hash['change']['id'])
          expect(response_hash).to match_json_expression(Change::ChangeBlueprint.render_as_json(change, {view: :private_api_show, root: :change, include: ['requester']}))
        end

        it 'for closed change with SLA due_by enabled with include stats' do
          allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
          allow_any_instance_of(Itil::Change).to receive(:closed?).and_return(true)
          chg = create_change(change_params)
          get :show, controller_params({ id: chg.display_id, type: 'CHANGE', include: 'requester, stats' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)['change']
          expect(response_hash.key?('resolution_time_taken')).to(eq(true))
          expect(response_hash.key?('stats')).to(eq(true))
        ensure
          chg.destroy
        end

        it 'update should get stats with feature enabled' do
          set_authorization_nil
          allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
          chg = create_change(change_params)
          put :update, construct_params({ id: chg.reload.display_id, type: 'CHANGE' }, { subject: Faker::Lorem.sentence })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)['change']
          expect(response_hash.key?('stats')).to(eq(true))
          expect(response_hash['stats']['change_id']).to(eq(chg.id))
          expect(response_hash['stats'].key?('closed_at')).to(eq(true))
          expect(response_hash['stats'].key?('stopped_since')).to(eq(true))
        ensure
          chg.destroy
        end

        it 'update should get stats even without feature enabled' do
          set_authorization_nil
          allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(false)
          chg = create_change(change_params)
          put :update, construct_params({ id: chg.reload.display_id, type: 'CHANGE' }, { subject: Faker::Lorem.sentence })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)['change']
          expect(response_hash.key?('stats')).to(eq(true))
          expect(response_hash['stats']['change_id']).to(eq(chg.id))
          expect(response_hash['stats'].key?('closed_at')).to(eq(false))
          expect(response_hash['stats'].key?('stopped_since')).to(eq(false))
        ensure
          chg.destroy
        end

        it 'should show the change with lookup field id and value if the request is from mobile' do
          allow_any_instance_of(ApiApplicationController).to receive(:is_native_mobile?).and_return(true)
          custom_field = create_change_lookup_field
          change = create_change(custom_field: { "#{custom_field.name}" => @agent.id})
          get :show, controller_params({id: change.display_id, type: 'CHANGE'})
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash['change']['custom_fields'].values.first.keys).to eq(%w[id value])
        end
      end

      context '#export cases' do
        it('export case for msp') do
          stub_private_api
          allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
          allow(Portal).to receive(:current).and_return(Portal.first)
          allow_any_instance_of(Portal).to receive(:portal_url).and_return(Portal.first.account.full_domain)
          allow_any_instance_of(Portal).to receive(:main_portal).and_return(false)
          allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
          allow_any_instance_of(Change::ChangesController).to(receive(:validate_export_params).and_return(true))
          allow_any_instance_of(Change::ChangesController).to(receive(:sanitize_export_params).and_return(true))
          allow_any_instance_of(Change::ChangesController).to(receive(:main_portal?).and_return(false))
          params = get_export_params('CHANGE', 'change/changes')
          params.transform_keys! { |key| (key == 'problem') ? 'change' : key }
          allow_any_instance_of(Change::ChangesController).to receive(:params).and_return(params)
          post(:export, controller_params(version: 'private', type:'CHANGE'))
          expect(::Export::Base.jobs.first['args'].first['portal_url']).to eq(Portal.current.portal_url)
        end
        it('export case for non msp') do
          stub_private_api
          allow(Account.current).to receive(:msp_enabled?).and_return(false)
          # allow(Portal.first).to receive(:portal_url).and_return(Account.current.full_domain)
          allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
          allow_any_instance_of(Change::ChangesController).to(receive(:validate_export_params).and_return(true))
          allow_any_instance_of(Change::ChangesController).to(receive(:sanitize_export_params).and_return(true))
          allow_any_instance_of(Change::ChangesController).to(receive(:main_portal?).and_return(true))
          params = get_export_params('CHANGE', 'change/changes')
          params.transform_keys! { |key| (key == 'problem') ? 'change' : key }
          allow_any_instance_of(Change::ChangesController).to receive(:params).and_return(params)
          post(:export, controller_params(version: 'private', type:'CHANGE'))
          expect(::Export::Base.jobs.first['args'].first['portal_url']).to eq(Account.current.full_domain)
        end
      end

      context '#privilege' do
        it 'should not list the changes data if user is restricted' do
          agent = create_dummy_customer
          log_in(agent)
          allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
          custom_role_without_change = create_role({ name: 'Restricted change role', privilege_list: user.abilities - [:view_changes] } )
          restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_change.id}"], privileges: custom_role_without_change.privileges })
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
          get :show, controller_params({ id: change.display_id, type: 'CHANGE' })
          expect(response).to have_http_status(403)
        end
      end

      context 'with initiating_change_meta include parameter' do
        let(:ticket) { create_ticket }

        before do
          redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:closed_initiating_change_ids] % {
            account_id: @account.id,
            user_id: User.current.id
          }
          BaseRedis.remove_key(redis_key)
        end

        after do
          redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:closed_initiating_change_ids] % {
            account_id: @account.id,
            user_id: User.current.id
          }
          BaseRedis.remove_key(redis_key)
        end

        it 'includes meta with initiating_change_meta when mee_sts_improvements is enabled' do
          @account.enable_mee_sts_improvements!
          allow(FreddyConfigs).to receive(:initiating_change_suggester_enabled?).and_return(true)
          get :show, controller_params({id: change.display_id, type: 'CHANGE', include: 'initiating_change_meta'})
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('meta')
          expect(response_hash['meta']).to be_a(Hash)
        ensure
          @account.clear_mee_sts_improvements!
        end

        it 'does not include meta when mee_sts_improvements is disabled' do
          get :show, controller_params({id: change.display_id, type: 'CHANGE', include: 'initiating_change_meta'})
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash).not_to have_key('meta')
        end

        it 'does not include meta when initiating_change_meta is not in include params' do
          @account.enable_mee_sts_improvements!
          get :show, controller_params({id: change.display_id, type: 'CHANGE'})
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash).not_to have_key('meta')
        ensure
          @account.clear_mee_sts_improvements!
        end

        it 'returns correct previous and next change IDs from cached data' do
          @account.enable_mee_sts_improvements!
          allow(FreddyConfigs).to receive(:initiating_change_suggester_enabled?).and_return(true)
          change1 = create_change
          change3 = create_change
          helper = Ticket::SuggestInitiatingClosedChange.new(ticket: ticket)
          helper.cache_initiating_change_suggestions([change1.display_id, change.display_id, change3.display_id])
          get :show, controller_params({id: change.display_id, type: 'CHANGE', include: 'initiating_change_meta'})
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash['meta']['initiating_changes']['previous_id']).to eq(change1.display_id)
          expect(response_hash['meta']['initiating_changes']['next_id']).to eq(change3.display_id)
        ensure
          @account.clear_mee_sts_improvements!
        end

        it 'returns nil for previous and next when no cached data exists' do
          @account.enable_mee_sts_improvements!
          allow(FreddyConfigs).to receive(:initiating_change_suggester_enabled?).and_return(true)
          get :show, controller_params({id: change.display_id, type: 'CHANGE', include: 'initiating_change_meta'})
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash['meta']['initiating_changes']['previous_id']).to be_nil
          expect(response_hash['meta']['initiating_changes']['next_id']).to be_nil
        ensure
          @account.clear_mee_sts_improvements!
        end

        it 'excludes associated changes from navigation' do
          @account.enable_mee_sts_improvements!
          allow(FreddyConfigs).to receive(:initiating_change_suggester_enabled?).and_return(true)
          change1 = create_change
          change3 = create_change
          helper = Ticket::SuggestInitiatingClosedChange.new(ticket: ticket)
          helper.cache_initiating_change_suggestions([change1.display_id, change.display_id, change3.display_id])
          allow_any_instance_of(Helpdesk::Ticket).to receive(:assoc_change_causes_ids).and_return([change1.display_id])
          get :show, controller_params({id: change.display_id, type: 'CHANGE', include: 'initiating_change_meta'})
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          expect(response_hash['meta']['initiating_changes']['previous_id']).to be_nil
          expect(response_hash['meta']['initiating_changes']['next_id']).to eq(change3.display_id)
        ensure
          @account.clear_mee_sts_improvements!
        end
      end
    end

    context '#public' do
      it 'should exclude changes display id' do
        allow_any_instance_of(Account).to receive(:itil_multi_association_enhancements?).and_return(true)
        ticket = permissible_ticket
        change = permissible_change
        map_itil_records(ticket, change.id, Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE.to_sym, :link)
        allow(@controller).to receive(:associate_ticket?).and_return(true)
        stub_search_response('change', { result_size: 0 })
        get(:index, controller_params(type: 'CHANGE', ticket_id: ticket.display_id))
        assert_response(200)
        expect(parsed_response['changes']).to(be_empty)
      end
    end
  end

  describe '#create' do
    before(:each) do
      stub_public_api
      setup
    end
    context 'backdated changes' do
      it 'should create for admin user' do
        mock_admin_user
        begin
          params = change_params.merge(created_at:'2022-10-15T12:14:47Z', updated_at:'2022-10-20T11:05:12Z')
          @request.env['CONTENT_TYPE'] = 'application/json'
          post :create, construct_params({type: 'CHANGE'}, params)
          result = JSON.parse(response.body)
          change = Itil::Change.find_by(display_id: result['change']['id'])
          expect(result).to match_json_expression(Change::ChangeBlueprint.render_as_json(change, {view: :public_api_show, root: :change}))
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          expect(result['change']['created_at']).to eq(params[:created_at])
          expect(result['change']['updated_at']).to eq(params[:updated_at])
        ensure
          change.destroy
        end
      end

      it 'should not create for admin user with created_at greater than updated at' do
        mock_admin_user
        params = change_params.merge(created_at: Time.zone.now - 1.year, updated_at: Time.zone.now - 2.years)
        post :create, construct_params({type: 'CHANGE'}, params)
        result = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['errors'][0]).to match_json_expression(error_object_json('updated_at', :invalid_updated_at))
      end

      it 'should not create for admin user with any field greater than current time' do
        mock_admin_user
        params = change_params.merge(created_at: Time.zone.now + 1.year, updated_at: Time.zone.now + 1.year)
        post :create, construct_params({type: 'CHANGE'}, params)
        result = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['errors'][0]).to match_json_expression(error_object_json('created_at', :not_gt_current_time))
        expect(result['errors'][1]).to match_json_expression(error_object_json('updated_at', :not_gt_current_time))
      end

      it 'should not create for admin user with created_at invalid' do
        mock_admin_user
        params = change_params.merge(created_at: 'asda', updated_at: Time.zone.now - 1.year)
        post :create, construct_params({type: 'CHANGE'}, params)
        result = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['errors'][0]).to match_json_expression(error_object_json('created_at', :invalid_date_params))
      end

      it 'should not create for admin user with updated_at invalid' do
        mock_admin_user
        params = change_params.merge(created_at: Time.zone.now - 1.year, updated_at: 'asda')
        post :create, construct_params({type: 'CHANGE'}, params)
        result = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['errors'][0]).to match_json_expression(error_object_json('updated_at', :invalid_date_params))
      end

      it 'should create for admin user when updated_at is given without created_at' do
        mock_admin_user
        params = change_params.merge(updated_at: '2022-10-20T11:05:12Z')
        post :create, construct_params({type: 'CHANGE'}, params)
        result = JSON.parse(response.body)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['change']['created_at']).to eq(params[:updated_at])
        expect(result['change']['updated_at']).to eq(params[:updated_at])
      end

      it 'show not create for non-admin users' do
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
        allow_any_instance_of(User).to receive(:is_admin?).and_return(false)
        params = change_params.merge(created_at: Time.zone.now - 1.year, updated_at: Time.zone.now - 1.year)
        post :create, construct_params({type: 'CHANGE'}, params)
        result = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['errors'][0]).to match_json_expression(error_object_json('created_at', :invalid_field, 'invalid_field'))
        expect(result['errors'][1]).to match_json_expression(error_object_json('updated_at', :invalid_field, 'invalid_field'))
      end
    end

    context 'should check user permission' do
      before(:each) do
        allow_any_instance_of(described_class).to receive(:api_current_user).and_call_original
        allow(@controller).to receive(:admin_module).and_return(true)
      end

      it 'should check permissible with create action' do
        change_params = create_or_update_change_params
        post :create, construct_params({type: 'CHANGE'}, change_params)
        assert_response(400)
        expect(parsed_response['errors'][0]['code']).to(eql('invalid_field'))
      end
    end

    it 'should not allow to create change with deactivated user in lookup field value' do
      allow_any_instance_of(Account).to receive(:itsm_inactive_usr_lookup?).and_return(true)
      custom_field = create_change_lookup_field
      # Avoid sampling change_access_agent (api_current_user): deleting them turns the POST into 403.
      deactivated_user = add_new_user(@account)
      deactivated_user.deleted = true
      deactivated_user.save(validate: false)
      params = change_params.merge(custom_fields: { custom_field.field_display_name => deactivated_user.id })
      post :create, construct_params({ type: 'CHANGE' }, params)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      response_body = parse_response(response.body)
      errors_list = Array(response_body['errors'])
      lookup_field_name = custom_field.field_display_name
      lookup_error = errors_list.find { |e| e['field'].to_s == lookup_field_name.to_s }
      expect(lookup_error).to be_present,
        lambda {
          parts = errors_list.map { |e| "field=#{e['field']} code=#{e['code']} msg=#{e['message'].inspect}" }.join(' | ')
          "missing error for lookup field=#{lookup_field_name.inspect} among: #{parts.presence || 'no errors key'}"
        }
      expect(lookup_error['code']).to eq('invalid_value')
      expect(lookup_error['field']).to eq(lookup_field_name)
      expect(lookup_error['message']).to eq('Invalid value')
    end
  end

  context 'workspace changes' do
    before_all do
      @account.reload.make_current
      @ws1 = @account.workspaces.create(
        name: 'Workspace1', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )

      @ws2 = @account.workspaces.create(
        name: 'Workspace2', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )

      @view_role = create_role(privilege_list: ['view_changes'])
    end

    after(:all) do
      @account.reload.make_current
      RoleDeleteService.new({role_obj: @view_role}).call
      log_in(@agent)
    end

    before(:each) do
      allow_any_instance_of(described_class).to receive(:advanced_public_index?).and_return(false)
    end

    it 'should be visible based on workspace privilege' do
      requester = add_new_user(@account)
      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }

      change1 = create_change(workspace_id: @ws1.display_id, requester_id: requester.id)
      change2 = create_change(workspace_id: @ws2.display_id, requester_id: requester.id)

      user = add_test_esm_agent(@account, ws_info)
      log_in(user)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(user)
      get :index, controller_params({ type: 'CHANGE', requester_id: requester.id, workspace_id: @ws1.display_id })

      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response.body.should =~ Regexp.new(Regexp.escape(change1.subject), Regexp::IGNORECASE)
      response.body.should_not =~ Regexp.new(Regexp.escape(change2.subject), Regexp::IGNORECASE)
    ensure
      [change1, change2].each { |e| e.try(:destroy) }
    end

    it 'should be visible based on workspace privilege at group level' do
      group1 = create_group(@account, workspace_id: @ws1.display_id)
      group2 = create_group(@account, workspace_id: @ws1.display_id)
      requester = add_new_user(@account)
      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [group1.id],
            roles: [{role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']}]}
        ]
      }

      change1 = create_change({workspace_id: @ws1.display_id, requester_id: requester.id}, group1)
      change2 = create_change({workspace_id: @ws1.display_id, requester_id: requester.id}, group2)

      user = add_test_esm_agent(@account, ws_info)

      log_in(user)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(user)
      get :index, controller_params({ type: 'CHANGE', requester_id: requester.id, workspace_id: @ws1.display_id })

      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response.body.should =~ Regexp.new(Regexp.escape(change1.subject), Regexp::IGNORECASE)
      response.body.should_not =~ Regexp.new(Regexp.escape(change2.subject), Regexp::IGNORECASE)
    ensure
      [change1, change2, group1, group2].each { |e| e.try(:destroy) }
    end

    it 'should be visible based on workspace privilege at assigned item level' do
      requester = add_new_user(@account)
      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles: [{role_id: @view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)

      change1 = create_change(workspace_id: @ws1.display_id, requester_id: requester.id, owner_id: user.id)
      change2 = create_change(workspace_id: @ws1.display_id, requester_id: requester.id)

      log_in(user)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(user)
      get :index, controller_params({ type: 'CHANGE', requester_id: requester.id, workspace_id: @ws1.display_id })

      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response.body.should =~ Regexp.new(Regexp.escape(change1.subject), Regexp::IGNORECASE)
      response.body.should_not =~ Regexp.new(Regexp.escape(change2.subject), Regexp::IGNORECASE)
    ensure
      [change1, change2].each { |e| e.try(:destroy) }
    end
  end

  context 'Change Update' do

    before { setup }

    def wrap_cname(params)
      { change: params }
    end

    it 'should update the change with lookup field' do
      lf_field = create_change_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users] })
      change = create_change({ planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 1.hour) })
      put :update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, { subject: Faker::Lorem.sentence, custom_fields: { lf_field.field_display_name => @agent.id } })
      expect(response.status).to eq(200)
      # updating subject again without lookup field.
      put :update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, { subject: Faker::Lorem.sentence })
      expect(response.status).to eq(200)
    ensure
    end

    it 'should update change with lf field and dropdown choice as empty string' do
      stub_public_api
      lf_field = create_change_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users] }).field_display_name
      dropdown_field = create_custom_field('change', { field_type: 'custom_dropdown' }).field_display_name
      change = create_change({ planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 1.hour) })
      put :update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, { subject: Faker::Lorem.sentence, custom_fields: { lf_field => @agent.id, dropdown_field => '' } })
      expect(response.status).to eq(200)
    end

    it 'should update change subject with spl characters - public' do
      subject = '< Getting < ~!@#$%^&*()_+{}|":?>>` sd` fsd> , < d,. back up to speed > DFS > FDFSDF'
      test_change = create_change({ planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 1.hour) })
      put :update, construct_params({ id: test_change.reload.display_id, type: 'CHANGE' }, { subject: subject })
      assert_response(200)
      result_subject = CGI.unescapeHTML(parse_response(@response.body)['change']['subject'])
      expect(subject).to eq(result_subject)
    ensure
      test_change&.destroy
    end

    it 'should update change subject with spl characters - private' do
      stub_private_api
      set_authorization_nil
      subject = '< Getting < ~!@#$%^&*()_+{}|":?>>` sd` fsd> , < d,. back up to speed > DFS > FDFSDF'
      test_change = create_change({ planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 1.hour) })
      put :update, construct_params({ id: test_change.reload.display_id, type: 'CHANGE' }, { subject: subject })
      assert_response(200)
      result_subject = parse_response(@response.body)['change']['subject']
      expect(subject).to eq(result_subject)
    ensure
      test_change&.destroy
    end

    it 'update should fail with single invalid owner_id or group_id error' do
      set_authorization_nil
      obj = create_entity
      %w(owner_id group_id).each do |field_name|
        put :update, construct_params({ id: obj.reload.display_id, type: 'CHANGE' }, { "#{field_name}": 0 })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_hash = JSON.parse(response.body)['errors']
        expect(response_hash.filter { |hash| hash['field'] == field_name }.size).to(eq(1))
      end
    ensure
      obj.destroy
    end
  end

  context 'ESM Cases For Change API' do

    before { setup }

    before_all do

      @account.reload
      @agent.make_current
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      @new_ws = create_workspaces
      @primary_ws.make_current
      create_change(workspace_id: @primary_ws.display_id)
      create_change(workspace_id: @new_ws.display_id)
      create_change(workspace_id: @primary_ws.display_id)
    end

    before(:each) do
      allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({all: {ws: [@primary_ws.display_id, @global_ws.display_id, @new_ws.display_id]}})
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({view_changes: [@primary_ws.display_id, @global_ws.display_id, @new_ws.display_id], manage_changes: [@primary_ws.display_id, @global_ws.display_id, @new_ws.display_id], create_changes: [@primary_ws.display_id, @global_ws.display_id, @new_ws.display_id]})
    end

    it 'should get changes from primary_workspace' do
      stub_search_response('change')
      get :index, params: controller_params(type: 'CHANGE', workspace_id: @primary_ws.display_id )[:params]
      response.status.should eql 200
      expect(JSON.parse(response.body)['changes'].find { |change| !change['workspace_id'].in?([@primary_ws.display_id]) }).to be_nil
    end

    it 'should get changes from all workspaces' do
      stub_search_response('change')
      get :index, params: controller_params(type: 'CHANGE', workspace_id: @global_ws.display_id )[:params]
      response.status.should eql 200
      expect(JSON.parse(response.body)['changes'].find { |change| change['workspace_id'].in?([@primary_ws.display_id, @new_ws.display_id]) }).should_not be_nil
    end

    it 'should get changes from all workspaces using ws - zero' do
      stub_search_response('change')
      get :index, params: controller_params(type: 'CHANGE', workspace_id: Workspace::WORKSPACE_DISPLAY_ID_ZERO )[:params]
      response.status.should eql 200
      expect(JSON.parse(response.body)['changes'].find { |change| change['workspace_id'].in?([@primary_ws.display_id, @new_ws.display_id]) }).should_not be_nil
    end
  end

  # ember update API testcase starts.
  describe '#ember update' do
    context 'private' do
      before { setup }

      let(:change) { create_change(planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 1.hour)) }

      before(:each) do
        stub_private_api
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeField', workspace_id: Workspace.current.display_id)
        Workspace.current.clear_change_cache_variables
        Workspace.current.clear_change_fields_from_cache
        Account.current.clear_change_multi_select_fields_from_cache
        Account.current.clear_change_fields_from_cache
        Account.current.reload
      end

      context 'should update properties pane with' do
        it 'multi select dropdown custom field' do
          set_authorization_nil
          custom_ms_dd = create_custom_field('change', { field_type: 'custom_multi_select_dropdown' })
          custom_ms_dd.update(name: "msf_#{custom_ms_dd.name}")
          params_hash = { subject: Faker::Lorem.words(number: 10).join(' ') }
          params_hash['custom_fields'] = {
            "#{custom_ms_dd.field_display_name}" => [custom_ms_dd.reload.picklist_values.pluck(:value)[0], custom_ms_dd.reload.picklist_values.pluck(:value)[1]]
          }
          chng = create_change
          params_hash = params_hash.merge!(id: chng.display_id, type: 'CHANGE')
          put :update, params: construct_params(params_hash)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          custom_ms_dd.destroy
          chng.destroy
        end

        it 'multi select dropdown field with spl characters - ember show and update' do
          set_authorization_nil
          custom_ms_dd = create_custom_field('change', { field_type: 'custom_multi_select_dropdown' })
          custom_ms_dd.update(name: "msf_#{custom_ms_dd.name}")
          picklist_value = FactoryBot.build(:itil_picklist_value, pickable_id: custom_ms_dd.reload.id, pickable_type: 'Itil::CustomFormField',
            position: custom_ms_dd.reload.picklist_values.count + 1, value: 'Third &amp;&nbsp;fourth', account_id: @account.id)
          picklist_value.save

          params_hash = { subject: Faker::Lorem.words(number: 10).join(' ') }
          expected_op = [custom_ms_dd.reload.picklist_values.pluck(:value).first, custom_ms_dd.reload.picklist_values.pluck(:value).last]
          params_hash['custom_fields'] = {
            "#{custom_ms_dd.field_display_name}" => expected_op
          }
          chng = create_change
          params_hash = params_hash.merge!(id: chng.display_id, type: 'CHANGE')
          Workspace.current.clear_change_fields_from_cache

          put :update, params: construct_params(params_hash)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          resp = JSON.parse(response.body)['change']
          expect(expected_op).to be_eql(resp['custom_fields'][custom_ms_dd.field_display_name])
          original_wrapper = controller.class._wrapper_options
controller.class.wrap_parameters false
          get :show, params: controller_params(id: chng.display_id, type: 'CHANGE')[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          controller.class._wrapper_options = original_wrapper
          resp = JSON.parse(response.body)['change']
          expect(expected_op).to be_eql(resp['custom_fields'][custom_ms_dd.field_display_name])
        ensure
          chng.destroy
          custom_ms_dd.destroy
        end
      end
    end
  end

  context '# API verification' do

    # bulk action testcase starts
    describe '#api bulk actions' do
      before do
        log_in(@agent)
        allow_any_instance_of(described_class).to receive(:api_current_user).and_call_original
      end

      it_behaves_like 'api_bulk_actions', module_name: :change
    end

    describe '#bulk actions' do
      before(:each) do
        stub_private_api
      end

      # assign_multiple API testcase starts.
      context '#assign_multiple' do
        context 'private' do
          context '#with business rules cases' do
            it 'fails' do
              test_change = create_change
              create_business_rule
              agent = user
              put :assign_multiple, params: construct_params(ids: [test_change.display_id], owner_id: agent.id, type: 'CHANGE')[:params]
              assert_response 207
              result = JSON.parse(response.body)
              expect(result['errors'][0]['ids']).to be_eql([test_change.display_id])
              expect(result['errors'][0]['code']).to be_eql('violated_business_rules')
            ensure
              destroy_business_rule
            end

            it 'passes' do
              test_change = create_change
              create_business_rule
              workspace = @account.workspaces.create({display_id: test_change.workspace_id, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
              group = create_group_with_agents(@account, agent_list: [@agent.id], workspace_id: test_change.workspace_id)
              @agent.workspace_privileges.create(workspace_id: workspace.display_id)
              allow_any_instance_of(described_class).to receive(:worker_enqueue_enabled).and_return(false)
              put :assign_multiple, params: construct_params(ids: [test_change.display_id], group_id: group.id, owner_id: @agent.id, type: 'CHANGE')[:params]
              assert_response 204
              expect(test_change.reload.group_id).to be_eql(group.id)
              expect(test_change.reload.owner_id).to be_eql(@agent.id)
            ensure
              destroy_business_rule
            end
          end
        end
      end
      # assign_multiple API testcase ends.

      # pick_up API testcase starts.
      context '#pick_up' do
        context 'private' do
          context '#with business rules cases' do
            it 'fails' do
              test_change = create_change
              create_business_rule
              put :pick_up, params: construct_params(ids: [test_change.display_id], type: 'CHANGE')[:params]
              assert_response 207
              result = JSON.parse(response.body)
              expect(result['errors'][0]['ids']).to be_eql([test_change.display_id])
              expect(result['errors'][0]['code']).to be_eql('violated_business_rules')
            ensure
              destroy_business_rule
            end

            it 'passes' do
              create_business_rule
              test_change = create_change
              workspace = @account.workspaces.create({display_id: test_change.workspace_id, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
              group = create_group_with_agents(@account, agent_list: [@agent.id], workspace_id: test_change.workspace_id)
              test_change.update_column(:group_id, group.id)
              allow_any_instance_of(described_class).to receive(:worker_enqueue_enabled).and_return(false)
              @agent.workspace_privileges.create(workspace_id: workspace.display_id)
              put :pick_up, params: construct_params(ids: [test_change.display_id], type: 'CHANGE')[:params]
              assert_response 204
              expect(test_change.reload.group_id).to be_eql(group.id)
              expect(test_change.reload.owner_id).to be_eql(@agent.id)
            ensure
              destroy_business_rule
            end
          end
        end
      end
      # assign_multiple API testcase ends.
    end
    # bulk action testcase ends

    # export API testcase starts.
    it_behaves_like 'export_api_action', module_name: :change
    # export API testcase ends.

    # Quick Actions test cases starts
    it_behaves_like 'api_quick_actions', module_name: :change

    describe '#quick_action' do
      context 'should' do

        before(:each) do
          stub_private_api
        end

        after(:each) do
          stub_public_api
        end

        before do
          @account.reload
        end

        context 'able to update' do
          it 'status with esm' do
            allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
            ci_role = create_role({ privilege_list: [:edit_changes, :view_changes] })
            @accessible_workspace = create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it])
            ws_info = {
              workspace_info: [
                { workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role.id }] }
              ]
            }
            @esm_agent = add_test_esm_agent(@account, ws_info)
            ws = create_workspace(state: Workspace::WORKSPACE_STATE[:archived], primary: false)
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@esm_agent.single_access_token, 'X')
            group = create_group_with_agents(@account, agent_list: [@esm_agent.id], workspace_id: @accessible_workspace.display_id)
            test_change = create_change({ workspace_id: @accessible_workspace.display_id, owner_id: @esm_agent.id, group_id: group.id}, group)
            ws.make_current
            put :quick_action, params: construct_params({ id: test_change.display_id, type: 'CHANGE' }, { assign: 'status', value: Itil::ChangeConstants::PLANNING })[:params]
            expect(response).to have_http_status(403)
          end
        end

        context 'business rules cases' do
          it 'with business rules as mandatory agent and group failure' do
            test_change = create_change
            create_business_rule
            put :quick_action, params: construct_params({ id: test_change.display_id, type: 'CHANGE'}, { assign: 'agent_group', value: 0, sub_value: 0 })[:params]
            response_data = JSON.parse(response.body)
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            response_data = response_data['errors'][0]
            expect('Business Rules Violated').to be_eql(response_data['message'])
            expect('responder_id').to be_eql(response_data['description']['field_is_mandatory'])
            expect('violated_business_rules').to be_eql(response_data['code'])
          ensure
            destroy_business_rule
            test_change.destroy
          end

          it 'with business rules with validate form on submission' do
            test_change = create_change
            create_business_rule({flag: 15, rule_data: {action_data: {action: [{name: ['test message'], property: 'message'}]}, condition_data: {any: [{name: 'status', value: '1', operator: 'is', evaluate_on: 'change'}, {name: 'email', value: @agent.email, operator: 'is', evaluate_on: 'current_user'}]}}})
            put :quick_action, params: construct_params({ id: test_change.display_id, type: 'CHANGE'}, { assign: 'priority', value: 2 })[:params]
            response_data = JSON.parse(response.body)
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            response_data = response_data['errors'][0]
            expect('Business Rules Violated').to be_eql(response_data['message'])
            expect('test message').to be_eql(response_data['description']['custom_validation'])
            expect('violated_business_rules').to be_eql(response_data['code'])
          ensure
            destroy_business_rule
            test_change.destroy
          end

          it 'with business rules as disable field' do
            test_change = create_change
            create_business_rule({rule_data: {action_data: {action: [{name: %w(priority), property: 'disable'}]}, condition_data: {all: nil}}})
            put :quick_action, params: construct_params({ id: test_change.display_id, type: 'CHANGE'}, { assign: 'priority', value: Itil::ChangeConstants::PRIORITY_KEYS_BY_NAME['medium'] })[:params]
            response_data = JSON.parse(response.body)
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            response_data = response_data['errors'][0]
            expect('Business Rules Violated').to be_eql(response_data['message'])
            expect('priority').to be_eql(response_data['description']['field_is_disabled'])
            expect('violated_business_rules').to be_eql(response_data['code'])
          ensure
            destroy_business_rule
            test_change.destroy
          end

          it 'with business rules as set populate' do
            test_change = create_change
            create_business_rule({rule_data: {action_data: {action: [{name: ['priority'], values: [1, 2], property: 'populate'}]}, condition_data: {all: nil}}})
            put :quick_action, params: construct_params({ id: test_change.display_id, type: 'CHANGE'}, { assign: 'priority', value: 3 })[:params]
            response_data = JSON.parse(response.body)
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            response_data = response_data['errors'][0]
            expect('Business Rules Violated').to be_eql(response_data['message'])
            expect('priority').to be_eql(response_data['description']['field_is_invalid'])
            expect('violated_business_rules').to be_eql(response_data['code'])
          ensure
            destroy_business_rule
            test_change.destroy
          end

          it 'with business rules as mandatory agent and group success' do
            test_change = create_change
            agent = add_test_agent(@account)
            group = create_group_with_agents(@account, agent_list: [agent.id])
            agent_id = group.agents.find_by(id: agent.id).id
            create_business_rule
            put :quick_action, params: construct_params({ id: test_change.display_id, type: 'CHANGE'}, { assign: 'agent_group', value: group.id, sub_value: agent_id })[:params]
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            test_change.reload
            expect(test_change.owner_id).to be_eql(agent_id)
            expect(test_change.group_id).to be_eql(group.id)
          ensure
            destroy_business_rule
            group.delete
            test_change.destroy
          end
        end

        context '#quick action with change lifecycle' do
          %w(status priority agent).each do |field_name|
            it "should throw proper error when #{field_name} field is locked" do
              change_item = create_change(change_params)
              state_flow = create_state_flow(StateMachine::StateFlow::STATES[:active])
              change_item.update(state_flow_id: state_flow.id)
              fields = @account.change_fields_from_cache.select { |f| [field_name].include?(f.name) }
              state_flow.state_properties = { 'field_lock_config': { '1': fields.map(&:id) } }
              state_flow.save
              assignment_params = 'agent'.eql?(field_name) ? { assign: 'agent_group', value: nil, sub_value: 1 } : { assign: field_name, value: 3 }
              put :quick_action, params: construct_params({ id: change_item.display_id, type: 'CHANGE'}, assignment_params )[:params]
              expect(response.status).to eq(400)
              resp = JSON.parse(@response.body)['errors'][0]
              expect('violated_change_lifecycle').to(eq(resp['code']))
              expect('Change lifecycle violated').to(eq(resp['message']))
              expected_field = 'agent'.eql?(field_name) ? 'Assigned To' : field_name.capitalize
              expected_err_field = 'agent'.eql?(field_name) ? 'agent_id' : field_name
              expect("#{expected_field} can't be modified, since its locked for current status").to(eq(resp['description'][expected_err_field]))
            end
          end
        end

        context '#mandatory fields while closing change' do
          context '#with default fields as mandatory' do
            it 'should throw error when fields not filled' do
              @account.change_fields.find_by(field_type: 'default_department').update(required_for_closure: true)
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.update(state_flow_id: nil)
              new_change.update(department_id: nil)
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              response_data = JSON.parse(response.body)
              expect(response_data['success']).to be_falsey
              expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
              expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
            ensure
              @account.change_fields.find_by(field_type: 'default_department').update(required_for_closure: false)
            end

            it 'should throw error when agent field is filled if it is marked as mandatory' do
              @account.change_fields.find_by(field_type: 'default_agent').update(required_for_closure: true)
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.update(state_flow_id: nil)
              new_change.update(owner_id: nil)
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              response_data = JSON.parse(response.body)
              expect(response_data['success']).to be_falsey
              expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
              expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
            ensure
              @account.change_fields.find_by(field_type: 'default_department').update(required_for_closure: false)
            end

            it 'should succeed when fields are filled' do
              @account.change_fields.find_by(field_type: 'default_risk').update(required_for_closure: true)
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.update(state_flow_id: nil, risk: 1)
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(new_change.status).to be_eql(Itil::ChangeConstants::CLOSED)
            ensure
              @account.change_fields.find_by(field_type: 'default_risk').update(required_for_closure: false)
            end

            it 'should throw error when mandatory category fields are not filled' do
              @account.change_fields.find_by(field_type: 'default_category').update(required_for_closure: true)
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.update(state_flow_id: nil, category: nil)
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              response_data = JSON.parse(response.body)
              expect(response_data['success']).to be_falsey
              expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
              expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
            ensure
              @account.change_fields.find_by(field_type: 'default_category').update(required_for_closure: false)
            end

            it 'should throw error when mandatory sub-category fields are not filled' do
              # Note: same behavior for sub_category & item_category.
              @account.change_fields.find_by(field_type: 'default_category').update(required_for_closure: true)
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.update(state_flow_id: nil, sub_category: nil)
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              response_data = JSON.parse(response.body)
              expect(response_data['success']).to be_falsey
              expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
              expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
            ensure
              @account.change_fields.find_by(field_type: 'default_category').update(required_for_closure: false)
            end

            it 'should succeed when mandatory category fields are filled' do
              @account.change_fields.find_by(field_type: 'default_category').update(required_for_closure: true)
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.update(state_flow_id: nil, category: 'Hardware', sub_category: 'Computer', item_category: 'Mac')
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(new_change.status).to be_eql(Itil::ChangeConstants::CLOSED)
            ensure
              @account.change_fields.find_by(field_type: 'default_category').update(required_for_closure: false)
            end

            it 'should not succeed when mandatory category fields are wrongly filled' do
              @account.change_fields.find_by(field_type: 'default_category').update(required_for_closure: true)
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.update(state_flow_id: nil, category: 'Hardware1', sub_category: 'Computer', item_category: 'Mac')
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              response_data = JSON.parse(response.body)
              expect(response_data['success']).to be_falsey
              expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
              expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
            ensure
              @account.change_fields.find_by(field_type: 'default_category').update(required_for_closure: false)
            end

            it 'should not succeed when mandatory item-category fields are wrongly filled' do
              @account.change_fields.find_by(field_type: 'default_category').update(required_for_closure: true)
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.update(state_flow_id: nil, category: 'Hardware', sub_category: 'Computer1')
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              response_data = JSON.parse(response.body)
              expect(response_data['success']).to be_falsey
              expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
              expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
            ensure
              @account.change_fields.find_by(field_type: 'default_category').update(required_for_closure: false)
            end

            it 'should succeed when mandatory category field with empty sub-category is filled' do
              @account.change_fields.find_by(field_type: 'default_category').update(required_for_closure: true)
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.update(state_flow_id: nil, category: 'Other')
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(new_change.status).to be_eql(Itil::ChangeConstants::CLOSED)
            ensure
              @account.change_fields.find_by(field_type: 'default_category').update(required_for_closure: false)
            end

            it 'should succeed when mandatory category & sub-category  field with empty item-catg is filled' do
              @account.change_fields.find_by(field_type: 'default_category').update(required_for_closure: true)
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.update(state_flow_id: nil, category: 'Software', sub_category: 'Chrome')
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(new_change.status).to be_eql(Itil::ChangeConstants::CLOSED)
            ensure
              @account.change_fields.find_by(field_type: 'default_category').update(required_for_closure: false)
            end
          end

          context '#custom fields as mandatory' do
            # Note: same behaviour for all kind of custom fields. Taken number and dependent fields as example.
            it 'should throw error when custom mandatory (number) field are not filled' do
              custom_field = create_custom_field('change', { field_type: 'custom_number' })
              custom_field.required_for_closure = 1
              custom_field.save
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.update(state_flow_id: nil)
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              response_data = JSON.parse(response.body)
              expect(response_data['success']).to be_falsey
              expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
              expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
            ensure
              custom_field&.destroy
            end

            it 'should succeed when custom mandatory (number) field are filled' do
              custom_field = create_custom_field('change', { field_type: 'custom_number' })
              custom_field.required_for_closure = 1
              custom_field.save
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.update(state_flow_id: nil)
              new_change.send("#{custom_field.name}=", Faker::Number.number(digits: 4))
              new_change.save
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(new_change.status).to be_eql(Itil::ChangeConstants::CLOSED)
            ensure
              custom_field&.destroy
            end

            it 'should throw error when custom mandatory (dependent) fields are not filled' do
              custom_field = create_custom_field('change', field_type: 'nested_field')
              custom_field.required_for_closure = 1
              custom_field.save
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.update(state_flow_id: nil)
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              response_data = JSON.parse(response.body)
              expect(response_data['success']).to be_falsey
              expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
              expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
            ensure
              custom_field&.destroy
            end

            it 'should throw error when custom mandatory (cbx) fields are not filled' do
              custom_field = create_custom_field('change', field_type: 'custom_checkbox')
              custom_field.required_for_closure = 1
              custom_field.save
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.update(state_flow_id: nil)
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              response_data = JSON.parse(response.body)
              expect(response_data['success']).to be_falsey
              expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
              expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
            ensure
              custom_field&.destroy
            end

            it 'should succeed when custom mandatory (cbx) fields are filled' do
              custom_field = create_custom_field('change', field_type: 'custom_checkbox')
              custom_field.required_for_closure = 1
              custom_field.save
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.update(state_flow_id: nil)
              new_change.send("#{custom_field.name}=", true)
              new_change.save
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(new_change.status).to be_eql(Itil::ChangeConstants::CLOSED)
            ensure
              custom_field&.destroy
            end

            it 'should throw error when custom mandatory (multiselect dd) fields are not filled' do
              custom_field = create_custom_field('change', { field_type: 'custom_multi_select_dropdown' })
              custom_field.update(name: "#{Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_select_dropdown']}_custom_test" )
              custom_field.required_for_closure = 1
              custom_field.save
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.update(state_flow_id: nil)
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              response_data = JSON.parse(response.body)
              expect(response_data['success']).to be_falsey
              expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
              expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
            ensure
              custom_field&.destroy
            end

            it 'should throw error when custom mandatory (dependent) fields in all levels are not filled' do
              custom_field = create_custom_field('change', field_type: 'nested_field')
              custom_field.required_for_closure = 1
              custom_field.save
              custom_field.reload
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.send("#{custom_field.name}=", custom_field.picklist_values.first.value)
              custom_nested_fields = custom_field.nested_fields.pluck(:name)
              new_change.send("#{custom_nested_fields[0]}=", custom_field.picklist_values.first.sub_picklist_values.first.value)
              new_change.save
              new_change.update(state_flow_id: nil)
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              response_data = JSON.parse(response.body)
              expect(response_data['success']).to be_falsey
              expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
              expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
            ensure
              custom_field&.destroy
            end

            it 'should succeed when custom mandatory (dependent) fields in all levels are filled' do
              custom_field = create_custom_field('change', field_type: 'nested_field')
              custom_field.required_for_closure = 1
              custom_field.save
              custom_field.reload
              new_change = create_change({requester_id: @agent.id, planned_start_date: DateTime.now.utc.iso8601, planned_end_date: (DateTime.now + 1.day).utc.iso8601})
              new_change.send("#{custom_field.name}=", custom_field.picklist_values.first.value)
              custom_nested_fields = custom_field.nested_fields.pluck(:name)
              new_change.send("#{custom_nested_fields[0]}=", custom_field.picklist_values.first.sub_picklist_values.first.value)
              new_change.send("#{custom_nested_fields[1]}=", custom_field.picklist_values.first.sub_picklist_values.first.sub_picklist_values.first.value)
              new_change.save
              new_change.update(state_flow_id: nil)
              put :quick_action, params: construct_params({ id: new_change.display_id, type: 'CHANGE'}, { assign: 'status', value: Itil::ChangeConstants::CLOSED })[:params]
              new_change.reload
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(new_change.status).to be_eql(Itil::ChangeConstants::CLOSED)
            ensure
              custom_field&.destroy
            end
          end
        end

        context 'ITSM Client ACL Access Control' do
          before(:each) do
            allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
            stub_private_api
          end

          after(:each) do
            stub_public_api
          end

          let(:workspace) { Workspace.primary_workspace }
          let(:change) { create_change(workspace_id: workspace.display_id, requester_id: @agent.id) }

          it 'should update change to an agent succesfully' do
            put :quick_action, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { assign: 'agent_group', sub_value: @agent.id })[:params]
            expect(response).to have_http_status(:ok)
            expect(change.reload.owner_id).to eq(@agent.id)
          end
        end
      end
    end
    # Quick Actions test cases ends

    # create BR cases starts.
    describe '#create' do
      before(:each) do
        stub_private_api
        set_authorization_nil
      end

      after(:each) do
        stub_public_api
      end

      it 'change with business rule where agent group is mandatory fails' do
        params = change_params
        params.delete(:group_id)
        params.delete(:agent_id)
        create_business_rule
        post :create, params: construct_params({type: 'CHANGE'}, params)[:params]
        response_data = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_data = response_data['errors'][0]
        expect('Business Rules Violated').to be_eql(response_data['message'])
        expect('responder_id').to be_eql(response_data['description']['field_is_mandatory'])
        expect('violated_business_rules').to be_eql(response_data['code'])
      ensure
        destroy_business_rule
      end

      it 'change with business rules where validate form on submission fails' do
        params = change_params
        create_business_rule({flag: 15, rule_data: {action_data: {action: [{name: ['test message'], property: 'message'}]}, condition_data: {any: [{name: 'status', value: '1', operator: 'is', evaluate_on: 'change'}, {name: 'email', value: @agent.email, operator: 'is', evaluate_on: 'current_user'}]}}})
        post :create, params: construct_params({type: 'CHANGE'}, params)[:params]
        response_data = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_data = response_data['errors'][0]
        expect('Business Rules Violated').to be_eql(response_data['message'])
        expect('test message').to be_eql(response_data['description']['custom_validation'])
        expect('violated_business_rules').to be_eql(response_data['code'])
      ensure
        destroy_business_rule
      end

      it 'change with business rule where field is disabled' do
        params = change_params
        params[:priority] = 3
        create_business_rule({rule_data: {action_data: {action: [{name: %w(priority), property: 'disable'}]}, condition_data: {all: nil}}})
        post :create, params: construct_params({type: 'CHANGE'}, params)[:params]
        response_data = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_data = response_data['errors'][0]
        expect('Business Rules Violated').to be_eql(response_data['message'])
        expect('priority').to be_eql(response_data['description']['field_is_disabled'])
        expect('violated_business_rules').to be_eql(response_data['code'])
      ensure
        destroy_business_rule
      end

      it 'change with business rule where populate is set fails' do
        params = change_params
        params[:priority] = 3
        create_business_rule({rule_data: {action_data: {action: [{name: ['priority'], values: [1, 2], property: 'populate'}]}, condition_data: {all: nil}}})
        post :create, params: construct_params({type: 'CHANGE'}, params)[:params]
        response_data = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_data = response_data['errors'][0]
        expect('Business Rules Violated').to be_eql(response_data['message'])
        expect('priority').to be_eql(response_data['description']['field_is_invalid'])
        expect('violated_business_rules').to be_eql(response_data['code'])
      ensure
        destroy_business_rule
      end

      it 'change with business rule success' do
        params = change_params
        agent = add_test_agent(@account)
        group = create_group_with_agents(@account, agent_list: [agent.id])
        agent_id = group.agents.find_by(id: agent.id).id
        params[:group_id] = group.id
        params[:agent_id] = agent_id
        create_business_rule
        post :create, params: construct_params({type: 'CHANGE'}, params)[:params]
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        destroy_business_rule
        group.delete
      end

      it 'create change from side modal having mandate planning field BR but without value filled for them' do
        params = change_params
        params[:skip_planning_fields_br] = true
        create_business_rule(rule_data: ({ action_data: ({ action: ([{ name: (['change_plan']), property: 'mandate' }]) }), condition_data: ({ all: nil }) }))
        post :create, params: construct_params({type: 'CHANGE'}, params)[:params]
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        destroy_business_rule
      end

      it 'not create change from side modal having mandate planning field BR but without value filled for them when skip_planning_fields is given invalid value' do
        params = change_params
        params[:skip_planning_fields_br] = 'yes'
        create_business_rule(rule_data: ({ action_data: ({ action: ([{ name: (['change_plan']), property: 'mandate' }]) }), condition_data: ({ all: nil }) }))
        post :create, params: construct_params({type: 'CHANGE'}, params)[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        destroy_business_rule
      end
    end
    # create BR cases ends.

    # update BR cases starts.
    describe '#update' do
      before(:each) do
        stub_private_api
        set_authorization_nil
      end

      after(:each) do
        stub_public_api
      end

      it 'change with business rule where agent group is mandatory fails' do
        change = create_change(change_params)
        create_business_rule
        put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { group_id: nil, agent_id: nil })[:params]
        response_data = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_data = response_data['errors'][0]
        expect('Business Rules Violated').to be_eql(response_data['message'])
        expect('responder_id').to be_eql(response_data['description']['field_is_mandatory'])
        expect('violated_business_rules').to be_eql(response_data['code'])
      ensure
        destroy_business_rule
      end

      it 'change with business rules where validate form on submission fails' do
        change = create_change(change_params)
        create_business_rule({flag: 15, rule_data: {action_data: {action: [{name: ['test message'], property: 'message'}]}, condition_data: {any: [{name: 'status', value: '1', operator: 'is', evaluate_on: 'change'}, {name: 'email', value: @agent.email, operator: 'is', evaluate_on: 'current_user'}]}}})
        put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { subject: Faker::Lorem.characters(number: 30) })[:params]
        response_data = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_data = response_data['errors'][0]
        expect('Business Rules Violated').to be_eql(response_data['message'])
        expect('test message').to be_eql(response_data['description']['custom_validation'])
        expect('violated_business_rules').to be_eql(response_data['code'])
      ensure
        destroy_business_rule
      end

      it 'change with business rule where field is disabled' do
        change = create_change(change_params)
        create_business_rule({rule_data: {action_data: {action: [{name: %w(priority), property: 'disable'}]}, condition_data: {all: nil}}})
        put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { priority: 3 })[:params]
        response_data = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_data = response_data['errors'][0]
        expect('Business Rules Violated').to be_eql(response_data['message'])
        expect('priority').to be_eql(response_data['description']['field_is_disabled'])
        expect('violated_business_rules').to be_eql(response_data['code'])
      ensure
        destroy_business_rule
      end

      it 'change with business rule where populate is set fails' do
        change = create_change(change_params)
        create_business_rule({rule_data: {action_data: {action: [{name: ['priority'], values: [1, 2], property: 'populate'}]}, condition_data: {all: nil}}})
        put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { priority: 3 })[:params]
        response_data = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_data = response_data['errors'][0]
        expect('Business Rules Violated').to be_eql(response_data['message'])
        expect('priority').to be_eql(response_data['description']['field_is_invalid'])
        expect('violated_business_rules').to be_eql(response_data['code'])
      ensure
        destroy_business_rule
      end

      it 'change with business rule success' do
        change = create_change(change_params)
        agent = add_test_agent(@account)
        group = create_group_with_agents(@account, agent_list: [agent.id])
        agent_id = group.agents.find_by(id: agent.id).id
        create_business_rule
        put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { group_id: group.id, agent_id: agent_id })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        change.reload
        expect(change.owner_id).to be_eql(agent_id)
        expect(change.group_id).to be_eql(group.id)
      ensure
        destroy_business_rule
        group.delete
      end

      it 'should validate BR if no lifecycle lock config is present for the current status' do
        change = create_change(change_params)
        state_flow = create_state_flow(StateMachine::StateFlow::STATES[:active])
        state_flow.state_properties = { field_lock_config: { 1 => {} } }
        state_flow.save!
        change.state_flow_id = state_flow.id
        change.save!
        create_business_rule({ rule_data: { action_data: { action: [{ name: %w(priority), property: 'disable' }] }, condition_data: { all: nil } } })
        put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { priority: 3 })[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_data = JSON.parse(response.body)['errors'][0]
        expect('Business Rules Violated').to be_eql(response_data['message'])
        expect('priority').to be_eql(response_data['description']['field_is_disabled'])
        expect('violated_business_rules').to be_eql(response_data['code'])
      end
    end
    # update BR cases ends.
  end

  it('index change') do
    stub_search_response('change')
    change.update_column(:deleted, false)
    get(:index, controller_params(type: 'CHANGE'))
    assert_response(200)
  end
  it('index change with workspace id multiws') do
    begin
      (allow_any_instance_of(Workspace::Path::WebPath).to(receive(:matches?).and_return(true))
       allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
       change.update(deleted: false)
       stub_search_response('change')
       get(:index, controller_params(type: 'CHANGE', workspace_id: Workspace.primary_workspace_display_id))
       assert_response(200))
    end
  end
  it('index change with workspace id singlews') do
    begin
      (allow_any_instance_of(Workspace::Path::WebPath).to(receive(:matches?).and_return(true))
       allow(Workspace).to(receive(:multi_workspace_mode?).and_return(false))
       change.update(deleted: false)
       stub_search_response('change')
       get(:index, controller_params(type: 'CHANGE', workspace_id: Workspace.primary_workspace_display_id))
       assert_response(200))
    end
  end
  it('show change') do
    change.update_column(:deleted, false)
    get(:show, controller_params(id: change.display_id, type: 'CHANGE'))
    assert_response(200)
  end
  it('show object not present change') do
    get(:show, controller_params(id: 999, type: 'CHANGE'))
    assert_response(404)
  end
  it('show fails with stats include in v2') do
    get(:show, controller_params(id: change.display_id, type: 'CHANGE', include: 'stats'))
    assert_response(200)
    get(:show, controller_params(id: change.display_id, type: 'CHANGE', include: 'requester'))
    assert_response(400)
    get(:show, controller_params(id: change.display_id, type: 'CHANGE', include: 'requester, stats'))
    assert_response(400)
  end
  it('create change') do
    params = change_params
    post(:create, construct_params({ type: 'CHANGE' }, params))
    result = parse_response(@response.body)
    assert_response(201)
  end

  it('should not create change when planned_end_date is less than 1991') do
    params = change_params
    params[:planned_end_date] = '1970-01-10T00:00:00Z'
    post(:create, construct_params({ type: 'CHANGE' }, params))
    assert_equal(400, @response.response_code)
  end

  it('should not create change when planned_start_date is less than 1991') do
    params = change_params
    params[:planned_start_date] = '1989-01-10T00:00:00Z'
    post(:create, construct_params({ type: 'CHANGE' }, params))
    assert_equal(400, @response.response_code)
  end

  it('should not update change when planned_end_date is less than 1991') do
    test_change = create_change
    params = { planned_end_date: '1970-01-10T00:00:00Z' }
    post(:update, construct_params({ type: 'CHANGE', id: test_change.reload.display_id }, params))
    assert_equal(400, @response.response_code)
  end

  it('should not update change when planned_start_date is less than 1991') do
    test_change = create_change
    params = { planned_start_date: '1970-01-10T00:00:00Z' }
    post(:update, construct_params({ type: 'CHANGE', id: test_change.reload.display_id }, params))
    assert_equal(400, @response.response_code)
  end

  it 'create change without description should set description to empty string' do
    make_change_field('default_description', false)
    params_hash = { email: Faker::Internet.email, subject: ("New change subject #{(Time.zone.now.to_f * 1000).to_i}"),
                    priority: 1, status: 1, change_type: 1, impact: 1, risk: 1, planned_start_date: (DateTime.now + 1.day).utc.iso8601, agent_id: @agent.id,
                    planned_end_date: (DateTime.now + 2.days).utc.iso8601}
    post(:create, construct_params({ type: 'CHANGE' }, params_hash))
    response_hash = parse_response(@response.body)
    expect(response_hash['change']['description']).to eq('')
    expect(response_hash['change']['description_text']).to eq('')
  end

  it 'not create change when invalid planning start and end date is sent' do
    params_hash = { email: Faker::Internet.email, subject: ("New change subject #{(Time.zone.now.to_f * 1000).to_i}"),
                    priority: 1, status: 1, change_type: 1, impact: 1, risk: 1, planned_start_date: Time.now.to_i, agent_id: @agent.id,
                    planned_end_date: Time.now.to_i, description: 'dummy' }
    post(:create, construct_params({ type: 'CHANGE' }, params_hash))
    expect(response.status).to eq(400)
    expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('planned_start_date', "The value provided is of type Integer.It should be a valid date in the 'combined date and time ISO8601' format", code: :invalid_date_params),
      bad_request_error_pattern('planned_end_date', "The value provided is of type Integer.It should be a valid date in the 'combined date and time ISO8601' format", code: :invalid_date_params)])
  end

  it('create for private api with firstname email format') do
    begin
      (stub_private_api
       first_name = 'Testname'
       email = "#{Time.now.to_i}test@test.com"
       email_format = "#{first_name} <#{email}>"
       params = change_params.merge!(email: email_format)
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(201)
       result = JSON.parse(response.body)
       change = @account.reload.itil_changes.find_by(display_id: result['change']['id'])
       expect(first_name).to(eq(change.requester.first_name))
       expect(email).to(eq(change.requester.email)))
    ensure
      (stub_public_api
       change&.requester&.destroy
       change&.destroy)
    end
  end
  it('create for private api with firstname lastname email format') do
    begin
      (stub_private_api
       first_name = 'Testfirstname'
       last_name = 'Testlastname'
       email = "#{Time.now.to_i}test@test.com"
       email_format = "#{first_name} #{last_name} <#{email}>"
       params = change_params.merge!(email: email_format)
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(201)
       result = JSON.parse(response.body)
       change = @account.reload.itil_changes.find_by(display_id: result['change']['id'])
       expect(first_name).to(eq(change.requester.first_name))
       expect(last_name).to(eq(change.requester.last_name))
       expect(email).to(eq(change.requester.email)))
    ensure
      (stub_public_api
       change&.requester&.destroy
       change&.destroy)
    end
  end
  it 'create private change without description should set description to empty string' do
    stub_private_api
    make_change_field('default_description', false)
    params_hash = { email: Faker::Internet.email, subject: ("New change subject #{(Time.zone.now.to_f * 1000).to_i}"),
                    priority: 1, status: 1, change_type: 1, impact: 1, risk: 1, planned_start_date: (DateTime.now + 1.day).utc.iso8601, agent_id: @agent.id,
                    planned_end_date: (DateTime.now + 2.days).utc.iso8601}
    post(:create, construct_params({ type: 'CHANGE' }, params_hash))
    response_hash = parse_response(@response.body)
    expect(response_hash['change']['description']).to eq('')
    expect(response_hash['change']['description_text']).to eq('')
    ensure
      stub_public_api
  end
  it('create for private api with email format') do
    begin
      (stub_private_api
       email = "#{Time.now.to_i}test@test.com"
       params = change_params.merge!(email: ("<#{email}>"))
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(201)
       result = JSON.parse(response.body)
       change = @account.reload.itil_changes.find_by(display_id: result['change']['id'])
       expect(email).to(eq(change.requester.email)))
    ensure
      (stub_public_api
       change&.requester&.destroy
       change&.destroy)
    end
  end

  it 'should allow to update change with deactivated user in lookup field value' do
    allow_any_instance_of(Account).to receive(:itsm_inactive_usr_lookup?).and_return(true)
    custom_field = create_change_lookup_field
    user = @account.users.where.not(id: change_access_agent.id).sample
    user.deleted = true
    user.save(validate: false)
    change = create_change({ planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 1.hour) })
    params = { custom_fields: { custom_field.field_display_name => user.id } }
    put :update, params: construct_params({ type: 'CHANGE', id: change.display_id }, params)[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
  end

  def enable_move_ws_checks
    @accessible_workspace = create_workspaces({template_type: 1})
    @agent.user_roles.each do |user_role|
      RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: @accessible_workspace.display_id}).call
    end
    test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_ci view_changes manage_changes delete_changes edit_changes move_changes])
    role_hash = {role_id: test_role.id, workspace_id: @accessible_workspace.display_id}
    RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: @agent}).call
    @agent.workspace_privileges.create(workspace_id: @accessible_workspace.display_id)
  end

  def disable_move_ws_checks
    @agent.user_roles.each do |user_role|
      RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: Workspace.primary_workspace_display_id}).call
    end
    @agent.workspace_privileges.find_by(workspace_id: Workspace.primary_workspace_display_id).try(:destroy)
  end

  it("move workspace") do
    begin
      enable_move_ws_checks
      primary_workspace = Workspace.primary_workspace
      test_role = @account.roles.find_by(name: 'Account Admin')
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      group = create_group(@account, workspace_id: Workspace.primary_workspace.display_id)
      allow_any_instance_of(described_class).to(receive(:validate_workspace_id).and_return(true))
      allow_any_instance_of(described_class).to(receive(:sanitize_move_ws_params).and_return(true))
      agent_group = @agent.agent_groups.create(group_id: group.id, observer: false, workspace_id: Workspace.primary_workspace.display_id)
      change = create_change(workspace_id: Workspace.primary_workspace_display_id)
      params = { workspace_id: Workspace.primary_workspace_display_id, group_id: group.id, owner_id: agent_group.user_id }
      put(:move_workspace, construct_params({ type: 'CHANGE', id: change.display_id }.merge(params), params))
      assert_response(200)
      allow_any_instance_of(Itil::Change).to(receive(:save).and_return(false))
      allow_any_instance_of(Itil::Change).to(receive(:errors).and_return(error: 'Not valid'))
      put(:move_workspace, construct_params({ type: 'CHANGE', id: change.display_id }.merge(params), params))
      assert_response(400)
    ensure
      group&.destroy
      agent_group&.destroy
      change&.destroy
      disable_move_ws_checks
    end
  end
  it('move workspace invalid values') do
    begin
      (enable_move_ws_checks
       change = create_change(workspace_id: Workspace.primary_workspace_display_id)
       group = create_group(@account, workspace_id: Workspace.primary_workspace.display_id)
       params = { workspace_id: (Workspace::GLOBAL_WORKSPACE_DISPLAY_ID), group_id: group.id, owner_id: @agent.id }
       put(:move_workspace, construct_params({ type: 'CHANGE', id: change.display_id }.merge(params), params))
       assert_response(400)
       move_workspace = @account.workspaces.create(name: 'Test move workspace', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:facilities], primary: 0)
       invalid_params = { workspace_id: move_workspace.display_id, group_id: group.id, owner_id: @agent.id }
       put(:move_workspace, construct_params({ type: 'CHANGE', id: change.display_id }.merge(invalid_params), invalid_params))
       assert_response(400))
    ensure
      move_workspace&.destroy
      change&.destroy
      group&.destroy
      disable_move_ws_checks
    end
  end
  it('create for private api with plain email format') do
    begin
      (stub_private_api
       email = "#{Time.now.to_i}test@test.com"
       params = change_params.merge!(email: email)
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(201)
       result = JSON.parse(response.body)
       change = @account.reload.itil_changes.find_by(display_id: result['change']['id'])
       expect(email).to(eq(change.requester.email)))
    ensure
      (stub_public_api
       change&.requester&.destroy
       change&.destroy)
    end
  end
  it('create for public api with firstname email format') do
    first_name = 'Testname'
    email = "#{Time.now.to_i}test@test.com"
    email_format = "#{first_name} <#{email}>"
    params = change_params.merge!(email: email_format)
    post(:create, construct_params({ type: 'CHANGE' }, params))
    assert_response(400)
  end
  it('create for public api with firstname lastname email format') do
    first_name = 'Testfirstname'
    last_name = 'Testlastname'
    email = "#{Time.now.to_i}test@test.com"
    email_format = "#{first_name} #{last_name} <#{email}>"
    params = change_params.merge!(email: email_format)
    post(:create, construct_params({ type: 'CHANGE' }, params))
    assert_response(400)
  end
  it('create for public api with email format') do
    email = "#{Time.now.to_i}test@test.com"
    params = change_params.merge!(email: ("<#{email}>"))
    post(:create, construct_params({ type: 'CHANGE' }, params))
    assert_response(400)
  end
  it('create for public api with plain email format') do
    begin
      (email = "#{Time.now.to_i}test@test.com"
       params = change_params.merge!(email: email)
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(201)
       result = JSON.parse(response.body)
       change = @account.reload.itil_changes.find_by(display_id: result['change']['id'])
       expect(email).to(eq(change.requester.email)))
    ensure
      (change&.requester&.destroy
       change&.destroy)
    end
  end
  it('create change with asset') do
    item_type = @account.ci_types.first
    config_item = item_type.config_items.build(name: Faker::Name.name, user_id: User.current.id, created_by: User.current.id)
    config_item.save!
    params = change_params.merge(assets: ([{ display_id: config_item.display_id }]))
    post(:create, construct_params({ type: 'CHANGE' }, params))
    assert_includes(@account.itil_changes.last.config_items.pluck(:display_id), config_item.display_id)
    assert_response(201)
  end
  it('asset error without cmdb feature') do
    begin
      (@account.remove_feature(:cmdb)
       @account.reset_feature_from_cache_variable
       params = change_params.merge(assets: ([{ display_id: rand(9) }]))
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(400))
    ensure
      (@account.add_feature(:cmdb)
       @account.reset_feature_from_cache_variable)
    end
  end
  it('invalid asset error') do
    begin
      (allow_any_instance_of(Account).to(receive(:config_items).and_return(Cmdb::ConfigItem.none))
       params = change_params.merge(assets: ([{ display_id: rand(9) }]))
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(400))
    ensure
    end
  end
  it('update change asset') do
    item_type = @account.ci_types.first
    config_item = item_type.config_items.build(name: Faker::Name.name, user_id: User.current.id, created_by: User.current.id)
    config_item.save!
    test_change = create_change
    params = update_change_params_hash.merge(assets: ([{ display_id: config_item.display_id }]))
    post(:update, construct_params({ type: 'CHANGE', id: test_change.display_id }, params))
    assert_includes(@account.itil_changes.last.config_items.pluck(:display_id), config_item.display_id)
    assert_response(200)
  end
  it 'update change requester' do
    test_change = create_change
    params = update_change_params_hash
    old_change_requester_id = test_change.requester_id
    post(:update, construct_params({ type: 'CHANGE', id: test_change.display_id }, params))
    assert_response(200)
    result = JSON.parse(response.body)
    expect(params['requester_id']).to_not eql(old_change_requester_id)
    expect(result['change']['requester_id']).to eql(params[:requester_id])
  end
  it('create fail for user without access to asset') do
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow_any_instance_of(User).to receive(:privilege?).with(:view_ci).and_return(false)
    item_type = @account.ci_types.first
    config_item = item_type.config_items.build(name: Faker::Name.name)
    config_item.save!
    extra_params = { assets: ([{ display_id: config_item.display_id }])}
    params = change_params.merge!(extra_params)
    post(:create, params: construct_params({ type: 'CHANGE' }, params)[:params])
    assert_response(400)
  end
  it('create fail with asset and maintenance window') do
    mwindow = create_change_window
    item_type = @account.ci_types.first
    config_item = item_type.config_items.build(name: Faker::Name.name)
    config_item.save!
    extra_params = { maintenance_window: ({ id: mwindow.id }), assets: ([{ display_id: config_item.display_id }])}
    params = change_params.merge!(extra_params)
    post(:create, params: construct_params({ type: 'CHANGE' }, params)[:params])
    assert_response(400)
  end
  it('create json match change') do
    params = change_params
    post(:create, construct_params({ type: 'CHANGE' }, params))
    result = parse_response(@response.body)
    match_json(change_pattern(params, Itil::Change.last))
    assert_response(201)
  end
  it('create with owner id not in group') do
    group = create_group(@account)
    params = change_params.merge!(group_id: group.id)
    post(:create, construct_params({ type: 'CHANGE' }, params))
    match_json([bad_request_error_pattern('agent_id', "Assigned agent isn't a member of the group.")])
    assert_response(400)
  end
  it('create with maintenance window') do
    params = change_params
    workspace_id = @create_group.workspace_id || Workspace.primary_workspace.display_id
    mwindow = create_change_window(workspace_id: workspace_id)
    params = params.merge(maintenance_window: ({ id: mwindow.id }))
    post(:create, construct_params({ type: 'CHANGE' }, params))
    match_json(change_pattern(params, Itil::Change.last))
    assert_response(201)
  end
  it('create with invalid maintenance window') do
    mwindow = create_change_window
    mwindow.locked = 1
    mwindow.save!
    params = change_params.merge!(maintenance_window: ({ id: mwindow.id }))
    post(:create, construct_params({ type: 'CHANGE' }, params))
    assert_response(400)
  end
  it('create change without status') do
    add_state_flow(3)
    params = change_params
    params[:change_type] = 2
    params.delete(:status)
    post(:create, construct_params({ type: 'CHANGE' }, params))
    assert_response(201)
    expect((JSON.parse(response.body)['change']['status'] == 1)).to(be_truthy)
  end
  it('index with my open change') do
    Itil::Change.first.update(status: 1, owner_id: @agent.id, deleted: false)
    stub_search_response('change')
    get(:index, controller_params(filter_name: 'my_open', type: 'CHANGE'))
    assert_response(200)
    response = parse_response(@response.body)
    expect(response.size).to(eq(1))
  end
  it('index with unassigned change') do
    Itil::Change.update_all(owner_id: (@agent_id))
    Itil::Change.first.update(owner_id: nil, deleted: false)
    stub_search_response('change')
    get(:index, controller_params(filter_name: 'my_open', type: 'CHANGE'))
    assert_response(200)
    response = parse_response(@response.body)
    expect(response.size).to(eq(1))
  end
  it('index with closed change') do
    Itil::Change.update_all(status: 1)
    Itil::Change.first.update(status: 6, deleted: false)
    stub_search_response('change')
    get(:index, controller_params(filter_name: 'closed', type: 'CHANGE'))
    assert_response(200)
    response = parse_response(@response.body)
    expect(response.size).to(eq(1))
  end
  it('index with deleted change') do
    Itil::Change.first.update(deleted: true)
    stub_search_response('change')
    get(:index, controller_params(filter_name: 'deleted', type: 'CHANGE'))
    assert_response(200)
  end
  it('index with release requested change') do
    Itil::Change.first.update(deleted: false, status: 4)
    stub_search_response('change')
    get(:index, controller_params(filter_name: 'release_requested', type: 'CHANGE'))
    assert_response(200)
    response = parse_response(@response.body)
    expect(response.size).to(eq(1))
  end
  it('show with stats change') do
    change.update_column(:deleted, false)
    get(:show, controller_params(id: change.display_id, include: 'stats', type: 'CHANGE'))
    assert_response(200)
  end
  it('index with default filter order type change') do
    Itil::Change.update_all(created_at: 3.months.ago)
    Itil::Change.first.update(created_at: 1.month.ago, deleted: false)
    stub_search_response('change')
    get(:index, controller_params(order_type: 'asc', type: 'CHANGE'))
    assert_response(200)
    response = parse_response(@response.body)
    expect(response.size).to(eq(1))
  end
  it('index with dates change') do
    stub_search_response('change')
    get(:index, controller_params(updated_since: Time.zone.now.iso8601, type: 'CHANGE'))
    assert_response(200)
    response = parse_response(@response.body)
    expect(response.size).to(eq(1))
    chg = Itil::Change.first
    chg.update_column(:created_at, 1.day.from_now)
    get(:index, controller_params(updated_since: Time.zone.now.iso8601, type: 'CHANGE'))
    assert_response(200)
    response = parse_response(@response.body)
    expect(response.size).to(eq(1))
    chg.update_column(:updated_at, 1.day.from_now)
    get(:index, controller_params(updated_since: Time.zone.now.iso8601, type: 'CHANGE'))
    assert_response(200)
    response = parse_response(@response.body)
    expect(response.size).to(eq(1))
  end

  it('index should fetch from search') do
    stub_search_response('change')
    get(:index, controller_params(filter_name: 'my_open', type: 'CHANGE'))
    assert_response(200)
    response = parse_response(@response.body)
    expect(response['changes'].size).to(eq(2))
  end

  it('index should fetch from search with saved custom filter') do
    stub_search_response('change')
    get(:index, controller_params(view: @account.change_filters.find_by(name: 'My Changes', model_class_name: 'Itil::Change').id, type: 'CHANGE'))
    assert_response(200)
    response = parse_response(@response.body)
    expect(response['changes'].size).to(eq(2))
  end

  it('index should fetch from search with individual filters') do
    stub_search_response('change')
    get(:index, controller_params(filter_name: 'my_open', type: 'CHANGE', requester_id: @agent.id, workspace_id: 0, updated_since: Time.zone.now.iso8601))
    assert_response(200)
    response = parse_response(@response.body)
    expect(response['changes'].size).to(eq(2))
  end

  it('index should fetch from search with query') do
    stub_search_response('change')
    get(:index, controller_params(query: 'status: 1'.to_json, type: 'CHANGE', requester_id: @agent.id, workspace_id: 0, updated_since: Time.zone.now.iso8601))
    assert_response(200)
    response = parse_response(@response.body)
    expect(response['changes'].size).to(eq(2))
  end

  it('index should throw 400 with query and filter_name both passed') do
    stub_search_response('change')
    get(:index, controller_params(query: 'status: 1'.to_json, type: 'CHANGE', filter_name: 'my_open'))
    assert_response(400)
  end

  it('index should throw 400 with view and filter_name both passed') do
    stub_search_response('change')
    get(:index, controller_params(view: 'deleted', type: 'CHANGE', filter_name: 'my_open'))
    assert_response(400)
  end

  it('index should throw 400 with view and query passed') do
    stub_search_response('change')
    get(:index, controller_params(query: 'status: 1'.to_json, view: 'deleted', type: 'CHANGE'))
    assert_response(400)
  end

  it('index should throw 400 with invalid query') do
    stub_search_response('change')
    get(:index, controller_params(query: 'abcd: 1234'.to_json, type: 'CHANGE'))
    assert_response(400)
  end

  it('index should throw 400 with invalid query field value') do
    stub_search_response('change')
    number_field = create_custom_field('change', field_type: 'custom_number')
    cb_field = create_custom_field('change', field_type: 'custom_checkbox')
    get(:index, controller_params(query: "#{number_field.field_display_name}: abcd AND #{cb_field.field_display_name}: false".to_json, type: 'CHANGE'))
    assert_response(400)
  end

  it('index should throw 400 with invalid query field value - ms_dropdown') do
    stub_search_response('change')
    ms_dropdown_field = create_custom_field('change', field_type: 'custom_multi_select_dropdown', picklist_values_attributes: [{value: 'abcd'}, {value: 'cdef'}])
    display_name = ms_dropdown_field.field_display_name
    ms_dropdown_field.update(name: "msf_#{ms_dropdown_field.name}")
    get(:index, controller_params(query: "#{display_name}: invalid".to_json, type: 'CHANGE'))
    assert_response(400)
  end

  it('index should return 200 response with valid query field value - ms_dropdown') do
    stub_search_response('change')
    ms_dropdown_field = create_custom_field('change', field_type: 'custom_multi_select_dropdown', picklist_values_attributes: [{value: 'abcd'}, {value: 'cdef'}])
    display_name = ms_dropdown_field.field_display_name
    expect(clean_field_name(ms_dropdown_field)).to(eq(display_name))
    expect(clean_choice('choice1')).to(eq('choice1'))

    ms_dropdown_field.update(name: "msf_#{ms_dropdown_field.name}")
    get(:index, controller_params(query: "#{display_name}: abcd".to_json, type: 'CHANGE'))
    assert_response(200)
    response = parse_response(@response.body)
    expect(response['changes'].size).to(eq(2))
  end

  it('index should return 200 response with valid query field value - decimal') do
    @account.workspaces.primary_workspace.make_current
    stub_search_response('change')
    decimal_field = create_custom_field('change', field_type: 'custom_decimal')
    get(:index, controller_params(query: "#{decimal_field.field_display_name}: 33.22".to_json, type: 'CHANGE'))
    assert_response(200)
    response = parse_response(@response.body)
    expect(response['changes'].size).to(eq(2))
  end

  it('index should return 200 response with valid query field value - decimal - not operator') do
    @account.workspaces.primary_workspace.make_current
    stub_search_response('change')
    decimal_field = create_custom_field('change', field_type: 'custom_decimal')
    get(:index, controller_params(query: "#{decimal_field.field_display_name}!: 33.22".to_json, type: 'CHANGE'))
    assert_response(200)
    response = parse_response(@response.body)
    expect(response['changes'].size).to(eq(2))
  end

  %w(lookup multi_lookup).each do |lookup_type|
    it("index should return 200 response with valid query field value - #{lookup_type}") do
      stub_search_response('change')
      field_name = "test_field_#{lookup_type}"
      field = send("create_change_#{lookup_type}_field".to_sym, { field_alias: field_name, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users] })
      field.workspace.make_current
      get(:index, controller_params(query: "#{field_name}: #{Account.current.users.first.id}".to_json, type: 'CHANGE'))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['changes'].size).to(eq(2))
    end
  end

  it('index should throw 302 and search is down') do
    get(:index, controller_params(filter_name: 'my_open', type: 'CHANGE'))
    assert_response(302)
  end

  it 'should not throw an error when query contains single qoute is present in the search query' do
    query = "\"email:'test'user@fw.com'\""
    add_new_user(@account, email: "test'user@fw.com")
    stub_search_response('change')
    get(:index, controller_params(query: query, type: 'CHANGE'))
    assert_response 200
    response = parse_response(@response.body)
    expect(response['changes'].size).to(eq(2))
  end

  it('destroy invalid id change') do
    delete(:destroy, construct_params(id: '78798', type: 'CHANGE'))
    assert_response(:missing)
  end
  it('destroy change') do
    change = create_change(change_params)
    change.reload
    delete(:destroy, construct_params(id: change.display_id, type: 'CHANGE'))
    assert_response(204)
  end
  it('restore change') do
    params_hash = update_change_params_hash.merge(deleted: true)
    put(:update, construct_params({ id: Itil::Change.first.display_id, type: 'CHANGE' }, params_hash))
    allow(@controller).to receive(:after_load_object).and_return(true)
    put(:restore, construct_params(id: Itil::Change.first.display_id, type: 'CHANGE'))
    assert_response(204)
  end
  it('update empty params change') do
    params_hash = {}
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(400)
  end
  it('update extra params invalid change') do
    params_hash = update_change_params_hash.merge(junk: 'test', description_html: 'test')
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(400)
    match_json([bad_request_error_pattern('junk', :invalid_field), bad_request_error_pattern('description_html', :invalid_field)])
  end
  it('update email format invalid change') do
    params_hash = update_change_params_hash.merge(email: 'test@', requester_id: nil)
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(400)
  end
  it('update presence requester id invalid change') do
    params_hash = update_change_params_hash.except(:email).merge(requester_id: nil)
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(400)
  end
  it('update numericality invalid change') do
    params_hash = update_change_params_hash.merge(requester_id: 'yu', agent_id: 'io', group_id: 'g')
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(400)
  end
  it('update change') do
    change = create_change(change_params)
    change.reload
    params_hash = update_change_params_hash.merge(category: 'Hardware', sub_category: 'Computer', item_category: 'Mac')
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    match_json(change_pattern(params_hash, change))
    assert_response(200)
  end
  it('create planning details change') do
    params = { change_impact: ({ description: '<b>test change impact</b>' }), change_plan: ({ description: '<div>test change plan</div>' }), change_reason: ({ description: '<b>test change reason</b>' }), backout_plan: ({ description: '<b>test backout plan</b>' }) }
    change_params = update_change_params_hash.merge(params)
    post(:create, construct_params({ type: 'CHANGE' }, change_params))
    assert_response(201)
  end
  it('create change planning fields') do
    begin
      (custom_planning_field = @account.change_planning_fields.build(label: Faker::Lorem.characters(number: 10), field_type: 'planning_field', field_options: ({ 'meta' => ({ visible_in_portal: true, editable_in_portal: true, required_in_portal: false }) }), description: '', active: true, position: 22, choices: ([]))
       custom_planning_field.name = Faker::Lorem.word
       custom_planning_field.save
       change_params = update_change_params_hash
       @account.clear_change_planning_fields_from_cache
       @account.reload
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(201))
    ensure
      @account.change_planning_fields.custom_fields&.destroy_all
    end
  end
  it('update change planning fields') do
    begin
      custom_planning_field = @account.change_planning_fields.build(label: Faker::Lorem.characters(number: 10), field_type: 'planning_field', field_options: ({ 'meta' => ({ visible_in_portal: true, editable_in_portal: true, required_in_portal: false }) }), description: '', active: true, position: 22, choices: ([]))
      custom_planning_field.name = 'cf_planning_test'
      custom_planning_field.save
      change_params = update_change_params_hash
      @account.clear_change_planning_fields_from_cache
      @account.reload
      put(:update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, change_params))
      parse_response(@response.body)
      assert_response(200)
    ensure
      @account.change_planning_fields.custom_fields&.destroy_all
    end
  end
  it('change create with custom number') do
    begin
      change_params = update_change_params_hash
      custom_field = create_custom_field('change', field_type: 'custom_number')
      @account.clear_change_fields_from_cache
      custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
      change_params['custom_fields'] = { custom_field_name => rand((0..100)) }
      @account.reload
      post(:create, construct_params({ type: 'CHANGE' }, change_params))
      result = parse_response(@response.body)
      assert_response(201)
      expect((result['change']['custom_fields'][custom_field_name] == change_params['custom_fields'][custom_field_name])).to(be_truthy)
      match_json(change_pattern(change_params, Itil::Change.last))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change create with custom checkbox') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change', field_type: 'custom_checkbox')
       @account.clear_change_fields_from_cache
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       change_params['custom_fields'] = { custom_field_name => true }
       @account.reload
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(201)
       expect((result['change']['custom_fields'][custom_field_name] == change_params['custom_fields'][custom_field_name])).to(be_truthy)
       match_json(change_pattern(change_params, Itil::Change.last)))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change create with custom text') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change', field_type: 'custom_text')
       @account.clear_change_fields_from_cache
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       change_params['custom_fields'] = { custom_field_name => 'custom_text' }
       @account.reload
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(201)
       expect((result['change']['custom_fields'][custom_field_name] == change_params['custom_fields'][custom_field_name])).to(be_truthy)
       match_json(change_pattern(change_params, Itil::Change.last)))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change create with custom paragraph') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change', field_type: 'custom_paragraph')
       @account.clear_change_fields_from_cache
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       change_params['custom_fields'] = { custom_field_name => Faker::Lorem.paragraph }
       @account.reload
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(201)
       expect((result['change']['custom_fields'][custom_field_name] == change_params['custom_fields'][custom_field_name])).to(be_truthy)
       match_json(change_pattern(change_params, Itil::Change.last)))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change create with custom date') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change', field_type: 'custom_date')
       @account.clear_change_fields_from_cache
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       date = Faker::Date.forward.to_s
       change_params['custom_fields'] = { custom_field_name => date }
       @account.reload
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(201)
       expect((result['change']['custom_fields'][custom_field_name] =~ %r{^\d\d\d\d[- /.](0[1-9]|1[012])[- /.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\d((Z|z)|[+]\d\d:\d\d)$})).to(be_truthy)
       match_json(change_pattern(change_params, Itil::Change.last)))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change create with custom decimal') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change', field_type: 'custom_decimal')
       @account.clear_change_fields_from_cache
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       change_params['custom_fields'] = { custom_field_name => 0.19 }
       @account.reload
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(201)
       expect((result['change']['custom_fields'][custom_field_name] == change_params['custom_fields'][custom_field_name].to_s)).to(be_truthy))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change create with custom dropdown') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change')
       @account.clear_change_fields_from_cache
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       change_params['custom_fields'] = { custom_field_name => custom_field.reload.choices.first[0] }
       @account.reload
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(201)
       expect((result['change']['custom_fields'][custom_field_name] == custom_field.choices.first[0])).to(be_truthy))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change create with custom dependent field') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change', field_type: 'nested_field')
       @account.clear_change_fields_from_cache
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       change_params['custom_fields'] = { custom_field_name => custom_field.reload.choices.first[0] }
       custom_field.nested_levels.each do |field|
         change_params['custom_fields'][field[:name].split('_')[(0...-1)].join('_')] = custom_field.api_nested_choices[custom_field.reload.choices.first[0]].keys[0] if field[:level] == 2
         change_params['custom_fields'][field[:name].split('_')[(0...-1)].join('_')] = custom_field.api_nested_choices[custom_field.reload.choices.first[0]].values[0][0] if field[:level] == 3
       end
       @account.reload
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(201)
       expect((result['change']['custom_fields'][custom_field_name] == custom_field.choices.first[0])).to(be_truthy)
       custom_field.nested_levels.each do |field|
         expect((result['change']['custom_fields'][field[:name].split('_')[(0...-1)].join('_')] == custom_field.api_nested_choices[custom_field.reload.choices.first[0]].keys[0])).to(be_truthy) if field[:level] == 2
         expect((result['change']['custom_fields'][field[:name].split('_')[(0...-1)].join('_')] == custom_field.api_nested_choices[custom_field.reload.choices.first[0]].values[0][0])).to(be_truthy) if field[:level] == 3
       end)
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change create with multiselect field') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_change_multiselect_dropdown_field
       @account.clear_change_fields_from_cache
       change_params['custom_fields'] = { custom_field.field_display_name => custom_field.picklist_values.pluck(:value) }
       @account.reload
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(201)
       expect((result['change']['custom_fields'][custom_field.field_display_name] == custom_field.picklist_values.pluck(:value))).to(be_truthy))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change update with multiselect field') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_change_multiselect_dropdown_field
       @account.clear_change_fields_from_cache
       change = create_change(change_params)
       change_params['custom_fields'] = { custom_field.field_display_name => custom_field.picklist_values.pluck(:value) }
       @account.reload
       put(:update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(200)
       expect((result['change']['custom_fields'][custom_field.field_display_name] == custom_field.picklist_values.pluck(:value))).to(be_truthy))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  def unescaped_multiselect_choies(custom_field)
    custom_field.picklist_values.pluck(:value).each_with_object([]) do |value, list|
      (list << CGI.unescapeHTML(value))
    end
  end
  it('change create with multiselect field escaped label') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_change_multiselect_dropdown_field(nil, true)
       @account.clear_change_fields_from_cache
       change_params['custom_fields'] = { custom_field.field_display_name => custom_field.picklist_values.pluck(:value) }
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       assert_response(201)
       result = parse_response(@response.body)
       expect(unescaped_multiselect_choies(custom_field)).to(eq(result['change']['custom_fields'][custom_field.field_display_name])))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change update with multiselect field escaped label') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_change_multiselect_dropdown_field(nil, true)
       @account.clear_change_fields_from_cache
       change = create_change(change_params)
       change_params['custom_fields'] = { custom_field.field_display_name => custom_field.picklist_values.pluck(:value) }
       put(:update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(200)
       expect(unescaped_multiselect_choies(custom_field)).to(eq(result['change']['custom_fields'][custom_field.field_display_name])))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change update with custom number') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change', field_type: 'custom_number')
       @account.clear_change_fields_from_cache
       change = create_change(change_params)
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       change_params['custom_fields'] = { custom_field_name => rand((0..100)) }
       put(:update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(200)
       expect((result['change']['custom_fields'][custom_field_name] == change_params['custom_fields'][custom_field_name])).to(be_truthy)
       match_json(change_pattern(change_params, Itil::Change.last)))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change update with custom checkbox') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change', field_type: 'custom_checkbox')
       @account.clear_change_fields_from_cache
       change = create_change(change_params)
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       change_params['custom_fields'] = { custom_field_name => false }
       put(:update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(200)
       expect((result['change']['custom_fields'][custom_field_name] == change_params['custom_fields'][custom_field_name])).to(be_truthy)
       match_json(change_pattern(change_params, Itil::Change.last)))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change update with custom text') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change', field_type: 'custom_text')
       @account.clear_change_fields_from_cache
       change = create_change(change_params)
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       change_params['custom_fields'] = { custom_field_name => 'test_custom_text' }
       put(:update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(200)
       expect((result['change']['custom_fields'][custom_field_name] == change_params['custom_fields'][custom_field_name])).to(be_truthy)
       match_json(change_pattern(change_params, Itil::Change.last)))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change update with custom paragraph') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change', field_type: 'custom_paragraph')
       @account.clear_change_fields_from_cache
       change = create_change(change_params)
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       change_params['custom_fields'] = { custom_field_name => Faker::Lorem.paragraph }
       put(:update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(200)
       expect((result['change']['custom_fields'][custom_field_name] == change_params['custom_fields'][custom_field_name])).to(be_truthy)
       match_json(change_pattern(change_params, Itil::Change.last)))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change update with custom date') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change', field_type: 'custom_date')
       @account.clear_change_fields_from_cache
       change = create_change(change_params)
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       change_params['custom_fields'] = { custom_field_name => Faker::Date.forward.to_s }
       put(:update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(200)
       expect((result['change']['custom_fields'][custom_field_name] =~ %r{^\d\d\d\d[- /.](0[1-9]|1[012])[- /.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\d((Z|z)|[+]\d\d:\d\d)$})).to(be_truthy)
       match_json(change_pattern(change_params, Itil::Change.last)))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change update with custom decimal') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change', field_type: 'custom_decimal')
       @account.clear_change_fields_from_cache
       change = create_change(change_params)
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       change_params['custom_fields'] = { custom_field_name => 0.19 }
       put(:update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(200)
       expect((result['change']['custom_fields'][custom_field_name] == change_params['custom_fields'][custom_field_name].to_s)).to(be_truthy))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('change update with custom dropdown') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change')
       @account.clear_change_fields_from_cache
       change = create_change(change_params)
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       change_params['custom_fields'] = { custom_field_name => custom_field.reload.choices.first[0] }
       put(:update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(200)
       expect((result['change']['custom_fields'][custom_field_name] == custom_field.reload.choices.first[0])).to(be_truthy))
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('set updated_at when custom field is updated') do
    change_params = update_change_params_hash
    custom_field = create_custom_field('change')
    @account.clear_change_fields_from_cache
    change = create_change(change_params)
    change.updated_at -= 1.day
    change.save
    old_updated_at = change.updated_at
    custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
    change_params['custom_fields'] = { custom_field_name => custom_field.reload.choices.first[0] }
    put(:update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, change_params))
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    change.reload
    expect(change.updated_at).to be > old_updated_at
  ensure
    custom_field.destroy
    @account.clear_change_fields_from_cache
  end
  it('change update with custom dependent field') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change', field_type: 'nested_field')
       @account.clear_change_fields_from_cache
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       change_params['custom_fields'] = { custom_field_name => custom_field.reload.choices.first[0] }
       custom_field.nested_levels.each do |field|
         change_params['custom_fields'][field[:name].split('_')[(0...-1)].join('_')] = custom_field.api_nested_choices[custom_field.reload.choices.first[0]].keys[0] if field[:level] == 2
         change_params['custom_fields'][field[:name].split('_')[(0...-1)].join('_')] = custom_field.api_nested_choices[custom_field.reload.choices.first[0]].values[0][0] if field[:level] == 3
       end
       @account.reload
       put(:update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(200)
       expect((result['change']['custom_fields'][custom_field_name] == custom_field.choices.first[0])).to(be_truthy)
       custom_field.nested_levels.each do |field|
         expect((result['change']['custom_fields'][field[:name].split('_')[(0...-1)].join('_')] == custom_field.api_nested_choices[custom_field.reload.choices.first[0]].keys[0])).to(be_truthy) if field[:level] == 2
         expect((result['change']['custom_fields'][field[:name].split('_')[(0...-1)].join('_')] == custom_field.api_nested_choices[custom_field.reload.choices.first[0]].values[0][0])).to(be_truthy) if field[:level] == 3
       end)
    ensure
      @account.change_fields.custom_fields.destroy_all
    end
  end
  it('create with same time in planned dates change') do
    planned_start_date = DateTime.now.utc.iso8601
    planned_end_date = DateTime.now.utc.iso8601
    params = change_params.merge(planned_start_date: planned_start_date, planned_end_date: planned_end_date)
    post(:create, construct_params({ type: 'CHANGE' }, params))
    assert_response(400)
  end
  it('create invalid user id change') do
    params = update_change_params_hash.except(:email).merge(requester_id: 898999)
    post(:create, construct_params({ type: 'CHANGE' }, params))
    assert_response(400)
  end
  it('update with invalid field change') do
    params = { test123: 'test' }
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params))
    assert_response(400)
  end
  it('fetch drop down values for priority') do
    begin
      (renamed_choice = Faker::Name.name
       priority_field = @account.change_fields.find_by(field_type: 'default_priority')
       priority_field.field_options = {}
       options = [{ 'value' => renamed_choice, 'enabled' => true, 'option_id' => 1 }]
       priority_field.field_options = { 'choices' => options }
       priority_field.save
       get(:fetch_drop_down_values, controller_params(assign: 'priority', type: 'CHANGE'))
       response_data = JSON.parse(response.body)
       expect(response_data.detect { |i| (i['id'] == 1) }['name']).to(eq(renamed_choice)))
    ensure
      priority_field.update_column(:field_options, { meta: ({ visible_in_portal: true, editable_in_portal: false, required_in_portal: false }) }.to_json)
    end
  end
  it('update with priority value of changes') do
    make_change_field('default_planned_start_date', false)
    make_change_field('default_planned_end_date', false)
    change = create_change

    # 1
    params_hash = { priority: 1 }
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(200)
    response_data = JSON.parse(response.body)['change']
    expect((response_data['priority'] == 1)).to(be_truthy)

    # 2
    params_hash = { priority: 2 }
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(200)
    response_data = JSON.parse(response.body)['change']
    expect((response_data['priority'] == 2)).to(be_truthy)

    # 3
    params_hash = { priority: 3 }
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(200)
    response_data = JSON.parse(response.body)['change']
    expect((response_data['priority'] == 3)).to(be_truthy)
  end
  it('update with invalid priority change') do
    params_hash = { priority: 5 }
    change = create_change
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(400)
  end
  it('update with type change') do
    make_change_field('default_planned_start_date', false)
    make_change_field('default_planned_end_date', false)
    params_hash = { change_type: 2 }
    change = create_change
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(200)
    response_data = JSON.parse(response.body)['change']
    expect((response_data['change_type'] == 2)).to(be_truthy)
  end
  it('update with invalid type change') do
    params_hash = { change_type: 9 }
    change = create_change
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(400)
  end
  it('update with invalid status change') do
    params_hash = { status: 'false' }
    change = create_change
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(400)
  end
  it('update with risk change') do
    make_change_field('default_planned_start_date', false)
    make_change_field('default_planned_end_date', false)
    params_hash = { risk: 2 }
    change = create_change
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(200)
    response_data = JSON.parse(response.body)['change']
    expect((response_data['risk'] == 2)).to(be_truthy)
  end
  it('update with agent id nil') do
    make_change_field('default_planned_start_date', false)
    make_change_field('default_planned_end_date', false)
    change = create_change
    change.update_column(:owner_id, @agent.id)
    expect(change.owner_id).to_not(be_nil)
    params_hash = { agent_id: nil }
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(200)
    response_data = JSON.parse(response.body)['change']
    expect(response_data['owner_id']).to(be_nil)
  end
  it('update with invalid agent change') do
    change = create_change
    params_hash = { agent_id: 1118 }
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(400)
  end
  it('update with agent id not in group') do
    make_change_field('default_planned_start_date', false)
    make_change_field('default_planned_end_date', false)
    change = create_change
    group = create_group(@account)
    params_hash = { agent_id: @agent.id, group_id: group.id }
    put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    match_json([bad_request_error_pattern('agent_id', "Assigned agent isn't a member of the group.")])
    assert_response(400)
  end
  it('restore load object not present change') do
    put(:restore, construct_params(id: 1999, type: 'CHANGE'))
    assert_response(:missing)
    expect(@response.body).to(eq(''))
  end
  it('get change fields') do
    @account.enable_log_v2_calls_from_mkp!
    get(:form_fields, controller_params(type: 'change'))
    assert_response(200)
  ensure
    @account.clear_log_v2_calls_from_mkp!
  end
  it("shouldn't get change fields with freschat headers") do
    request.headers['x-fw-client-id'] = 'freshchat'
    get(:form_fields, controller_params(type: 'change'))
    assert_response(404)
  end
  it('get form fields with enabling logs') do
    @account.enable_log_v2_calls_from_mkp!
    allow(Account).to receive(:current).and_return(nil)
    expect do
      get(:form_fields, controller_params(type: 'change'))
    end.to raise_error(NoMethodError)
  ensure
    @account.clear_log_v2_calls_from_mkp!
  end
  context 'get change fields v2 when user not have permission' do
    before(:each) do
      allow_any_instance_of(described_class).to receive(:api_current_user).and_call_original
      allow(@controller).to receive(:admin_module).and_return(true)
      allow_any_instance_of(Workspace).to receive(:restricted).and_return(true)
    end

    it 'when current workspace is not global workspace' do
      get(:api_form_fields, controller_params(type: 'change'))
    end

    it 'when current workspace is a global workspace' do
      global_workspace = Workspace.find_by(id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      allow(Workspace).to receive(:current).and_return(global_workspace)
      get(:api_form_fields, controller_params(type: 'change'))
    end

    after(:each) do
      assert_response(200)
      expect(parsed_response.include?('change_fields')).to(be_truthy)
    end
  end
  it('get change fields v2') do
    allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
    get(:api_form_fields, controller_params(type: 'change'))
    assert_response(200)
    # sla_timer key should not be available for status choices in public v2 response.
    result = JSON.parse(response.body)['change_fields']
    status_field = result.select { |item| item['field_type'] == 'default_status' }.first
    expect(status_field['choices'][0]['sla_timer']).to(eq(nil))
    # visible key should not be available for change type choices in public v2 response.
    type_field = result.select { |item| item['field_type'] == 'default_change_type' }.first
    expect(type_field['choices'][0]['visible']).to(eq(nil))
  ensure
    @account.clear_log_v2_calls_from_mkp!
  end
  it('get change fields private api') do
    begin
      stub_private_api
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      get(:api_form_fields, controller_params(version: 'private', type: 'change'))
      assert_response(200)
      # sla_timer key should be available for status choices in private response.
      result = JSON.parse(response.body)['change_fields']
      status_field = result.select { |item| item['field_type'] == 'default_status' }.first
      status_field['choices'].each do |status|
        expect(status.key?('sla_timer')).to(eq(true))
      end
      # visible key should be available for change type choices in private response.
      type_field = result.select { |item| item['field_type'] == 'default_change_type' }.first
      type_field['choices'].each do |status|
        expect(status.key?('visible')).to(eq(true))
      end
    ensure
      stub_public_api
    end
  end

  it('quick update of group for change success') do
    allow_any_instance_of(Ticket::TicketQuickUpdateDelegator).to receive(:valid?).and_return(true)
    group_id = create_group(@account, workspace_id: Workspace.primary_workspace.display_id).id
    test_change = create_change
    params = { id: test_change.display_id, value: group_id, assign: 'agent_group' }
    put(:quick_assign, construct_params(params.merge(type: 'CHANGE'), params))
    response_data = JSON.parse(response.body)
    test_change.reload
    expect(true).to(eq(response_data['success']))
    expect(group_id).to(eq(test_change.group_id))
    expect(test_change.owner_id).to(be_nil)
  end
  it('quick update of group for change failure') do
    begin
      (test_change = create_change
       params = { id: test_change.display_id, value: Faker::Number.number(digits: 21), assign: 'agent_group' }
       put(:quick_assign, construct_params(params.merge(type: 'CHANGE'), params))
       response_data = JSON.parse(response.body)
       expect(false).to(eq(response_data['success']))
       expect(I18n.t('cmdb.contract.invalid_group_id')).to(eq(response_data['failed_flash'][0])))
    ensure
      test_change.destroy
    end
  end
  it('quick update of agent for change success') do
    begin
      (test_change = create_change
       user_id = User.first.id
       params = { id: test_change.display_id, value: 0, sub_value: user_id, assign: 'agent_group' }
       put(:quick_assign, construct_params(params.merge(type: 'CHANGE'), params))
       response_data = JSON.parse(response.body)
       test_change.reload
       expect(true).to(eq(response_data['success']))
       expect(user_id).to(eq(test_change.owner_id))
       expect(test_change.group_id).to(be_nil))
    ensure
      test_change.destroy
    end
  end
  it('quick update of agent for change failure') do
    begin
      (test_change = create_change
       params = { id: test_change.display_id, value: 0, sub_value: Faker::Number.number(digits: 21), assign: 'agent_group' }
       put(:quick_assign, construct_params(params.merge(type: 'CHANGE'), params))
       response_data = JSON.parse(response.body)
       expect(false).to(eq(response_data['success']))
       expect(I18n.t('itil.change.tasks.invalid_agent')).to(eq(response_data['failed_flash'][0])))
    ensure
      test_change.destroy
    end
  end
  it('quick update of group agent for change with no agent and group success') do
    begin
      (test_change = create_change
       params = { id: test_change.display_id, value: 0, sub_value: 0, assign: 'agent_group' }
       put(:quick_assign, construct_params(params.merge(type: 'CHANGE'), params))
       response_data = JSON.parse(response.body)
       test_change.reload
       expect(true).to(eq(response_data['success']))
       expect(test_change.owner_id).to(be_nil)
       expect(test_change.group_id).to(be_nil))
    ensure
      test_change.destroy
    end
  end
  it('quick update of group agent for change failure') do
    begin
      test_change = create_change
      group_id = create_group(@account, workspace_id: Workspace.primary_workspace.display_id).id
      user_id = create_dummy_customer.id
      params = { id: test_change.display_id, value: group_id, sub_value: user_id, assign: 'agent_group' }
      put(:quick_assign, construct_params(params.merge(type: 'CHANGE'), params))
      response_data = JSON.parse(response.body)
      expect(false).to(eq(response_data['success']))
      expect('Not a valid Agent ID').to(eq(response_data['failed_flash'][0]))
    ensure
      test_change.destroy
    end
  end
  it('quick update of group agent for change with valid agent from group success') do
    begin
      test_change = create_change
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: Account.current.agents.ids)
      agent_id = group.agents.last.id
      params = { id: test_change.display_id, value: group.id, sub_value: agent_id, assign: 'agent_group' }
      put(:quick_assign, construct_params(params.merge(type: 'CHANGE'), params))
      response_data = JSON.parse(response.body)
      test_change.reload
      expect(true).to(eq(response_data['success']))
      expect(agent_id).to(eq(test_change.owner_id))
      expect(group.id).to(eq(test_change.group_id))
    ensure
      (test_change.destroy
       group.delete)
    end
  end
  it('quick update of group agent for change with valid agent as observer from group failure') do
    begin
      test_change = create_change
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: Account.current.agents.ids)
      agent_id = group.agents.last.id
      agentgroup = AgentGroup.find_by(user_id: agent_id, group_id: group.id)
      agentgroup.observer = true
      agentgroup.save!
      params = { id: test_change.display_id, value: group.id, sub_value: agent_id, assign: 'agent_group' }
      put(:quick_assign, construct_params(params.merge(type: 'CHANGE'), params))
      response_data = JSON.parse(response.body)
      expect(false).to(eq(response_data['success']))
      expect(I18n.t('cmdb.import.errors.agent_group_mismatch')).to(eq(response_data['failed_flash'][0]))
    ensure
      (test_change.destroy
       group.delete
       agentgroup.delete)
    end
  end
  it('quick update of group agent for change with mandatory group agent failure') do
    begin
      (make_change_field('default_group', true)
       make_change_field('default_agent', true)
       test_change = create_change
       params = { id: test_change.display_id, value: 0, sub_value: 0, assign: 'agent_group' }
       put(:quick_assign, construct_params(params.merge(type: 'CHANGE'), params))
       response_data = JSON.parse(response.body)
       expect(false).to(eq(response_data['success']))
       expect(I18n.t('js_translations.ticket_table_ui.mandatory_group_error')).to(eq(response_data['failed_flash'][0]))
       expect(I18n.t('js_translations.ticket_table_ui.mandatory_agent_error')).to(eq(response_data['failed_flash'][1])))
    ensure
      (test_change.destroy
       make_change_field('default_group', false)
       make_change_field('default_agent', false))
    end
  end
  it('quick update of group agent for change with mandatory agent group success') do
    begin
      test_change = create_change
      make_change_field('default_group', true)
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: Account.current.agents.ids)
      agent_id = group.agents.last.id
      params = { id: test_change.display_id, value: group.id, sub_value: agent_id, assign: 'agent_group' }
      put(:quick_assign, construct_params(params.merge(type: 'CHANGE'), params))
      response_data = JSON.parse(response.body)
      test_change.reload
      expect(true).to(eq(response_data['success']))
      expect(agent_id).to(eq(test_change.owner_id))
      expect(group.id).to(eq(test_change.group_id))
    ensure
      (test_change.destroy
       make_change_field('default_group', false)
       group.delete)
    end
  end
  def make_change_field(field_type, required)
    @account.change_fields.find_by(field_type: field_type).update(required: required)
  end
  it('get change fields private api array format') do
    begin
      (stub_private_api
       get(:api_form_fields, controller_params(version: 'private', type: 'change', array_format: true))
       assert_response(200))
    ensure
      stub_public_api
    end
  end
  it('private index change with pagination') do
    begin
      (stub_private_api
       per_page = 2
       page = 1
       get(:index, controller_params(type: 'CHANGE', page: page, per_page: per_page))
       meta = JSON.parse(response.body)['meta']
       changes = JSON.parse(response.body)['changes']
       assert_response(200)
       expect(meta['total_items'].present?).to(eq(true))
       expect(meta['total_pages'].present?).to(eq(true))
       expect(meta['current_page'].present?).to(eq(true))
       expect((changes.length <= per_page)).to(be_truthy)
       expect(response.headers['Link'].present?).to(eq(true)) if meta['total_items'] > (page * per_page))
    ensure
      stub_public_api
    end
  end
  it('private index change with translations') do
    begin
      (stub_private_api
       set_agent_locale_to_french
       request.headers['Accept-Language'] = 'fr'
       get(:index, controller_params(type: 'CHANGE'))
       changes = @account.itil_changes
       result = JSON.parse(response.body)['changes']
       assert_response(200)
       expect(:fr).to(eq(I18n.locale))
       result.each do |item|
         selected_change = changes.find { |change| (change.display_id == item['id']) }
         expect(selected_change&.status_name).to(eq(item['status_name']))
         expect(selected_change&.priority_name).to(eq(item['priority_name']))
       end)
    ensure
      (set_agent_locale_to_english
       I18n.locale = 'en'
       stub_public_api)
    end
  end
  it('private index with include') do
    begin
      (stub_private_api
       get(:index, controller_params(type: 'CHANGE', include: 'requester'))
       result = JSON.parse(response.body)['changes']
       assert_response(200)
       result.each { |chng| expect(chng.key?('requester')).to(eq(true)) })
    ensure
      stub_public_api
    end
  end
  it('private index with wrong format include') do
    begin
      (stub_private_api
       get(:index, controller_params(type: 'CHANGE', include: 123))
       assert_response(400))
    ensure
      stub_public_api
    end
  end
  it('private index with invalid include') do
    begin
      (stub_private_api
       get(:index, controller_params(type: 'CHANGE', include: 'agent'))
       assert_response(400))
    ensure
      stub_public_api
    end
  end
  it('private api change form fields for helptext placeholder') do
    begin
      (stub_private_api
       get(:api_form_fields, controller_params(type: 'change'))
       result = JSON.parse(response.body)['change_fields']
       assert_response(200)
       result.each do |item|
         expect(item.key?('helptext')).to(eq(true))
         expect(item.key?('placeholder')).to(eq(true))
         expect(item.key?('hint')).to(eq(true))
       end)
    ensure
      stub_public_api
    end
  end
  it('private api change form fields for content') do
    begin
      (stub_private_api
       form_field = create_custom_field('change', field_type: 'custom_content')
       @account.clear_change_fields_from_cache
       get(:api_form_fields, controller_params(type: 'change'))
       assert_response(200)
       result = JSON.parse(response.body)['change_fields']
       content_field = result.select do |item|
         (item['field_type'] == 'custom_content') and (item['label'] == form_field.label)
       end.first
       expect(form_field.field_options[:content_details]).to(eq(content_field['content']))
       expect(true).to(eq(content_field['displayed_to_agents'])))
    ensure
      (form_field&.destroy
       stub_public_api)
    end
  end
  it('private api change form fields translations') do
    begin
      (stub_private_api
       set_agent_locale_to_french
       request.headers['Accept-Language'] = 'fr'
       Account.current.features.department_search.destroy
       get(:api_form_fields, controller_params(type: 'change'))
       form_fields = @account.change_fields_from_cache
       form_fields.concat(@account.change_planning_fields_from_cache)
       result = JSON.parse(response.body)['change_fields']
       assert_response(200)
       expect(:fr).to(eq(I18n.locale))
       result.each do |item|
         field = form_fields.find { |field| (field.id == item['id']) }
         expect(field&.translated_label).to(eq(item['label']))
         expect(field&.api_choices(true).first[:label]).to(eq(item['choices'].first['label'])) if item['field_type'] == 'custom_dropdown'
         expect(field&.api_choices(true).first[:label]).to(eq(item['choices'].first['label'])) if item['field_type'] == 'custom_multi_select_dropdown'
         expect(field&.api_translated_nested_choices.first[:label]).to(eq(item['choices'].first['label'])) if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(item['field_type'])
         expect(Itil::DepartmentBlueprint.render_as_json(Account.current.departments, view: :choices)).to(eq(item['choices'])) if item['field_type'] == 'default_department'
       end)
    ensure
      (Account.current.features.department_search.create
       set_agent_locale_to_english
       I18n.locale = 'en'
       stub_public_api)
    end
  end
  it('public api change form fields should not have helptext placeholder') do
    get(:api_form_fields, controller_params(type: 'change'))
    result = JSON.parse(response.body)['change_fields']
    assert_response(200)
    result.each do |item|
      expect(item.keys.exclude?('helptext')).to(eq(true))
      expect(item.keys.exclude?('placeholder')).to(eq(true))
      expect(item.keys.exclude?('hint')).to(eq(true))
    end
  end
  it('public api change form fields should not have content and displayed to agents') do
    get(:api_form_fields, controller_params(type: 'change'))
    result = JSON.parse(response.body)['change_fields']
    assert_response(200)
    result.each do |item|
      expect(item.keys.exclude?('content')).to(eq(true))
      expect(item.keys.exclude?('displayed_to_agents')).to(eq(true))
    end
  end
  it('private api change form fields for content and displayed to agents') do
    begin
      (stub_private_api
       get(:api_form_fields, controller_params(type: 'change'))
       result = JSON.parse(response.body)['change_fields']
       assert_response(200)
       result.each do |item|
         expect(item.key?('content')).to(eq(true))
         expect(item.key?('displayed_to_agents')).to(eq(true))
       end)
    ensure
      stub_public_api
    end
  end

  it('private api change form fields - with requester_field_users_populate feature alone enabled') do
    begin
      stub_private_api
      get(:api_form_fields, controller_params(type: 'change'))
      result = JSON.parse(response.body)['change_fields']
      assert_response(200)
      req_field = result.select { |item| item['name'] == 'requester' }.first
      expect(req_field.key?('populate_users')).to(eq(true))
      expect(req_field['populate_users']).to(eq(nil))
    ensure
      stub_public_api
    end
  end

  context 'private api change form fields - with requester_field_users_populate feature' do
    before(:each) do
      stub_private_api
    end

    it('private api change form fields - with requester_field_users_populate feature enabled') do
      update_requester_field_meta(true)
      get(:api_form_fields, controller_params(type: 'change'))
      result = JSON.parse(response.body)['change_fields']
      assert_response(200)
      req_field = result.select { |item| item['name'] == 'requester' }.first
      expect(req_field['populate_users']).to(eq(true))
    end

    it('private api change form fields - with requester_field_users_populate feature disabled') do
      update_requester_field_meta(false)
      get(:api_form_fields, controller_params(type: 'change'))
      result = JSON.parse(response.body)['change_fields']
      assert_response(200)
      req_field = result.select { |item| item['name'] == 'requester' }.first
      expect(req_field['populate_users']).to(eq(false))
    end

    after(:each) do
      remove_requester_populate_users_meta
      stub_public_api
    end
  end

  it('change quick assign agent') do
    params_hash = { id: change.display_id, assign: 'agent_group', value: 0, sub_value: @agent.id }
    put(:quick_assign, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(200)
    expect(@agent.id).to(eq(change.reload.owner_id))
  end
  it('change quick assign agent with group') do
    agent_group = create_group_with_agents(@account, agent_list: ([@agent.id]))
    params_hash = { id: change.display_id, assign: 'agent_group', value: agent_group.id, sub_value: @agent.id }
    put(:quick_assign, construct_params({ id: change.display_id, type: 'CHANGE' }, params_hash))
    assert_response(200)
    expect(@agent.id).to(eq(change.reload.owner_id))
    expect(agent_group.id).to(eq(change.reload.group_id))
  end
  def create_business_rule(option_params = {})
    Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
    @business_rule = Account.current.business_rules.new
    @business_rule.name = Faker::Lorem.words(number: 10).join(' ')
    @business_rule.description = Faker::Lorem.paragraph
    @business_rule.module_type = BusinessRules::Constants::MODULE_TYPE[:change]
    @business_rule.user_type = BusinessRules::Constants::USER_TYPE[:agent]
    @business_rule.form_type = 3
    @business_rule.rule_data = option_params[:rule_data] || {action_data: {action: [{name: %w(responder_id group_id), property: 'mandate'}]}, condition_data: {all: nil}}
    @business_rule.state = 3
    @business_rule.flags = option_params[:flag] || 13
    @business_rule.rule_type = 3
    @business_rule.position = 1
    @business_rule.save!
  end
  def destroy_business_rule
    @business_rule.destroy if @business_rule
    Account.current.features.business_rules.destroy if Account.current.business_rules_enabled?
  end
  it('quick update for change with business rules as disable') do
    begin
      test_change = create_change(change_params)
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: Account.current.agents.ids)
      agent_id = group.agents.last.id
      create_business_rule(rule_data: ({ action_data: ({ action: ([{ name: (%w[owner_id group_id]), property: 'disable' }]) }), condition_data: ({ all: nil }) }))
      params_hash = { id: test_change.display_id, value: group.id, sub_value: agent_id, assign: 'agent_group' }
      put(:quick_assign, construct_params({ id: test_change.display_id, type: 'CHANGE' }, params_hash))
      response_data = JSON.parse(response.body)
      test_change.reload
      expect(response_data['errors'][0]['message']).to(eq(I18n.t('js_translations.business_rules.error_messages.field_is_disabled', label: 'Assigned To')))
    ensure
      (destroy_business_rule
       group.delete)
    end
  end
  it('quick update for change with business rules as unmandatory') do
    begin
      test_change = create_change(change_params)
      field = @account.change_fields.find_by(name: :agent)
      field.required = true
      field.save
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: Account.current.agents.ids)
      agent_id = group.agents.last.id
      create_business_rule(rule_data: ({ action_data: ({ action: ([{ name: (%w[owner_id group_id]), property: 'unmandate' }]) }), condition_data: ({ all: nil }) }))
      params_hash = { id: change.display_id, assign: 'agent_group', value: group.id, sub_value: agent_id }
      put(:quick_assign, construct_params({ id: test_change.display_id, type: 'CHANGE' }, params_hash))
      response_data = JSON.parse(response.body)
      expect(true).to(eq(response_data['success']))
    ensure
      (destroy_business_rule
       field.required = false
       field.save)
    end
  end

  context '#quick assign with change lifecycle' do
    %w(status priority agent).each do |field_name|
      it "should throw proper error when #{field_name} field is locked" do
        change_item = create_change(change_params)
        state_flow = create_state_flow(StateMachine::StateFlow::STATES[:active])
        change_item.update(state_flow_id: state_flow.id)
        fields = @account.change_fields_from_cache.select { |f| [field_name].include?(f.name) }
        state_flow.state_properties = { 'field_lock_config': { '1': fields.map(&:id) } }
        state_flow.save
        assignment_params = 'agent'.eql?(field_name) ? { assign: 'agent_group', value: nil, sub_value: 1 } : { assign: field_name, value: 3 }
        put :quick_assign, params: construct_params({ id: change_item.display_id, type: 'CHANGE'}, assignment_params )[:params]
        expect(response.status).to eq(400)
        resp = JSON.parse(@response.body)['errors'][0]
        expect('invalid_value').to(eq(resp['code']))
        expected_field = 'agent'.eql?(field_name) ? 'Assigned To' : field_name.capitalize
        expect("#{expected_field} can't be modified, since its locked for current status").to(eq(resp['field']))
      end
    end
  end

  it('br remove mandate error from form fields') do
    begin
      (@account.change_fields.custom_fields.destroy_all
       create_business_rule(rule_data: ({ action_data: ({ action: ([{ name: (['priority']), property: 'unmandate' }]) }), condition_data: ({ all: nil }) }))
       params = change_params.except(:priority)
       post(:create, construct_params({ type: 'CHANGE' }, params))
       result = parse_response(@response.body)
       assert_response(201))
    ensure
      destroy_business_rule
    end
  end
  it('br with mandate error') do
    begin
      (@account.change_fields.where(field_type: ([:default_priority, :default_agent, :default_category])).each do |f|
        f.update(required: 0)
      end
       @account.clear_change_fields_from_cache
       create_business_rule(rule_data: ({ action_data: ({ action: ([{ name: (%w[priority owner_id category]), property: 'mandate' }]) }), condition_data: ({ all: ([{ name: 'status', value: '1', operator: 'is', evaluate_on: 'change' }]) }) }))
       params = change_params.except(:priority, :agent_id, :category)
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(400)
       response_data = JSON.parse(response.body)
       match_custom_json(response_data['errors'], [bad_request_error_pattern('business_rules', I18n.t('js_translations.business_rules.error_messages.field_is_mandatory', label: 'Priority'))]))
    ensure
      (destroy_business_rule
       @account.change_fields.where(field_type: ([:default_priority, :default_agent])).each do |f|
         f.update(required: 1)
       end
       @account.clear_change_fields_from_cache)
    end
  end
  it('br planning fields mandate error') do
    begin
      (create_business_rule(rule_data: ({ action_data: ({ action: ([{ name: (['change_plan']), property: 'mandate' }]) }), condition_data: ({ all: nil }) }))
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       assert_response(400)
       response_data = JSON.parse(response.body)
       match_custom_json(response_data['errors'], [bad_request_error_pattern('business_rules', I18n.t('js_translations.business_rules.error_messages.field_is_mandatory', label: 'Rollout Plan'))]))
    ensure
      destroy_business_rule
    end
  end
  it('br planning fields disabled error') do
    begin
      (create_business_rule(rule_data: ({ action_data: ({ action: ([{ name: (['change_plan']), property: 'disable' }]) }), condition_data: ({ all: nil }) }))
       params = change_params
       params[:planning_fields] = { rollout_plan: ({ description: Faker::Lorem.sentence }) }
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(400)
       response_data = JSON.parse(response.body)
       match_custom_json(response_data['errors'], [bad_request_error_pattern('business_rules', I18n.t('js_translations.business_rules.error_messages.field_is_disabled', label: 'Rollout Plan'))]))
    ensure
      destroy_business_rule
    end
  end
  it('br planning fields disabled on edit form') do
    begin
      (create_business_rule(rule_data: ({ action_data: ({ action: ([{ name: (['change_plan']), property: 'disable' }]) }), condition_data: ({ all: nil }) }), form_type: 2)
       params = change_params
       params[:planning_fields] = { rollout_plan: ({ description: Faker::Lorem.sentence }) }
       test_change = create_change(params)
       update_params = { planning_fields: ({ rollout_plan: ({ description: Faker::Lorem.sentence }) }) }
       put(:update, construct_params({ id: test_change.display_id, type: 'CHANGE' }, update_params))
       assert_response(400)
       response_data = JSON.parse(response.body)
       match_custom_json(response_data['errors'], [bad_request_error_pattern('business_rules', I18n.t('js_translations.business_rules.error_messages.field_is_disabled', label: 'Rollout Plan'))]))
    ensure
      destroy_business_rule
    end
  end
  it('dont skip action for no colliding state flow fields') do
    begin
      (add_state_flow(3)
       create_business_rule(rule_data: ({ action_data: ({ action: ([{ name: (['change_plan']), property: 'disable' }]) }), condition_data: ({ all: nil }) }))
       test_change = create_change(change_params)
       test_change.state_flow_id = @state_flow.id
       test_change.save
       params = { status: 2, planning_fields: ({ rollout_plan: ({ description: Faker::Lorem.sentence }) }) }
       put(:update, construct_params({ id: test_change.display_id, type: 'CHANGE' }, params))
       assert_response(400)
       response_data = JSON.parse(response.body)
       match_custom_json(response_data['errors'], [bad_request_error_pattern('business_rules', I18n.t('js_translations.business_rules.error_messages.field_is_disabled', label: 'Rollout Plan'))]))
    ensure
      (@state_flow.destroy
       destroy_business_rule)
    end
  end
  it('skip action for colliding state flow fields when current status is locked') do
    begin
      (add_state_flow(3)
       @state_flow.state_properties = { field_lock_config: ({ "2": ([-1, -2, -3, -4]) }) }
       @state_flow.save
       create_business_rule(rule_data: ({ action_data: ({ action: ([{ name: (['change_plan']), property: 'mandate' }]) }), condition_data: ({ all: nil }) }))
       test_change = create_change(change_params)
       test_change.state_flow_id = @state_flow.id
       test_change.save
       test_change.status = 2
       test_change.save
       params = { priority: 2 }
       put(:update, construct_params({ id: test_change.display_id, type: 'CHANGE' }, params))
       assert_response(200))
    ensure
      (@state_flow.destroy
       destroy_business_rule)
    end
  end
  it('br set option on update default dropdown') do
    begin
      (create_business_rule(rule_data: ({ action_data: ({ action: ([{ name: (['impact']), property: 'populate', values: ([1, 2]) }]) }), condition_data: ({ all: nil }) }), form_type: 3)
       params = change_params
       test_change = create_change(params)
       update_params = { impact: 3 }
       put(:update, construct_params({ id: test_change.display_id, type: 'CHANGE' }, update_params))
       assert_response(400)
       response_data = JSON.parse(response.body)
       match_custom_json(response_data['errors'], [bad_request_error_pattern('business_rules', I18n.t('js_translations.business_rules.error_messages.field_is_invalid', label: 'Impact'))]))
    ensure
      destroy_business_rule
    end
  end
  it('br set option on custom dropdown') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change')
       @account.clear_change_fields_from_cache
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       create_business_rule(rule_data: ({ action_data: ({ action: ([{ name: (["custom_field_name_#{@account.id}"]), property: 'populate', values: ([custom_field.reload.picklist_values.first.display_id]) }]) }), condition_data: ({ all: nil }) }), form_type: 3)
       change_params['custom_fields'] = { custom_field_name => custom_field.reload.choices.first[0] }
       @account.reload
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       result = parse_response(@response.body)
       assert_response(201)
       expect((result['change']['custom_fields'][custom_field_name] == custom_field.choices.first[0])).to(be_truthy))
    ensure
      (@account.change_fields.custom_fields.destroy_all
       destroy_business_rule)
    end
  end
  it('br set option on lookup dropdown') do
    begin
      (params = change_params
       params[:department_id] = @account.departments.first.id
       create_business_rule(rule_data: ({ action_data: ({ action: ([{ name: (['department_id']), property: 'remove', values: ([@account.departments.first.id]) }]) }), condition_data: ({ all: nil }) }), form_type: 3)
       put(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(400)
       response_data = JSON.parse(response.body)
       match_custom_json(response_data['errors'], [bad_request_error_pattern('business_rules', I18n.t('js_translations.business_rules.error_messages.field_is_invalid', label: 'Department'))]))
    ensure
      destroy_business_rule
    end
  end
  it('br remove option on multi select dropdown') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_change_multiselect_dropdown_field
       @account.clear_change_fields_from_cache
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       create_business_rule(rule_data: ({ action_data: ({ action: ([{ name: (["#{custom_field_name}_#{@account.id}"]), property: 'remove', values: ([custom_field.change_picklist_value_from_cache.first[:display_id]]) }]) }), condition_data: ({ all: nil }) }), form_type: 3)
       change_params['custom_fields'] = { custom_field_name => ([custom_field.picklist_values.first.value]) }
       @account.reload
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       assert_response(400))
    ensure
      (@account.change_fields.custom_fields.destroy_all
       destroy_business_rule)
    end
  end
  it('br set option on nested field') do
    begin
      (change_params = update_change_params_hash
       custom_field = create_custom_field('change', field_type: 'nested_field')
       @account.clear_change_fields_from_cache
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       change_params['custom_fields'] = { custom_field_name => custom_field.reload.choices.first[0] }
       level2, level3 = nil, nil
       custom_field.nested_levels.each do |field|
         level2 = field[:name] if field[:level] == 2
         level3 = field[:name] if field[:level] == 3
         change_params['custom_fields'][field[:name].split('_')[(0...-1)].join('_')] = custom_field.api_nested_choices[custom_field.reload.choices.first[0]].keys[0] if field[:level] == 2
         change_params['custom_fields'][field[:name].split('_')[(0...-1)].join('_')] = custom_field.api_nested_choices[custom_field.reload.choices.first[0]].values[0][0] if field[:level] == 3
       end
       create_business_rule(rule_data: ({ action_data: ({ action: ([{ name: (["#{custom_field_name}_#{@account.id}"]), values: ([{ display_id: custom_field.change_picklist_value_from_cache.first[:display_id], nested_options: ([nil]) }]), property: 'populate', nested_levels: [level2, level3].compact }]) }), condition_data: ({ all: nil }) }), form_type: 3)
       @account.reload
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       assert_response(201))
    ensure
      (@account.change_fields.custom_fields.destroy_all
       destroy_business_rule)
    end
  end
  it('filtered index with approval status column') do
    begin
      stub_private_api
      @account.clear_change_fields_from_cache
      Itil::Change.update_all(approval_status: 1)
      Account.current.reload
      @agent.change_personalised_columns_view.destroy if @agent.change_personalised_columns_view
      @agent.change_personalised_columns_view.new(data_set: ({ columns: ({ requester: 1, ticket_subject: 2, display_id: 2, state: 3, sla_status: 4, department_name: 5, status_approval: 6 }) }), filter_id: Wf::Filter.fifth.id)
      @agent.save
      params = { list_headers: :true, filter_name: 'my_open' }
      post(:filtered_index, controller_params({ type: 'CHANGE' }, params))
      assert_response(200)
    ensure
      stub_public_api
    end
  end
  it('filtered index with wlm') do
    begin
      (enable_workload_management
       stub_private_api
       lf_field = create_change_lookup_field
       lf_name = lf_field.name
       Account.current.reload
       @agent.change_personalised_columns_view.destroy if @agent.change_personalised_columns_view
       columns = { requester: 1, ticket_subject: 2, display_id: 2, state: 3, sla_status: 4, department_name: 5, status_approval: 6 }
       columns[lf_name.to_sym] = 7
       column_view = @agent.change_personalised_columns_view.new(data_set: ({ columns: columns }), filter_id: Wf::Filter.fifth.id)
       column_view.save
       post(:filtered_index, controller_params(type: 'CHANGE', list_headers: :true, filter_name: 'wlm'))
       assert_response(200)
       disable_workload_management)
    ensure
      (@account.change_fields.custom_fields.destroy_all
       @agent.change_personalised_columns_view.destroy if @agent.change_personalised_columns_view
       stub_public_api)
    end
  end
  it('filtered index without wlm') do
    begin
      (stub_private_api
       lf_field = create_change_lookup_field
       lf_name = lf_field.name
       Account.current.reload
       @agent.change_personalised_columns_view.destroy if @agent.change_personalised_columns_view
       columns = { requester: 1, ticket_subject: 2, display_id: 2, state: 3, sla_status: 4, department_name: 5, status_approval: 6 }
       columns[lf_name.to_sym] = 7
       column_view = @agent.change_personalised_columns_view.new(data_set: ({ columns: columns }), filter_id: Wf::Filter.fifth.id)
       column_view.save
       params = { list_headers: :true, filter_name: 'my_open' }
       post(:filtered_index, controller_params({ type: 'CHANGE' }, params))
       assert_response(200))
    ensure
      (@account.change_fields.custom_fields.destroy_all
       @agent.change_personalised_columns_view.destroy if @agent.change_personalised_columns_view
       stub_public_api)
    end
  end
  it('filtered index with custom translate and ms field') do
    begin
      stub_private_api
      ms_field = create_change_multiselect_dropdown_field
      ms_name = ms_field.name
      Account.current.reload
      ws = Workspace.find_by(primary: true)
      @agent.user_roles.each do |user_role|
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: ws.display_id}).call
      end
      @agent.workspace_privileges.create(workspace_id: ws.display_id)
      allow_any_instance_of(Workspace::Path::WebPath).to(receive(:matches?).and_return(true))
      @agent.change_personalised_columns_view.destroy if @agent.change_personalised_columns_view
      columns = { requester: 1, ticket_subject: 2, display_id: 2, state: 3, sla_status: 4, department_name: 5, status_approval: 6 }
      columns[ms_name.to_sym] = 7
      @agent.change_personalised_columns_view.new(data_set: ({ columns: columns }), filter_id: Wf::Filter.fifth.id)
      @agent.save
      params = { list_headers: :true, filter_name: 'my_open' }
      post(:filtered_index, controller_params({ type: 'CHANGE' }, params))
      assert_response(200)
    ensure

      @agent.workspace_privileges.find_by(workspace_id: ws.display_id).try(:destroy)

      stub_public_api
    end
  end
  it('filtered index with lookup') do
    begin
      stub_private_api
      lf_field = create_change_lookup_field
      lf_name = lf_field.name
      Account.current.reload
      @agent.change_personalised_columns_view.destroy if @agent.change_personalised_columns_view
      columns = { requester: 1, ticket_subject: 2, display_id: 2, state: 3, sla_status: 4, department_name: 5, status_approval: 6 }
      columns[lf_name.to_sym] = 7
      @agent.change_personalised_columns_view.new(data_set: ({ columns: columns }), filter_id: Wf::Filter.fifth.id)
      @agent.save
      params = { list_headers: :true, filter_name: 'my_open' }
      post(:filtered_index, controller_params({ type: 'CHANGE' }, params))
      assert_response(200)
    ensure
      (@account.change_fields.custom_fields.destroy_all
       @agent.change_personalised_columns_view.destroy if @agent.change_personalised_columns_view
       stub_public_api)
    end
  end
  it('filtered index with multi lookup') do
    begin
      stub_private_api
      lf_field = create_change_multi_lookup_field
      lf_name = lf_field.name
      Account.current.reload
      @agent.change_personalised_columns_view.destroy if @agent.change_personalised_columns_view
      columns = { requester: 1, ticket_subject: 2, display_id: 2, state: 3, sla_status: 4, department_name: 5, status_approval: 6 }
      columns[lf_name.to_sym] = 7
      @agent.change_personalised_columns_view.new(data_set: ({ columns: columns }), filter_id: Wf::Filter.fifth.id)
      @agent.save
      params = { list_headers: :true, filter_name: 'my_open' }
      post(:filtered_index, controller_params({ type: 'CHANGE' }, params))
      assert_response(200)
    ensure
      (@account.change_fields.custom_fields.destroy_all
       @agent.change_personalised_columns_view.destroy if @agent.change_personalised_columns_view
       stub_public_api)
    end
  end
  it('filtered index with lookup preloaded data') do
    begin
      stub_private_api
      lf_field = create_change_lookup_field
      lf_name = lf_field.name
      Account.current.reload
      @agent.change_personalised_columns_view.destroy if @agent.change_personalised_columns_view
      columns = { requester: 1, ticket_subject: 2, display_id: 2, state: 3, sla_status: 4, department_name: 5, status_approval: 6 }
      columns[lf_name.to_sym] = 7
      @agent.change_personalised_columns_view.new(data_set: ({ columns: columns }), filter_id: Wf::Filter.fifth.id)
      @agent.save
      params = { list_headers: :true, filter_name: 'my_open' }
      post(:filtered_index, controller_params({ type: 'CHANGE' }, params))
      assert_response(200)
    ensure
      (@account.change_fields.custom_fields.destroy_all
       @agent.change_personalised_columns_view.destroy if @agent.change_personalised_columns_view
       stub_public_api)
    end
  end
  it('filtered index with service id and default group') do
    begin
      (stub_private_api
       asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
       asset = create_config_item(ci_type_id: asset_type_id)
       asset.cmdb_impacted_service_requests.create!(requestable_type: 'Itil::Change', requestable_id: change.id)
       asset.reload
       params = { list_headers: :false, filter_name: 'all' }
       post(:filtered_index, controller_params({ type: 'CHANGE', data_hash: ("[{\"condition\":\"service_id\",\"value\":[\"#{asset.display_id}\"],\"operator\":\"is_in\"}]") }, params))
       assert_response(200)
       response = parse_response(@response.body)
       expect(response['data'].count).to(eq(asset.cmdb_impacted_service_requests.joins('LEFT JOIN itil_changes ON cmdb_requests.requestable_id = itil_changes.id').where(item_type: Cmdb::Request::ITEM_TYPE[:cmdb_service], requestable_type: 'Itil::Change').count)))
    ensure
      (User.reset_current
       stub_public_api)
    end
  end
  it('filtered index with service id count only') do
    begin
      (stub_private_api
       asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
       asset = create_config_item(ci_type_id: asset_type_id)
       asset.cmdb_impacted_service_requests.create!(requestable_type: 'Itil::Change', requestable_id: change.id)
       asset.reload
       params = { list_headers: :false, filter_name: 'all' }
       post(:filtered_index, controller_params({ type: 'CHANGE', data_hash: ("[{\"condition\":\"service_id\",\"value\":[\"#{asset.display_id}\"],\"operator\":\"is_in\"}]"), only: 'count' }, params))
       assert_response(200)
       response = parse_response(@response.body)
       expect(response['count']).to(eq(asset.cmdb_impacted_service_requests.joins('LEFT JOIN itil_changes ON cmdb_requests.requestable_id = itil_changes.id').where(item_type: Cmdb::Request::ITEM_TYPE[:cmdb_service], requestable_type: 'Itil::Change').count)))
    ensure
      stub_public_api
    end
  end
  it('filtered index with service id and repagination') do
    begin
      (stub_private_api
       asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
       asset = create_config_item(ci_type_id: asset_type_id)
       asset.cmdb_impacted_service_requests.create!(requestable_type: 'Itil::Change', requestable_id: change.id)
       params = { list_headers: :false, filter_name: 'all' }
       post(:filtered_index, controller_params({ type: 'CHANGE', data_hash: ("[{\"condition\":\"service_id\",\"value\":[\"#{asset.display_id}\"],\"operator\":\"is_in\"}"), page: '2' }, params))
       assert_response(200)
       response = parse_response(@response.body)
       expect(response['data'].count).to(eq(asset.cmdb_impacted_service_requests.where(item_type: Cmdb::Request::ITEM_TYPE[:cmdb_service], requestable_type: 'Itil::Change').count)))
    ensure
      stub_public_api
    end
  end
  it('private api search') do
    begin
      (subject = (Faker::Lorem.word + Time.zone.now.to_s)
       change = create_change(subject: subject)
       stub_search_service_request([change.id], 'change')
       get(:itil_search, controller_params(type: 'CHANGE', q: subject))
       assert_response(200)
       response_change = JSON.parse(response.body)['changes']
       expect(1).to(eq(response_change.length))
       expect(change.display_id).to(eq(response_change.first['id'])))
    ensure
      change.destroy
    end
  end
  it('private api search with translations') do
    begin
      stub_private_api
      set_agent_locale_to_french
      subject = (Faker::Lorem.word + Time.zone.now.to_s)
      change = create_change(subject: subject)
      stub_search_service_request([change.id], 'change')
      get(:itil_search, controller_params(type: 'CHANGE', q: subject))
      assert_response(200)
      expect(:en).to(eq(I18n.locale))
      response_change = JSON.parse(response.body)['changes']
      response_change.each do |item|
        expect(change.status_name).to(eq(item['status_name']))
        expect(change.priority_name).to(eq(item['priority_name']))
      end
    ensure
      (stub_public_api
       I18n.locale = 'en'
       set_agent_locale_to_english
       change.destroy)
    end
  end
  it('private show with translations') do
    begin
      stub_private_api
      set_agent_locale_to_french
      request.headers['Accept-Language'] = 'fr'
      change = create_change
      get(:show, controller_params(type: 'CHANGE', id: change.display_id))
      assert_response(200)
      expect(:fr).to(eq(I18n.locale))
      response_change = JSON.parse(response.body)['change']
      expect(change.status_name).to(eq(response_change['status_name']))
      expect(change.priority_name).to(eq(response_change['priority_name']))
    ensure
      stub_public_api
      I18n.locale = 'en'
      set_agent_locale_to_english
      change.destroy
    end
  end
  it('private update with translations') do
    begin
      stub_private_api
      set_agent_locale_to_french
      request.headers['Accept-Language'] = 'fr'
      change = create_change
      put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, update_change_params_hash))
      assert_response(200)
      expect(:fr).to(eq(I18n.locale))
      response_change = JSON.parse(response.body)['change']
      expect(change.status_name).to(eq(response_change['status_name']))
      expect(change.priority_name).to(eq(response_change['priority_name']))
    ensure
      stub_public_api
      I18n.locale = 'en'
      set_agent_locale_to_english
      change.destroy
    end
  end
  it('private api create change with translation') do
    begin
      stub_private_api
      set_agent_locale_to_french
      params = change_params.merge!(type: 'CHANGE')
      post(:create, construct_params(params))
      result = parse_response(@response.body)
      change = @account.itil_changes.find_by(display_id: result['change']['id'])
      assert_response(201)
      expect(:en).to(eq(I18n.locale))
      expect(change.status_name).to(eq(result['change']['status_name']))
      expect(change.priority_name).to(eq(result['change']['priority_name']))
    ensure
      (stub_public_api
       I18n.locale = 'en'
       set_agent_locale_to_english
       change.destroy)
    end
  end
  it('private api index with ticket id and change type change') do
    begin
      stub_private_api
      ticket = permissible_ticket
      change = permissible_change
      map_itil_records(ticket, change.id, Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE.to_sym, :link)
      get(:index, controller_params(type: 'CHANGE', ticket_id: ticket.display_id, change_type: (Itil::ApiItilConstants::LINK_TYPE_CHANGE)))
      change_result = parse_response(@response.body)['changes']
      assert_response(200)
      change_result.each do |item|
        expect((item['id'] != change.display_id)).to(be_truthy)
      end
    ensure
      stub_public_api
      map_itil_records(ticket, change.id, Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE.to_sym, :unlink)
    end
  end
  it('private api index with ticket id and without change type') do
    begin
      stub_private_api
      ticket = permissible_ticket
      change = permissible_change
      map_itil_records(ticket, change.id, Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE.to_sym, :link)
      allow(@controller).to receive(:ember_view?).and_return(true)
      allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({ all: { ws: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ]}})
      stub_change_search_list([change.id])
      get(:index, controller_params(type: 'CHANGE', ticket_id: ticket.display_id))
      change_result = parse_response(@response.body)['changes']
      assert_response(200)
      expect(change_result.any? { |item| (item['id'] == change.display_id) }).to(be_truthy)
    ensure
      stub_public_api
      map_itil_records(ticket, change.id, Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE.to_sym, :unlink)
    end
  end
  it('private api index with ticket id and change type change cause') do
    begin
      stub_private_api
      ticket = permissible_ticket
      change = permissible_change
      map_itil_records(ticket, change.id, Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE.to_sym, :link)
      get(:index, controller_params(type: 'CHANGE', ticket_id: ticket.display_id, change_type: (Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE)))
      change_result = parse_response(@response.body)['changes']
      assert_response(200)
      change_result.each do |item|
        expect((item['id'] != change.display_id)).to(be_truthy)
      end
    ensure
      stub_public_api
      map_itil_records(ticket, change.id, Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE.to_sym, :unlink)
    end
  end
  it('public api index with ticket id and change type change') do
    begin
      stub_search_response('change')
      ticket = permissible_ticket
      change = permissible_change
      map_itil_records(ticket, change.id, Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE.to_sym, :link)
      get(:index, controller_params(type: 'CHANGE', ticket_id: ticket.display_id, change_type: (Itil::ApiItilConstants::LINK_TYPE_CHANGE)))
      change_result = parse_response(@response.body)['changes']
      assert_response(200)
      expect(change_result.any? { |item| (item['id'] == change.display_id) }).to(be_truthy)
    ensure
      map_itil_records(ticket, change.id, Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE.to_sym, :unlink)
    end
  end
  it('public api index with ticket id and change type change cause') do
    begin
      stub_search_response('change')
      ticket = permissible_ticket
      change = permissible_change
      map_itil_records(ticket, change.id, Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE.to_sym, :link)
      get(:index, controller_params(type: 'CHANGE', ticket_id: ticket.display_id, change_type: (Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE)))
      change_result = parse_response(@response.body)['changes']
      assert_response(200)
      expect(change_result.any? { |item| (item['id'] == change.display_id) }).to(be_truthy)
    ensure
      map_itil_records(ticket, change.id, Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE.to_sym, :unlink)
    end
  end
  it('private api index with invalid ticket id') do
    begin
      (stub_private_api
       get(:index, controller_params(type: 'CHANGE', ticket_id: Faker::Number.number(digits: 21), change_type: (Itil::ApiItilConstants::LINK_TYPE_CHANGE)))
       assert_response(400)
       match_json([bad_request_error_pattern('ticket_id', 'Ticket does not exist or user not have permission for provided display_id')]))
    ensure
      stub_public_api
    end
  end
  it('private api index with ticket id and invalid change type') do
    begin
      (stub_private_api
       ticket = permissible_ticket
       change_type = Faker::Lorem.word
       get(:index, controller_params(type: 'CHANGE', ticket_id: ticket.display_id, change_type: change_type))
       assert_response(400)
       match_json([bad_request_error_pattern('change_type', "#{change_type} is not a valid change_type")]))
    ensure
      stub_public_api
    end
  end
  it('change before nullifcation of email config destroy') do
    email_config = create_email_config
    change = create_change
    change.email_config_id = email_config.id
    change.save
    email_config.destroy
    get(:show, controller_params(id: change.display_id, type: 'CHANGE'))
    expect((parse_response(@response.body)['change']['id'] == change.display_id)).to(be_truthy)
    assert_response(200)
    expect(email_config.id).to(eq(change.reload.email_config_id))
  end
  it('verify change freeze planning fields') do
    begin
      (add_state_flow(3)
       @state_flow.state_properties = { field_lock_config: ({ "1": ([-1, -2, -3, -4]) }) }
       @state_flow.save
       params = change_params
       change = create_change(params)
       change.update(state_flow_id: @state_flow.id)
       update_params = { 'backout_plan' => ({ 'description' => 'test_backout_plan' }) }
       put(:update, construct_params(id: change.display_id, type: 'CHANGE', planning_fields: update_params))
       assert_response(400)
       expect("planning_fields can't be modified, since its locked for current status").to(eq(JSON.parse(response.body)['message'])))
    ensure
      (@state_flow.destroy
       change.destroy)
    end
  end
  it('verify change freeze default field') do
    begin
      (add_state_flow(3)
       @state_flow.state_properties = { field_lock_config: ({ "1": ([@account.change_fields.find_by(field_type: 'default_priority').id]) }) }
       @state_flow.save
       change = create_change(change_params)
       change.update(state_flow_id: @state_flow.id)
       update_params = { priority: 2 }
       put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, update_params))
       assert_response(400)
       match_json([bad_request_error_pattern("Priority can't be modified, since its locked for current status", nil, code: :invalid_value)]))
    ensure
      (@state_flow.destroy
       change.destroy)
    end
  end
  it('verify change freeze custom field') do
    begin
      (add_state_flow(3)
       custom_field = create_custom_field('change', field_type: 'custom_text')
       @account.clear_change_fields_from_cache
       custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
       @state_flow.state_properties = { field_lock_config: ({ "1": ([custom_field.id]) }) }
       @state_flow.save
       change = create_change(change_params)
       change.update(state_flow_id: @state_flow.id)
       update_params = { custom_fields: ({ custom_field_name => Faker::Lorem.characters(number: 30) }) }
       put(:update, construct_params({ id: change.display_id, type: 'CHANGE' }, update_params))
       assert_response(400)
       expect("#{custom_field_name} can't be modified, since its locked for current status").to(eq(JSON.parse(response.body)['errors'][0]['field'])))
    ensure
      (change.destroy
       @state_flow.destroy
       custom_field.destroy)
    end
  end
  it('private api create change and associate with ticket') do
    begin
      (stub_private_api
       ticket = create_ticket
       params = change_params.merge!(type: 'CHANGE', ticket_id: ticket.display_id)
       post(:create, construct_params(params))
       assert_response(201)
       result = parse_response(@response.body)
       change = @account.itil_changes.find_by(display_id: result['change']['id'])
       expect(ticket.reload.list_changes.pluck(:id)).to(include(change.id))
       expect(change.human_display_id).to(eq(result['change']['human_display_id']))
       expect(change.status_name).to(eq(result['change']['status_name']))
       expect(change.priority_name).to(eq(result['change']['priority_name'])))
    ensure
      (stub_public_api
       change&.destroy
       ticket&.destroy)
    end
  end
  def alert_ticket
    ticket = create_ticket
    ticket.assign_attributes(ticket_type: 'Alert')
    ticket.save!(validate: false)
    ticket
  end
  it('private api create change and associate with alert ticket') do
    begin
      (stub_private_api
       ticket = alert_ticket
       params = change_params.merge!(type: 'CHANGE', ticket_id: ticket.display_id)
       post(:create, construct_params(params))
       assert_response(201)
       result = parse_response(@response.body)
       change = @account.itil_changes.find_by(display_id: result['change']['id'])
       expect(ticket.reload.list_changes.pluck(:id)).to(include(change.id)))
    ensure
      (stub_public_api
       change&.destroy
       ticket&.destroy)
    end
  end
  it('public api create change and must not associate with ticket') do
    begin
      (ticket = create_ticket
       params = change_params.merge!(type: 'CHANGE', ticket_id: ticket.display_id)
       post(:create, construct_params(params))
       result = parse_response(@response.body)
       change = @account.itil_changes.find_by(display_id: result['change']['id'])
       assert_response(201)
       expect(ticket.reload.itil_ticket.change_id).to(be_nil)
       match_json(change_pattern(params, change)))
    ensure
      change&.destroy
      ticket&.destroy
    end
  end
  it('private api create change with invalid ticket id') do
    begin
      (stub_private_api
       params = change_params.merge!(type: 'CHANGE', ticket_id: Faker::Number.number(digits: 21))
       post(:create, construct_params(params))
       assert_response(400)
       match_json([bad_request_error_pattern('ticket_id', 'Ticket does not exist or user not have permission for provided display_id')]))
    ensure
      stub_public_api
    end
  end
  it('private api create change with non acceptable ticket type') do
    begin
      (stub_private_api
       ticket = create_ticket
       type = ticket.ticket_type
       ticket.assign_attributes(ticket_type: 'Some Type')
       ticket.save(validate: false)
       params = change_params.merge!(type: 'CHANGE', ticket_id: ticket.display_id)
       post(:create, construct_params(params))
       assert_response(400)
       match_json([bad_request_error_pattern('ticket_id', 'Only incident ticket and Service Request and Alert can be associated with change')]))
    ensure
      (stub_public_api
       ticket.assign_attributes(ticket_type: type)
       ticket.save(validate: false))
    end
  end
  it('private api create change when already associated with ticket') do
    begin
      stub_private_api
      ticket = permissible_ticket
      change = permissible_change
      map_itil_records(ticket, change.id, Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE.to_sym, :link)
      params = change_params.merge!(type: 'CHANGE', ticket_id: ticket.display_id)
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern('ticket_id', 'Some other Change initiated by the ticket is associated with this ticket')])
    ensure
      stub_public_api
      map_itil_records(ticket, change.id, Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE.to_sym, :unlink)
    end
  end
  it('private api create change with attachments') do
    begin
      (stub_private_api
       params = change_params
       attachment = build_attachment
       params[:attachments] = [attachment&.id]
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(201)
       result = parse_response(@response.body)
       change = @account.itil_changes.find_by(display_id: result['change']['id'])
       expect(attachment&.reload.attachable_id).to(eq(change.id))
       expect('Itil::Change').to(eq(attachment&.attachable_type)))
    ensure
      (stub_public_api
       change&.destroy
       attachment&.destroy)
    end
  end
  it('private api create change with shared attachments') do
    begin
      (stub_private_api
       params = change_params
       attachment = build_attachment(type: 'Itil::FormTemplate')
       params[:shared_attachments] = [attachment&.id]
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(201)
       change = @account.itil_changes.find_by(display_id: parse_response(@response.body)['change']['id'])
       expect(attachment.content_file_name).to(eq(change.attachments.first.content_file_name)))
    ensure
      (stub_public_api
       change&.destroy
       attachment&.destroy)
    end
  end
  it('private api create change with invalid attachments') do
    begin
      (stub_private_api
       params = change_params
       params[:attachments] = [invalid_attachment_id]
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(400)
       match_json([bad_request_error_pattern('attachments', nil, append_msg: 'invalid_attachments', code: :invalid_value)]))
    ensure
      stub_public_api
    end
  end
  it('private api create change with invalid shared attachments') do
    begin
      (stub_private_api
       params = change_params
       params[:shared_attachments] = [invalid_attachment_id]
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(400)
       match_json([bad_request_error_pattern('shared_attachments', nil, append_msg: 'invalid_shared_attachments', code: :invalid_value)]))
    ensure
      stub_public_api
    end
  end
  it('private api create change with invalid attachments data type') do
    begin
      (stub_private_api
       params = change_params
       attachment = build_attachment
       params[:attachments] = attachment&.id
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(400)
       match_json([bad_request_error_pattern('attachments', :datatype_mismatch, expected_data_type: (Array), prepend_msg: :input_received, given_data_type: (Integer))]))
    ensure
      (stub_public_api
       attachment&.destroy)
    end
  end
  it('private api create change with invalid shared attachments data type') do
    begin
      (stub_private_api
       params = change_params
       attachment = build_attachment(type: 'Itil::FormTemplate')
       params[:shared_attachments] = attachment&.id
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(400)
       match_json([bad_request_error_pattern('shared_attachments', :datatype_mismatch, expected_data_type: (Array), prepend_msg: :input_received, given_data_type: (Integer))]))
    ensure
      (stub_public_api
       attachment&.destroy)
    end
  end
  it('private api create change with invalid attachments size') do
    begin
      (stub_private_api
       params = change_params
       attachment1 = build_attachment
       update_attachment_size(attachment1)
       attachment2 = build_attachment
       update_attachment_size(attachment2, ((30 * 1024) * 1024))
       params[:attachments] = [attachment1&.id, attachment2&.id]
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(400)
       match_json([bad_request_error_pattern('attachments', nil, append_msg: ("Total attachment(s) size is #{(attachment1&.content_file_size + attachment2&.content_file_size)}, it should not exceed #{AccountConstants.max_attachment_size_bytes}"), code: :invalid_size)]))
    ensure
      (stub_public_api
       attachment1&.destroy
       attachment2&.destroy)
    end
  end
  it('private api create change with invalid shared attachments size') do
    begin
      (stub_private_api
       params = change_params
       attachment1 = build_attachment(type: 'Itil::FormTemplate')
       update_attachment_size(attachment1)
       attachment2 = build_attachment(type: 'Itil::FormTemplate')
       update_attachment_size(attachment2, ((30 * 1024) * 1024))
       params[:shared_attachments] = [attachment1&.id, attachment2&.id]
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(400)
       match_json([bad_request_error_pattern('shared_attachments', nil, append_msg: ("Total attachment(s) size is #{(attachment1&.content_file_size + attachment2&.content_file_size)}, it should not exceed #{AccountConstants.max_attachment_size_bytes}"), code: :invalid_size)]))
    ensure
      (stub_public_api
       attachment1&.destroy
       attachment2&.destroy)
    end
  end
  it('private api create change with cloud attachments') do
    begin
      (stub_private_api
       params = change_params
       cloud_hash = { name: 'test1.jpg', attachment_url: 'https://drive.google.com/file/d/test1.jpg', provider: 'google_drive' }
       params[:cloud_attachments] = [cloud_hash]
       post(:create, construct_params({ type: 'CHANGE' }, params))
       assert_response(201)
       result = parse_response(@response.body)
       change = @account.itil_changes.find_by(display_id: result['change']['id'])
       cloud_file_change_ids = Helpdesk::CloudFile.where(droppable_id: change.id, droppable_type: 'Itil::Change').map(&:droppable_id)
       expect(cloud_file_change_ids.include?(change.id)).to(eq(true)))
    ensure
      (stub_public_api
       change&.destroy)
    end
  end
  it('create change with custom number datatype as string') do
    begin
      (change_params = update_change_params_hash
       custom_num_field = create_custom_field('change', field_type: 'custom_number')
       change_params['custom_fields'] = { "#{custom_num_field.field_display_name}": '12345' }
       @account.clear_change_fields_from_cache
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       assert_response(400)
       response_data = parse_response(response.body)['errors']
       error_hash = response_data.detect do |h|
         (h['field'] == custom_num_field.field_display_name)
       end
       expect(error_hash['message']).to(eq('The value provided is of type String.It should be of type Integer')))
    ensure
      custom_num_field.destroy
    end
  end
  it('update change with custom number datatype as string for public api') do
    begin
      (stub_public_api
       change_params = update_change_params_hash
       change = create_change(change_params)
       custom_num_field = create_custom_field('change', field_type: 'custom_number')
       change_params['custom_fields'] = { "#{custom_num_field.field_display_name}": '9223372036854775807' }
       @account.clear_change_fields_from_cache
       put(:update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, change_params))
       assert_response(400)
       response_data = parse_response(response.body)['errors']
       error_hash = response_data.detect do |h|
         (h['field'] == custom_num_field.field_display_name)
       end
       expect(error_hash['message']).to(eq('The value provided is of type String.It should be of type Integer')))
    ensure
      (stub_private_api
       custom_num_field&.destroy)
    end
  end
  it('update change with custom number datatype as string for private api') do
    begin
      (stub_private_api
       change_params = update_change_params_hash
       change = create_change(change_params)
       custom_num_field = create_custom_field('change', field_type: 'custom_number')
       change_params['custom_fields'] = { "#{custom_num_field.field_display_name}": '9223372036854775807' }
       @account.clear_change_fields_from_cache
       put(:update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, change_params))
       assert_response(400)
       response_data = parse_response(response.body)['errors']
       error_hash = response_data.detect do |h|
         (h['field'] == custom_num_field.field_display_name)
       end
       expect(error_hash['message']).to(eq('The value provided is of type String.It should be of type Integer')))
    ensure
      (stub_public_api
       custom_num_field&.destroy)
    end
  end
  it('update change with custom number datatype as string for private ember api') do
    begin
      (stub_private_api
       set_authorization_nil
       largest_value = '9223372036854775807'
       change_params = update_change_params_hash
       change = create_change(change_params)
       custom_num_field = create_custom_field('change', field_type: 'custom_number')
       change_params['custom_fields'] = { "#{custom_num_field.field_display_name}": largest_value }
       @account.clear_change_fields_from_cache
       put(:update, construct_params({ id: change.reload.display_id, type: 'CHANGE' }, change_params))
       assert_response(200)
       result = parse_response(@response.body)
       expect(largest_value).to(eq(result['change']['custom_fields']["#{custom_num_field.field_display_name}"])))
    ensure
      (stub_public_api
       custom_num_field&.destroy)
    end
  end
  it('create change with custom number datatype as string for public api') do
    begin
      (stub_public_api
       change_params = update_change_params_hash
       custom_num_field = create_custom_field('change', field_type: 'custom_number')
       change_params['custom_fields'] = { "#{custom_num_field.field_display_name}": '9223372036854775807' }
       @account.clear_change_fields_from_cache
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       assert_response(400)
       response_data = parse_response(response.body)['errors']
       error_hash = response_data.detect do |h|
         (h['field'] == custom_num_field.field_display_name)
       end
       expect(error_hash['message']).to(eq('The value provided is of type String.It should be of type Integer')))
    ensure
      (stub_private_api
       custom_num_field&.destroy)
    end
  end
  it('create change with custom number datatype as string for private api') do
    begin
      (stub_private_api
       change_params = update_change_params_hash
       custom_num_field = create_custom_field('change', field_type: 'custom_number')
       change_params['custom_fields'] = { "#{custom_num_field.field_display_name}": '9223372036854775807' }
       @account.clear_change_fields_from_cache
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       assert_response(400)
       response_data = parse_response(response.body)['errors']
       error_hash = response_data.detect do |h|
         (h['field'] == custom_num_field.field_display_name)
       end
       expect(error_hash['message']).to(eq('The value provided is of type String.It should be of type Integer')))
    ensure
      (stub_public_api
       custom_num_field&.destroy)
    end
  end
  it('create change with custom number datatype as string for private ember api') do
    begin
      (stub_private_api
       set_authorization_nil
       change_params = update_change_params_hash
       largest_value = '9223372036854775807'
       custom_num_field = create_custom_field('change', field_type: 'custom_number')
       change_params['custom_fields'] = { "#{custom_num_field.field_display_name}": largest_value }
       @account.clear_change_fields_from_cache
       post(:create, construct_params({ type: 'CHANGE' }, change_params))
       assert_response(201)
       result = parse_response(@response.body)
       expect(largest_value).to(eq(result['change']['custom_fields']["#{custom_num_field.field_display_name}"])))
    ensure
      (stub_public_api
       custom_num_field&.destroy)
    end
  end

  context 'asset and maintenance window cases' do
    before(:each) do
      @ci_role = create_role(privilege_list: (%w(view_ci manage_ci create_changes view_changes)), scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'])
      @ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: @ci_role.id, role_type: 2  }] },
          { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @ci_role.id, role_type: 2  }] }
        ]
      }
      @agent = add_test_esm_agent(@account, @ws_info)
      log_in(@agent)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(@agent)
      stub_private_api
      set_authorization_nil

      # Asset creation
      @config_item = create_config_item({name: Faker::Name.name})
      @config_item.save!

      @change_create_params = update_change_params_hash
      @change_create_params['assets'] = [{ display_id: @config_item.display_id }]
    end

    def clear_after_test
      @agent&.destroy
      @ci_role&.destroy
      @config_item&.destroy
    end

    after(:each) do
      @ci_role = @ws_info = @agent = @config_item = @change_create_params = nil
    end

    it('create change with asset, maintenance window having custom field criteria for private ember api') do
      begin
        # Change create payload with custom_field value, asset, m_window
        custom_dropdown_field = create_custom_field('change', { field_type: 'custom_dropdown', label: 'mw_custom_dd_field' })
        selected_choice = custom_dropdown_field.reload.picklist_values.first.value
        @change_create_params['custom_fields'] = { "#{custom_dropdown_field.field_display_name}": selected_choice }
        change_event_params = { event_type: 1, additional_info: {}, criteria: [{ field_type: 'custom_dropdown', name: custom_dropdown_field.name, value: selected_choice, operator: 'is' }] }

        mw_window = create_change_window(name: 'Test window', description: 'Test Window', locked: false, start_time: (Time.now.utc + 2000.minutes), end_time: (Time.now.utc + 4000.minutes), last_updated_by: @agent.id, change_event: change_event_params, workspace_id: primary_workspace.display_id)
        @change_create_params['change_window_id'] = mw_window.id

        # Reset cache
        @account.clear_change_fields_from_cache
        Workspace.current.clear_change_fields_from_cache

        post(:create, params: construct_params({ type: 'CHANGE' }, @change_create_params)[:params])
        assert_response(201)
        result = parse_response(@response.body)
        expect(mw_window.id).to(eq(result['change']['change_window_id']))
        expect(selected_choice).to(eq(result['change']['custom_fields']["#{custom_dropdown_field.api_name}"]))
        expect(@config_item.display_id).to(eq(result['change']['assoc_assets'].first))
      ensure
        stub_public_api
        custom_dropdown_field&.destroy
        mw_window&.destroy
        clear_after_test
      end
    end

    it('create change with asset, maintenance window without criteria for private ember api') do
      begin
        change_event_params = { event_type: 1, additional_info: {}, criteria: [] }
        mw_window = create_change_window(name: 'Test window', description: 'Test Window', locked: false, start_time: (Time.now.utc + 2000.minutes), end_time: (Time.now.utc + 4000.minutes), last_updated_by: @agent.id, change_event: change_event_params, workspace_id: primary_workspace.display_id)

        @change_create_params['change_window_id'] = mw_window.id

        post(:create, params: construct_params({ type: 'CHANGE' }, @change_create_params)[:params])
        assert_response(201)
        result = parse_response(@response.body)
        expect(mw_window.id).to(eq(result['change']['change_window_id']))
        expect(@config_item.display_id).to(eq(result['change']['assoc_assets'].first))
      ensure
        stub_public_api
        mw_window&.destroy
        clear_after_test
      end
    end
  end

  it('show with custom number datatype for public api') do
    begin
      (stub_public_api
       largest_value = 9223372036854775807
       custom_num_field = create_custom_field('change', field_type: 'custom_number')
       @account.clear_change_fields_from_cache
       new_change = change
       new_change.custom_field.update("#{custom_num_field.column_name}": largest_value)
       get(:show, controller_params(id: new_change.display_id, type: 'CHANGE'))
       assert_response(200)
       expect(largest_value).to(eq(parse_response(@response.body)['change']['custom_fields']["#{custom_num_field.field_display_name}"])))
    ensure
      (stub_private_api
       custom_num_field&.destroy)
    end
  end
  it('show with custom number datatype for private api') do
    begin
      (stub_private_api
       largest_value = 9223372036854775807
       custom_num_field = create_custom_field('change', field_type: 'custom_number')
       @account.clear_change_fields_from_cache
       new_change = change
       new_change.custom_field.update("#{custom_num_field.column_name}": largest_value)
       get(:show, controller_params(id: new_change.display_id, type: 'CHANGE'))
       assert_response(200)
       expect(largest_value).to(eq(parse_response(@response.body)['change']['custom_fields']["#{custom_num_field.field_display_name}"])))
    ensure
      (stub_public_api
       custom_num_field&.destroy)
    end
  end
  it('show with custom number datatype as string for private ember api') do
    begin
      (stub_private_api
       set_authorization_nil
       largest_value = 9223372036854775807
       custom_num_field = create_custom_field('change', field_type: 'custom_number')
       @account.clear_change_fields_from_cache
       new_change = change
       new_change.custom_field.update("#{custom_num_field.column_name}": largest_value)
       get(:show, controller_params(id: new_change.display_id, type: 'CHANGE'))
       assert_response(200)
       expect("#{largest_value}").to(eq(parse_response(@response.body)['change']['custom_fields']["#{custom_num_field.field_display_name}"])))
    ensure
      (stub_public_api
       custom_num_field&.destroy)
    end
  end

  context '#description case'  do

    before do
      allow_any_instance_of(Change::ApiValidation).to receive(:valid?).and_return(true)
    end

    it 'should create a change without description key and should have empty description body' do
      begin
        params = change_params
        params.delete(:description)
        post :create, params: construct_params({ type: 'CHANGE' }, params)[:params]
        assert_response(201)
        resp = JSON.parse(response.body)
        id = resp['change']['id']
        change = @account.itil_changes.find_by(display_id: id)
        expect(change.change_body).not_to be nil
      ensure
        stub_public_api
      end
    end

    it 'should not delete description body if change update throws validation error' do
      begin
        change = create_change(change_params)
        allow_any_instance_of(Change::ApiValidation).to receive(:valid?).and_return(true)
        # change type validation will fail.
        put :update, params: construct_params({ id: change.reload.display_id, type: 'CHANGE' }, { subject: Faker::Lorem.characters(number: 30), change_type: Faker::Number.number(digits: 4) })[:params]
        assert_response(400)
        expect(change.reload.change_body).not_to be nil
      ensure
        stub_public_api
      end
    end

    it 'should update a change without description key and should have empty description body' do
      begin
        change = create_change(change_params)
        change.change_body.destroy
        put :update, params: construct_params({ id: change.reload.display_id, type: 'CHANGE' }, { subject: Faker::Lorem.characters(number: 30) })[:params]
        assert_response(200)
        expect(change.reload.change_body).not_to be nil
      ensure
        stub_public_api
      end
    end
  end

  context '#due_by' do
    it 'should add due_by field if change_sla_policy_enabled? is true' do
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      change = create_change
      get :show, controller_params(id: change.display_id, type: 'CHANGE')
      assert_response(200)
      expect(parse_response(@response.body)['change'].keys).to include('due_by')
    end

    it 'should not allow to update due_by with invalid date' do
      stub_private_api
      set_authorization_nil
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      change = create_change
      put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { due_by: 'test', planned_start_date: Time.zone.now.iso8601, planned_end_date: (Time.zone.now + 1.hour).iso8601 })[:params]
      assert_response(400)
      expect(parse_response(@response.body)['errors'][0]['message']).to eq('It should be a valid date in the \'combined date and time ISO8601\' format')
    ensure
      stub_public_api
    end

    it 'should not allow to update due_by for public api' do
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      stub_public_api
      change = create_change
      put :update, params: construct_params({ id: change.reload.display_id, type: 'CHANGE' }, { due_by: Time.zone.now.iso8601 })[:params]
      assert_response(400)
      expect(parse_response(@response.body)['errors'][0]['message']).to eq('Unexpected/invalid field in request')
      expect(parse_response(@response.body)['errors'][0]['field']).to eq('due_by')
      expect(parse_response(@response.body)['errors'][1]['field']).to eq('manual_dueby')
    end

    it 'should allow to update due_by for private api' do
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      stub_private_api
      set_authorization_nil
      change = create_change
      time = Time.zone.now.iso8601
      put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { due_by: time, planned_start_date: Time.zone.now.iso8601, planned_end_date: (Time.zone.now + 1.hour).iso8601 })[:params]
      assert_response(200)
      expect(parse_response(@response.body)['change']['due_by']).to eq(time)
    ensure
      stub_public_api
    end

    it 'should not allow to update due_by if change_sla_policy_enabled? is false' do
      stub_private_api
      set_authorization_nil
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(false)
      change = create_change
      put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { due_by: Time.zone.now.iso8601, planned_start_date: Time.zone.now.iso8601, planned_end_date: (Time.zone.now + 1.hour).iso8601 })[:params]
      assert_response(400)
      expect(parse_response(@response.body)['errors'][0]['message']).to eq('Unexpected/invalid field in request')
      expect(parse_response(@response.body)['errors'][0]['field']).to eq('due_by')
    ensure
      stub_public_api
    end

    it 'should not allow to update due_by for sla_timer of status is turned off' do
      stub_private_api
      set_authorization_nil
      change = create_change
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:change_status_id_by_sla_timer_from_cache).and_return({ off: [change.status] })
      put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { due_by: Time.zone.now.iso8601, planned_start_date: Time.zone.now.iso8601, planned_end_date: (Time.zone.now + 1.hour).iso8601 })[:params]
      assert_response(400)
      expect(parse_response(@response.body)['errors'][0]['field']).to eq('due_by')
      expect(parse_response(@response.body)['errors'][0]['message']).to eq('It cannot be set, when the status of the change doesn\'t have sla timer on')
    ensure
      stub_public_api
    end

    it 'should not allow to update due_by lesser than created_at' do
      stub_private_api
      set_authorization_nil
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      change = create_change
      put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { due_by: (change.created_at - 1.hour).iso8601, planned_start_date: Time.zone.now.iso8601, planned_end_date: (Time.zone.now + 1.hour).iso8601 })[:params]
      assert_response(400)
      expect(parse_response(@response.body)['errors'][0]['message']).to eq('It should be greater than created at or current time')
    ensure
      stub_public_api
    end
  end

  # ember adjacent_items API testcase starts.
  it_behaves_like 'itil_adjacent_items', module_name: :change
  # ember adjacent_items API testcase ends.

  describe '#get_adjacent_items' do
    context 'private api' do
      before do
        set_authorization_nil
        stub_private_api
      end

      after do
        stub_public_api
      end

      it 'returns previous_item and next_item from find_adjacent_item via update_change_id' do
        change_record = create_change
        allow_any_instance_of(described_class).to receive(:find_adjacent_item).with(:prev).and_return(111)
        allow_any_instance_of(described_class).to receive(:find_adjacent_item).with(:next).and_return(222)

        get :get_adjacent_items, params: controller_params({ id: change_record.display_id, type: 'CHANGE' })[:params]

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        body = JSON.parse(response.body)
        expect(body['previous_item']).to eq(111)
        expect(body['next_item']).to eq(222)
      end

      it 'maps -1 from find_adjacent_item to null in the response' do
        change_record = create_change
        allow_any_instance_of(described_class).to receive(:find_adjacent_item).with(:prev).and_return(-1)
        allow_any_instance_of(described_class).to receive(:find_adjacent_item).with(:next).and_return(-1)

        get :get_adjacent_items, params: controller_params({ id: change_record.display_id, type: 'CHANGE' })[:params]

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        body = JSON.parse(response.body)
        expect(body['previous_item']).to be_nil
        expect(body['next_item']).to be_nil
      end

      it 'maps nil from find_adjacent_item to null in the response' do
        change_record = create_change
        allow_any_instance_of(described_class).to receive(:find_adjacent_item).with(:prev).and_return(nil)
        allow_any_instance_of(described_class).to receive(:find_adjacent_item).with(:next).and_return(nil)

        get :get_adjacent_items, params: controller_params({ id: change_record.display_id, type: 'CHANGE' })[:params]

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        body = JSON.parse(response.body)
        expect(body['previous_item']).to be_nil
        expect(body['next_item']).to be_nil
      end

      it 'returns 404 for an invalid change id' do
        get :get_adjacent_items, params: controller_params({ id: 'x', type: 'CHANGE' })[:params]
        expect(response).to have_http_status(404)
      end

      it 'returns 404 when the change is soft-deleted and not loadable' do
        deleted_change = create_change
        deleted_change.deleted = true
        deleted_change.save!

        get :get_adjacent_items, params: controller_params({ id: deleted_change.display_id, type: 'CHANGE' })[:params]
        expect(response).to have_http_status(404)
      ensure
        deleted_change.destroy
      end
    end
  end

  # ember set_view_preference API testcase starts.
  it_behaves_like 'set_view_preference', module_name: :change
  # ember set_view_preference API testcase ends.

  context 'private api - change' do
    before(:each) do
      stub_private_api
      set_authorization_nil
    end

    after(:each) do
      stub_public_api
    end

    context '#create' do
      it('should fail with bad request when subject is numeric') do
        change_params = update_change_params_hash({ subject: 2 })
        change_params.merge!(default_planning_fields('change_reason'))
        post(:create, construct_params({ type: 'CHANGE' }, change_params))
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      %w(change_reason change_impact change_plan backout_plan).each do |plan_field|
        it("with invalid #{plan_field} planning field") do
          change_params = update_change_params_hash
          change_params.merge!(default_planning_fields("#{plan_field}_test"))
          post(:create, construct_params({ type: 'CHANGE' }, change_params))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it("with invalid params in #{plan_field} planning field") do
          change_params = update_change_params_hash
          change_params.merge!(invalid_planning_params(plan_field))
          post(:create, construct_params({ type: 'CHANGE' }, change_params))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it("with #{plan_field} planning field") do
          change_params = update_change_params_hash
          change_params.merge!(default_planning_fields(plan_field))
          post(:create, construct_params({ type: 'CHANGE' }, change_params))
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          change = @account.itil_changes.find_by(display_id: parse_response(@response.body)['change']['id'])
          plan_field_model = change.send("#{plan_field}")
          expect(plan_field_model.description).to(eq(plan_field))
          expect(plan_field_model.change_id).to(eq(change.id))
        ensure
          change&.destroy
        end

        it("with #{plan_field} planning field having numeric description") do
          change_params = update_change_params_hash
          change_params.merge!(numeric_description(plan_field))
          post(:create, construct_params({ type: 'CHANGE' }, change_params))
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          change = @account.itil_changes.find_by(display_id: parse_response(@response.body)['change']['id'])
          plan_field_model = change.send("#{plan_field}")
          expect(plan_field_model.description).to(eq('200'))
          expect(plan_field_model.change_id).to(eq(change.id))
        ensure
          change&.destroy
        end

        it("with #{plan_field} planning field along with attachment") do
          change_params = update_change_params_hash
          attachment = build_attachment
          change_params.merge!(default_planning_fields(plan_field, [attachment&.id]))
          post(:create, construct_params({ type: 'CHANGE' }, change_params))
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          change = @account.itil_changes.find_by(display_id: parse_response(@response.body)['change']['id'])
          plan_field_model = change.send("#{plan_field}")
          expect(plan_field_model.description).to(eq(plan_field))
          expect(plan_field_model.change_id).to(eq(change.id))
          expect(attachment&.reload.attachable_id).to(eq(plan_field_model&.id))
          expect(plan_field_model.attachments.map(&:content_file_name) == [attachment.content_file_name]).to(eq(true))
        ensure
          attachment&.destroy
          change&.destroy
        end

        it("with #{plan_field} planning field along with shared attachment") do
          change_params = update_change_params_hash
          shared_attachment = build_attachment(type: 'Itil::FormTemplate')
          change_params.merge!(default_planning_fields(plan_field, [], [shared_attachment&.id]))
          post(:create, construct_params({ type: 'CHANGE' }, change_params))
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          change = @account.itil_changes.find_by(display_id: parse_response(@response.body)['change']['id'])
          plan_field_model = change.send("#{plan_field}")
          expect(plan_field_model.attachments.map(&:content_file_name) == [shared_attachment.content_file_name]).to(eq(true))
        ensure
          shared_attachment&.destroy
          change&.destroy
        end

        it("with #{plan_field} planning field along with attachment and shared attachment") do
          change_params = update_change_params_hash
          attachment = build_attachment
          shared_attachment = build_attachment(type: 'Itil::FormTemplate')
          change_params.merge!(default_planning_fields(plan_field, [attachment&.id], [shared_attachment&.id]))
          post(:create, construct_params({ type: 'CHANGE' }, change_params))
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          change = @account.itil_changes.find_by(display_id: parse_response(@response.body)['change']['id'])
          plan_field_model = change.send("#{plan_field}")
          expect(attachment&.reload.attachable_id).to(eq(plan_field_model&.id))
          expect(plan_field_model.attachments.map(&:content_file_name) == [attachment.content_file_name, shared_attachment.content_file_name]).to(eq(true))
        ensure
          attachment&.destroy
          shared_attachment&.destroy
          change&.destroy
        end
      end

      context 'custom planning field create usecases' do
        before(:each) do
          @custom_field_name = 'cf_plan_tester'
          @custom_planning_field = @account.change_planning_fields.build(label: Faker::Lorem.characters(number: 10),
            field_type: 'planning_field', description: '', active: true, position: 22, choices: ([]),
            field_options: ({ meta: ({ visible_in_portal: true, editable_in_portal: true, required_in_portal: false }) }))
          @custom_planning_field.name = "#{@custom_field_name}_#{@account.id}"
          @custom_planning_field.workspace_id = Workspace.primary_workspace_display_id
          @custom_planning_field.build_field_mapping({ position: nil, field_type: 'planning_field' })
          @custom_planning_field.save
          @account.clear_change_planning_fields_from_cache
          Workspace.primary_workspace.clear_change_planning_fields_from_cache
          @account.clear_workspaces_from_cache
          @account.reload
        end

        after(:each) do
          @custom_planning_field&.destroy
          @account.clear_change_planning_fields_from_cache
          Workspace.primary_workspace.clear_change_planning_fields_from_cache
          @account.clear_workspaces_from_cache
          @custom_field_name = nil
        end

        it('with invalid custom planning field name') do
          change_params = update_change_params_hash
          change_params.merge!(custom_planning_fields("#{@custom_field_name}_test"))
          post(:create, construct_params({ type: 'CHANGE' }, change_params))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it('with invalid params') do
          change_params = update_change_params_hash
          change_params.merge!(invalid_cf_planning_field(@custom_field_name))
          post(:create, construct_params({ type: 'CHANGE' }, change_params))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it('with shared attachment') do
          change_params = update_change_params_hash
          shared_attachment = build_attachment(type: 'Itil::FormTemplate')
          change_params.merge!(custom_planning_fields(@custom_field_name, [], [shared_attachment.id]))
          post(:create, construct_params({ type: 'CHANGE' }, change_params))
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          change = @account.itil_changes.find_by(display_id: parse_response(@response.body)['change']['id'])
          plan_field_model = change.send("#{@custom_field_name}_#{@account.id}")
          expect(plan_field_model.description).to(eq(@custom_field_name))
          expect(plan_field_model.change_id).to(eq(change.id))
          expect(plan_field_model.attachments.map(&:content_file_name) == [shared_attachment.content_file_name]).to(eq(true))
        ensure
          shared_attachment&.destroy
          change&.destroy
        end

        it('with custom planning field along with attachment and shared attachment') do
          change_params = update_change_params_hash
          attachment = build_attachment
          shared_attachment = build_attachment(type: 'Itil::FormTemplate')
          post(:create, construct_params({ type: 'CHANGE' }, change_params))
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          attachment&.destroy
          shared_attachment&.destroy
          change&.destroy
        end

        it('with blank planning field values should not get append Not given during change creation') do
          stub_public_api
          params = change_params
          params['planning_fields'] = { 'reason_for_change': { 'description': '' }, 'change_impact': { 'description': '' }, 'rollout_plan': { 'description': '' }, 'backout_plan': { 'description': '' }}
          post :create, params: construct_params({ type: 'CHANGE' }, params)[:params]
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          response_data = JSON.parse(response.body)
          expect(response_data['change']['planning_fields']['reason_for_change']['description_html']).to(be_empty)
          expect(response_data['change']['planning_fields']['reason_for_change']['description_text']).to(be_empty)
          expect(response_data['change']['planning_fields']['rollout_plan']['description_html']).to(be_empty)
          expect(response_data['change']['planning_fields']['rollout_plan']['description_text']).to(be_empty)
          expect(response_data['change']['planning_fields']['backout_plan']['description_html']).to(be_empty)
          expect(response_data['change']['planning_fields']['backout_plan']['description_text']).to(be_empty)
        end

        it 'with blank planning field values should not get append Not given during change updation' do
          stub_public_api
          change_item = create_change(change_params)
          params = change_params
          params['planning_fields'] = { 'reason_for_change': { 'description': '' }, 'change_impact': { 'description': '' }, 'rollout_plan': { 'description': '' }, 'backout_plan': { 'description': '' }}
          put :update, params: construct_params({ id: change_item.display_id, type: 'CHANGE' }, params )[:params]
          response_data = JSON.parse(response.body)
          expect(response_data['change']['planning_fields']['reason_for_change']['description_html']).to(be_empty)
          expect(response_data['change']['planning_fields']['reason_for_change']['description_text']).to(be_empty)
          expect(response_data['change']['planning_fields']['rollout_plan']['description_html']).to(be_empty)
          expect(response_data['change']['planning_fields']['rollout_plan']['description_text']).to(be_empty)
          expect(response_data['change']['planning_fields']['backout_plan']['description_html']).to(be_empty)
          expect(response_data['change']['planning_fields']['backout_plan']['description_text']).to(be_empty)
          assert_response(200)
        end
      end

      context '#Interstellar change Events' do
        it 'should create a new change and push custom event' do
          allow(Rails.env).to receive(:production?).and_return(true)
          allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
          key = Redis::RedisKeys::COMPLETED_FM_EVENTS % { account_id: @account.id }
          BaseRedis.remove_key(key)
          Sidekiq::Worker.clear_all
          post(:create, construct_params({ type: 'CHANGE' }, change_params))
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          expect(Sidekiq::Queues.jobs_by_worker['Interstellar::CustomEventsWorker'].first['args'].first['change']).to eq(true)
          expect((BaseRedis.get_expiry(key) != -1)).to be_truthy
          expect(BaseRedis.get_key(key).to_i).to eq(2**FreshmarketerConcern::FM_EVENT_MAPPINGS['change'])
        end

        it 'should create a new change and refrain pushing the custom event if account is not in trial state' do
          allow(Rails.env).to receive(:production?).and_return(true)
          allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
          key = Redis::RedisKeys::COMPLETED_FM_EVENTS % { account_id: @account.id }
          BaseRedis.remove_key(key)
          Sidekiq::Worker.clear_all
          post(:create, construct_params({ type: 'CHANGE' }, update_change_params_hash))
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          expect(Sidekiq::Queues.jobs_by_worker['Interstellar::CustomEventsWorker']).to eq([])
          expect(BaseRedis.get_key(key)).to be_nil
        end
      end
    end

    context '#detect_collision' do
      context 'invalid cases' do
        it('should fail when item_ids and change_id missing') do
          query_params = { planned_start_date: '2023-09-27T04:30:00Z', planned_end_date: '2023-09-28T04:30:00Z', type: 'CHANGE' }
          get(:detect_collision, controller_params(query_params))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it('should fail when item_ids and change_id missing') do
          query_params = { change_id: 0, item_ids: '0,1', planned_start_date: '2023-09-27T04:30:00Z', planned_end_date: '2023-09-28T04:30:00Z', type: 'CHANGE' }
          get(:detect_collision, controller_params(query_params))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        %w(details new).each do |page|
          it("should fail in #{page} when date fields are not valid") do
            query_params = collision_params(page, change.display_id, '2023-09-', '2023-09-28T04:30:00Z')
            get(:detect_collision, controller_params(query_params))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }

            query_params = collision_params(page, change.display_id, '2023-09-27T04:30:00Z', '2023-09-999')
            get(:detect_collision, controller_params(query_params))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }

            query_params = collision_params(page, change.display_id, '2023-', '2023-09')
            get(:detect_collision, controller_params(query_params))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }

            query_params = collision_params(page, change.display_id, 'test', 'tester')
            get(:detect_collision, controller_params(query_params))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          end

          it("should fail when change_id/item_ids is not numeric in #{page}") do
            query_params = collision_params(page, 'abcb')
            get(:detect_collision, controller_params(query_params))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          end
        end
      end

      context 'in details page' do
        context 'invalid cases' do
          it('should fail with planned_end_date missing') do
            query_params = { change_id: change.display_id, planned_start_date: '2023-09-28T04:30:00Z', type: 'CHANGE' }
            get(:detect_collision, controller_params(query_params))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          end

          it('should fail with planned_start_date missing') do
            query_params = { change_id: change.display_id, planned_end_date: '2023-09-28T04:30:00Z', type: 'CHANGE' }
            get(:detect_collision, controller_params(query_params))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          end

          it('should fail with invalid change_id') do
            query_params = { change_id: 0, planned_end_date: '2023-09-28T04:30:00Z', type: 'CHANGE' }
            get(:detect_collision, controller_params(query_params))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          end
        end

        it 'get empty asset collision when there are no assets assigned' do
          test_model = create_change(change_params)
          get(:detect_collision, controller_params(valid_collision_param(test_model)))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          resp = parse_response(@response.body)
          expect(false).to(eq(resp['collision']))
          expect({}).to(eq(resp['result']))
        end

        it 'get asset collisions between changes' do
          item_type = @account.ci_types.first
          config_item = item_type.config_items.build(name: Faker::Name.name)
          config_item.save!

          change1 = create_change(change_params)
          change1.planned_start_date = Time.zone.now.beginning_of_week + 1.hour
          change1.planned_end_date = Time.zone.now.beginning_of_week + 4.hours
          change1.cmdb_requests_attributes = { assets: [config_item] }
          change1.save

          change2 = create_change(change_params)
          change2.cmdb_requests_attributes = { assets: [config_item] }
          change2.save

          get(:detect_collision, controller_params({ change_id: change2.display_id,
            planned_start_date: (Time.zone.now.beginning_of_week + 2.hours).utc.iso8601,
            planned_end_date: (Time.zone.now.beginning_of_week + 3.hours).utc.iso8601,
            type: 'CHANGE'
          }))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          resp = parse_response(@response.body)
          expect(true).to(eq(resp['collision']))
          expect({ "#{config_item.name}" => [change1.display_id] }).to(eq(resp['result']))
        end
      end

      context 'in new page' do
        context 'invalid cases' do
          it('should fail with planned_end_date missing') do
            query_params = { item_ids: '1,2', planned_start_date: '2023-09-28T04:30:00Z', type: 'CHANGE' }
            get(:detect_collision, controller_params(query_params))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          end

          it('should fail with planned_start_date missing') do
            query_params = { item_ids: '1,2', planned_end_date: '2023-09-28T04:30:00Z', type: 'CHANGE' }
            get(:detect_collision, controller_params(query_params))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          end

          it 'should fail with invalid asset item_ids' do
            get(:detect_collision, controller_params({ item_ids: '0',
              planned_start_date: (Time.zone.now.beginning_of_week + 2.hours).utc.iso8601,
              planned_end_date: (Time.zone.now.beginning_of_week + 3.hours).utc.iso8601,
              type: 'CHANGE'
            }))
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          end
        end

        it 'get asset collisions between changes' do
          item_type = @account.ci_types.first
          config_item = item_type.config_items.build(name: Faker::Name.name)
          config_item.save!

          change_arr = []
          [1, 2, 3].each do
            change = create_change(change_params)
            change.planned_start_date = Time.zone.now.beginning_of_week + 1.hour
            change.planned_end_date = Time.zone.now.beginning_of_week + 4.hours
            change.cmdb_requests_attributes = { assets: [config_item] }
            change.save
            change_arr << change
          end

          get(:detect_collision, controller_params({ item_ids: "#{config_item.display_id}",
            planned_start_date: (Time.zone.now.beginning_of_week + 2.hours).utc.iso8601,
            planned_end_date: (Time.zone.now.beginning_of_week + 3.hours).utc.iso8601,
            type: 'CHANGE'
          }))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          resp = parse_response(@response.body)
          expect(true).to(eq(resp['collision']))
          expect({ "#{config_item.name}" => change_arr.map(&:display_id) }).to(eq(resp['result']))
        ensure
          config_item&.destroy
        end
      end
    end

    context '#update - property' do
      it 'should fail with proper lifecycle error for locked default fields' do
        state_flow = create_state_flow(StateMachine::StateFlow::STATES[:active])
        fields = @account.change_fields_from_cache.select { |f| %w(priority impact agent).include?(f.name) }
        state_flow.state_properties = { 'field_lock_config': { '1': fields.map(&:id) } }
        state_flow.save

        change_item = create_change(change_params)
        change_item.update(state_flow_id: state_flow.id)

        change_params = { priority: 2, impact: 2, agent_id: @agent.id }
        put :update, params: construct_params({ id: change_item.display_id, type: 'CHANGE' }, change_params)[:params]
        assert_response(400)
        resp = JSON.parse(@response.body)['errors'][0]
        expect('violated_change_lifecycle').to(eq(resp['code']))
        expect('Change lifecycle violated').to(eq(resp['message']))
        fields.each do |field|
          field_name = (field.name == 'agent') ? 'agent_id' : field.name
          expect("#{field.label} can't be modified, since its locked for current status").to(eq(resp['description'][field_name]))
        end
      ensure
        change_item.destroy
        state_flow.destroy
      end

      it 'should able to update change after sending skip_lifecycle_validation as params from public api' do
        stub_public_api
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
        state_flow = create_state_flow(StateMachine::StateFlow::STATES[:active])
        fields = @account.change_fields_from_cache.select { |f| %w(priority impact agent).include?(f.name) }
        state_flow.state_properties = { 'field_lock_config': { '1': fields.map(&:id) } }
        state_flow.save

        change_item = create_change(change_params)
        change_item.update(state_flow_id: state_flow.id)
        put :update, params: construct_params({ id: change_item.display_id, type: 'CHANGE', skip_lifecycle_validation: true, priority: 2 })[:params]
        resp = JSON.parse(@response.body)
        expect(resp['change']['priority']).to(eq(2))
        assert_response(200)
      end

      it 'should not update change after sending skip_lifecycle_validation as params from public api without admin priv' do
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
        stub_public_api
        state_flow = create_state_flow(StateMachine::StateFlow::STATES[:active])
        fields = @account.change_fields_from_cache.select { |f| %w(priority impact agent).include?(f.name) }
        state_flow.state_properties = { 'field_lock_config': { '1': fields.map(&:id) } }
        state_flow.save

        change_item = create_change(change_params)
        change_item.update(state_flow_id: state_flow.id)
        put :update, params: construct_params({ id: change_item.display_id, type: 'CHANGE', skip_lifecycle_validation: true, priority: 2 })[:params]
        resp = JSON.parse(@response.body)['errors'][0]
        expect(resp['code']).to(eq('invalid_field'))
        expect(resp['field']).to(eq('skip_lifecycle_validation'))
        assert_response(400)
      end

      it 'should throw validation error if we pass non-boolean value in skip_lifecycle_validation' do
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
        stub_public_api
        state_flow = create_state_flow(StateMachine::StateFlow::STATES[:active])
        fields = @account.change_fields_from_cache.select { |f| %w(priority impact agent).include?(f.name) }
        state_flow.state_properties = { 'field_lock_config': { '1': fields.map(&:id) } }
        state_flow.save

        change_item = create_change(change_params)
        change_item.update(state_flow_id: state_flow.id)
        put :update, params: construct_params({ id: change_item.display_id, type: 'CHANGE', skip_lifecycle_validation: Faker::Lorem.word, priority: 2 })[:params]
        resp = JSON.parse(@response.body)['errors'][0]
        expect(resp['code']).to(eq('datatype_mismatch'))
        expect(resp['field']).to(eq('skip_lifecycle_validation'))
        expect(resp['message']).to(eq('The value provided is of type String.It should be of type Boolean'))
        assert_response(400)
      end

      it 'should not update change after with wrong params skip_lifecycle_validation' do
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
        stub_public_api
        state_flow = create_state_flow(StateMachine::StateFlow::STATES[:active])
        fields = @account.change_fields_from_cache.select { |f| %w(priority impact agent).include?(f.name) }
        state_flow.state_properties = { 'field_lock_config': { '1': fields.map(&:id) } }
        state_flow.save

        change_item = create_change(change_params)
        change_item.update(state_flow_id: state_flow.id)
        put :update, params: construct_params({ id: change_item.display_id, type: 'CHANGE', skip_lifecyle_valition: true, priority: 2 })[:params]
        resp = JSON.parse(@response.body)['errors'][0]
        expect(resp['code']).to(eq('invalid_field'))
        assert_response(400)
      end

      it 'should fail with proper lifecycle error for locked custom field' do
        custom_text_field = create_custom_field('change', { field_type: 'custom_text' })
        state_flow = create_state_flow(StateMachine::StateFlow::STATES[:active])
        state_flow.state_properties = { 'field_lock_config': { '1': [custom_text_field.id] } }
        state_flow.save

        change_item = create_change(change_params)
        change_item.update(state_flow_id: state_flow.id)

        change_params = { custom_fields: { custom_text_field.field_display_name => Faker::Lorem.word } }
        put :update, params: construct_params({ id: change_item.display_id, type: 'CHANGE' }, change_params)[:params]
        assert_response(400)
        resp = JSON.parse(@response.body)['errors'][0]
        expect('violated_change_lifecycle').to(eq(resp['code']))
        expect('Change lifecycle violated').to(eq(resp['message']))
        expect("#{custom_text_field.field_display_name} can't be modified, since its locked for current status").to(eq(resp['description'][custom_text_field.field_display_name]))
      ensure
        custom_text_field.destroy
        change_item.destroy
        state_flow.destroy
        Account.current.clear_change_fields_from_cache
      end

      it 'should fail for invalid field update in state transition' do
        state_flow = @account.stateflows.find_by(name: 'Minor Change')
        state_transition = state_flow.state_transitions.first
        custom_field = create_custom_field('change', { field_type: 'custom_number' })
        department_field = @account.change_fields.detect { |field| field.name == 'department' }
        state_transition.entry_criteria = [
          {
            name: 'itil_tasks::status',
            value: 3,
            operator: 'is'
          },
          {
            name: 'change_plan',
            value: '',
            operator: 'is_not'
          },
          {
            fields: {
                custom_field.id => {
                    name: custom_field.name,
                    value: '',
                    operator: 'is_not',
                    custom_field: true
                },
                department_field.id => {
                    name: department_field.name,
                    value: '',
                    operator: 'is_not'
                }
            }
          }
        ]
        expect(state_transition.save!).to be(true)
        change_item = create_change
        status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]
        create_task({ owner_id: @agent.id, taskable_type: 'Itil::Change', taskable_id: change_item.id, status: status, taskable_display_id: change_item.display_id })
        put :update, params: construct_params({ id: change_item.display_id, type: 'CHANGE' }, { status: state_transition.to_state })[:params]
        assert_response(400)
        response_data = JSON.parse(@response.body)['errors'][0]
        expect('violated_change_lifecycle').to(eq(response_data['code']))
        expect('Change lifecycle violated').to(eq(response_data['message']))
      ensure
        custom_field.destroy
        change_item.destroy
        Account.current.clear_change_fields_from_cache
      end

      it 'should close change when there are required custom dropdown with default_category feature not available' do
        allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).with(:default_category).and_return(false)
        change_item = permissible_change
        change_item.update(state_flow_id: nil)
        custom_field = create_custom_field('change', { field_type: 'custom_dropdown' })
        @account.change_fields.find_by(id: custom_field.id).update(required: true)
        @account.clear_change_fields_from_cache
        selected_choice = custom_field.reload.picklist_values.first.value
        put :update, params: construct_params({ id: change_item.display_id, type: 'CHANGE'}, { description: 'abec', status: Itil::ChangeConstants::CLOSED, custom_fields: { custom_field.field_display_name => selected_choice } })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(selected_choice).to(eq(parse_response(@response.body)['change']['custom_fields']["#{custom_field.field_display_name}"]))
      ensure
        custom_field.destroy
        @account.clear_change_fields_from_cache
      end

      it 'should close change when there are required for closure custom dropdown with default_category feature not available' do
        allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).with(:default_category).and_return(false)
        change_item = permissible_change
        change_item.update(state_flow_id: nil)
        custom_field = create_custom_field('change', { field_type: 'custom_dropdown' })
        @account.change_fields.find_by(id: custom_field.id).update(required_for_closure: true)
        @account.clear_change_fields_from_cache
        selected_choice = custom_field.reload.picklist_values.first.value
        put :update, params: construct_params({ id: change_item.display_id, type: 'CHANGE'}, { description: 'abec', status: Itil::ChangeConstants::CLOSED, custom_fields: { custom_field.field_display_name => selected_choice } })[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(selected_choice).to(eq(parse_response(@response.body)['change']['custom_fields']["#{custom_field.field_display_name}"]))
      ensure
        custom_field.destroy
        @account.clear_change_fields_from_cache
      end
    end

    context '#update - edit' do
      context 'invalid usecases' do
        it 'should not update with invalid change id' do
          put :update, params: construct_params({ id: 0, type: 'CHANGE' }, { description: 'fefwd' })[:params]
          assert_response(404)
        end

        it 'should not update with invalid dept id, req id' do
          put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { department_id: 'fefwd' })[:params]
          assert_response(400)

          put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { email: 'fefwd' })[:params]
          assert_response(400)

          put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { requester_id: 'fefwd' })[:params]
          assert_response(400)
        end

        it 'should not update with invalid params' do
          put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { description: 'fefwd', attachment: 23425 })[:params]
          assert_response(400)

          put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { subject: 'fefwd', attachment: 23425 })[:params]
          assert_response(400)

          put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { subject: 2 })[:params]
          assert_response(400)

          put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { subject: '333', shared_attachments: [11] })[:params]
          assert_response(400)
        end
      end

      it 'should update subject, description' do
        text_to_update = Faker::Lorem.characters(number: 30)
        put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { description: text_to_update })[:params]
        assert_response(200)
        expect(text_to_update).to(eq(parse_response(@response.body)['change']['description']))

        put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { subject: text_to_update })[:params]
        assert_response(200)
        expect(text_to_update).to(eq(parse_response(@response.body)['change']['subject']))
      end

      it 'should update description along with attachment' do
        test_obj = change
        attachment = build_attachment
        attachment1 = build_attachment
        text_to_update = Faker::Lorem.characters(number: 30)
        put :update, params: construct_params({ id: test_obj.display_id, type: 'CHANGE' }, { description: text_to_update, attachments: [attachment.id, attachment1.id] })[:params]
        assert_response(200)
        expect(text_to_update).to(eq(parse_response(@response.body)['change']['description']))
        expect(attachment&.reload.attachable_id).to(eq(test_obj&.id))
        expect(attachment1&.reload.attachable_id).to(eq(test_obj&.id))
        expect(test_obj.attachments.count == 2).to(eq(true))
        expect(test_obj.attachments.map(&:content_file_name) == [attachment.content_file_name, attachment1.content_file_name]).to(eq(true))
      ensure
        attachment&.destroy
        attachment1&.destroy
        test_obj&.destroy
      end

      it 'should update requester, department' do
        req_email = Faker::Internet.email
        put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { email: req_email })[:params]
        assert_response(200)
        expect(req_email).to(eq(parse_response(@response.body)['change']['requester']['email']))

        user_id = @account.users.first.id
        put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { requester_id: user_id })[:params]
        assert_response(200)
        expect(user_id).to(eq(parse_response(@response.body)['change']['requester_id']))
        expect(user_id).to(eq(parse_response(@response.body)['change']['requester']['id']))

        dept = Itil::Department.create!({ name: Faker::Lorem.characters(number: 15) })
        put :update, params: construct_params({ id: change.display_id, type: 'CHANGE' }, { department_id: dept.id })[:params]
        assert_response(200)
        expect(dept.id).to(eq(parse_response(@response.body)['change']['department_id']))
        expect(dept.id).to(eq(parse_response(@response.body)['change']['department']['id']))
      ensure
        dept&.destroy
      end
    end
  end

  context 'public_api' do
    before do
      stub_public_api
    end

    it 'should include custom fields in public api index response' do
      10.times do
        create_change(change_params)
      end
      stub_search_response('change')
      get :index, params: controller_params(type: 'CHANGE')[:params]
      assert_response(200)
      expect(parse_response(@response.body)['changes'].first.keys).to include('custom_fields')
    end

    it 'should include text field value in a custom field' do
      custom_field = create_custom_field('change', { field_type: 'custom_text' })
      change = create_change(change_params)
      change.custom_field.update("#{custom_field.column_name}" => 'test')
      get :show, params: controller_params({ id: change.display_id, type: 'CHANGE' })[:params]
      assert_response(200)
      expect('test').to(eq(parse_response(@response.body)['change']['custom_fields']["#{custom_field.field_display_name}"]))
    end
  end

  it 'should not include custom fields in private api index response' do
    stub_private_api
    create_change(change_params)
    get :index, params: controller_params(type: 'CHANGE')[:params]
    assert_response(200)
    expect(parse_response(@response.body)['changes'].first.keys).not_to include('custom_fields')
  ensure
    stub_public_api
  end

  context 'when agent tries to create change in global workspace' do
    it 'should return 400 and not allow the user to create change' do
      params = change_params
      params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID

      post :create, params: construct_params({ type: 'CHANGE' }, params)[:params]

      assert_response(400)
      match_json([bad_request_error_pattern(:workspace_id, 'Not a valid Workspace', code: :invalid_value)])
    end
  end

  it_behaves_like 'api_form_fields', module_name: :change

  describe 'Sanitizing picklist values' do
    before_all do
      @global_ws = create_workspaces({template_type: Workspace::TEMPLATE_TYPE[:global], display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
      @primary_ws = create_workspaces({primary: true, template_type: Workspace::TEMPLATE_TYPE[:it], display_id: Workspace.primary_workspace_display_id})
      @primary_ws.make_current
    end
    context 'Change create' do
      it 'custom dropdown values should be sanitized' do
        custom_field = create_custom_field_dropdown('change', Faker::Lorem.word, ['Test&amp;3'], @primary_ws.display_id)
        params = change_params.merge(custom_fields: { custom_field.field_display_name => 'Test&3'})
        post :create, params: construct_params({type: 'CHANGE'}, params)[:params]
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        response_body = parse_response(response.body)
        expect(response_body.dig('change', 'custom_fields', custom_field.field_display_name)).to eq('Test&amp;3')
      end

      it 'custom multi select dropdown values should be sanitized' do
        custom_field = create_custom_field('change', { field_type: 'custom_multi_select_dropdown', label: Faker::Lorem.word, workspace_id: @primary_ws.display_id } )
        custom_field.update(name: "msf_#{custom_field.name}")
        create_picklist_value(custom_field.id, 'Itil::CustomFormField', 3, 'Test&amp;3')
        params = change_params.merge(custom_fields: { custom_field.field_display_name => ['Test&3']})
        post :create, params: construct_params({type: 'CHANGE'}, params)[:params]
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        response_body = parse_response(response.body)
        expect(response_body.dig('change', 'custom_fields', custom_field.field_display_name)).to eq(['Test&3'])
      end

      it 'custom nested field values should be sanitized' do
        custom_field = create_custom_field('change', field_type: 'nested_field', workspace_id: @primary_ws.display_id)
        picklist_value = create_picklist_value(custom_field.id, 'Itil::CustomFormField', 3, 'Test&amp;1')
        sub_picklist_value = create_picklist_value(picklist_value.id, 'Itil::PicklistValue', 1, 'Test&amp;2')
        create_picklist_value(sub_picklist_value.id, 'Itil::PicklistValue', 1, 'Test&amp;3')
        picklist_field_value = picklist_value
        params = change_params.merge(custom_fields: { custom_field.field_display_name => 'Test&1'})
        custom_field.nested_fields.each do |nested_field|
          sub_picklist_value = picklist_field_value.sub_picklist_values.first
          params.dig(:custom_fields).merge!(nested_field.field_display_name => CGI.unescapeHTML(sub_picklist_value.value))
          picklist_field_value = sub_picklist_value
        end
        post :create, params: construct_params({type: 'CHANGE'}, params)[:params]
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        response_body = parse_response(response.body)
        expect(response_body.dig('change', 'custom_fields', custom_field.field_display_name)).to eq(picklist_value.value)
        custom_field.nested_fields.each do |nested_field|
          sub_picklist_value = picklist_value.sub_picklist_values.first
          expect(response_body.dig('change', 'custom_fields', nested_field.field_display_name)).to eq(sub_picklist_value.value)
          picklist_value = sub_picklist_value
        end
      end
    end

    context 'Change update' do
      it 'custom dropdown values should be sanitized' do
        custom_field = create_custom_field_dropdown('change', Faker::Lorem.word, ['Test&amp;3'], @primary_ws.display_id)
        change = create_change(change_params.merge({workspace_id: @primary_ws.display_id}))
        put :update, params: construct_params({ id: change.reload.display_id, type: 'CHANGE' }, { custom_fields: { custom_field.field_display_name => 'Test&3' }})[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_body = parse_response(response.body)
        expect(response_body.dig('change', 'custom_fields', custom_field.field_display_name)).to eq('Test&amp;3')
      end

      it 'custom multi select dropdown values should be sanitized' do
        custom_field = create_custom_field('change', { field_type: 'custom_multi_select_dropdown', label: Faker::Lorem.word, workspace_id: @primary_ws.display_id } )
        custom_field.update(name: "msf_#{custom_field.name}")
        create_picklist_value(custom_field.id, 'Itil::CustomFormField', 3, 'Test&amp;3')
        change = create_change(change_params.merge({workspace_id: @primary_ws.display_id}))
        put :update, params: construct_params({ id: change.reload.display_id, type: 'CHANGE' }, { custom_fields: { custom_field.field_display_name => ['Test&3'] }})[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_body = parse_response(response.body)
        expect(response_body.dig('change', 'custom_fields', custom_field.field_display_name)).to eq(['Test&3'])
      end

      it 'custom nested field values should be sanitized' do
        custom_field = create_custom_field('change', field_type: 'nested_field', workspace_id: @primary_ws.display_id)
        picklist_value = create_picklist_value(custom_field.id, 'Itil::CustomFormField', 3, 'Test&amp;1')
        sub_picklist_value = create_picklist_value(picklist_value.id, 'Itil::PicklistValue', 1, 'Test&amp;2')
        create_picklist_value(sub_picklist_value.id, 'Itil::PicklistValue', 1, 'Test&amp;3')
        picklist_field_value = picklist_value
        change = create_change(change_params.merge({workspace_id: @primary_ws.display_id}))
        params = { custom_fields: { custom_field.field_display_name => 'Test&1'} }
        custom_field.nested_fields.each do |nested_field|
          sub_picklist_value = picklist_field_value.sub_picklist_values.first
          params.dig(:custom_fields).merge!(nested_field.field_display_name => CGI.unescapeHTML(sub_picklist_value.value))
          picklist_field_value = sub_picklist_value
        end
        put :update, params: construct_params({ id: change.reload.display_id, type: 'CHANGE' }, params)[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_body = parse_response(response.body)
        expect(response_body.dig('change', 'custom_fields', custom_field.field_display_name)).to eq(picklist_value.value)
        custom_field.nested_fields.each do |nested_field|
          sub_picklist_value = picklist_value.sub_picklist_values.first
          expect(response_body.dig('change', 'custom_fields', nested_field.field_display_name)).to eq(sub_picklist_value.value)
          picklist_value = sub_picklist_value
        end
      end
    end
  end

  include_examples 'd42 collision detection specs'

  describe 'API v2 Sorting Parameter Mapping' do
    context 'Public API v2 requests with sorting parameters' do
      before do
        stub_public_api
      end

      it 'should map order_by and order_type parameters to wf_order and wf_order_type for Elasticsearch' do
        # Create test changes with different priorities
        change1 = create_change(priority: Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:low])
        change2 = create_change(priority: Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high])
        change3 = create_change(priority: Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:medium])

        # Mock ItilEsFilter to capture the parameters passed to SearchClient
        captured_params = {}
        allow(Itil::ItilEsFilter).to receive(:new) do |params, _request_id|
          captured_params = params
          # Return a mock that behaves like ItilEsFilter
          mock_filter = instance_double('Itil::ItilEsFilter')
          allow(mock_filter).to receive(:filter).and_return([change1, change2, change3])
          mock_filter
        end

        get :index, params: controller_params({
          type: 'CHANGE',
          order_by: 'priority',
          order_type: 'asc'
        })[:params]

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(captured_params[:wf_order]).to eq('priority')
        expect(captured_params[:wf_order_type]).to eq('asc')
      end

      it 'should handle different sort fields correctly' do
        # Mock ItilEsFilter to capture the parameters
        captured_params = {}
        allow(Itil::ItilEsFilter).to receive(:new) do |params, _request_id|
          captured_params = params
          mock_filter = instance_double('Itil::ItilEsFilter')
          allow(mock_filter).to receive(:filter).and_return([])
          mock_filter
        end

        get :index, params: controller_params({
          type: 'CHANGE',
          order_by: 'created_at',
          order_type: 'desc'
        })[:params]

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(captured_params[:wf_order]).to eq('created_at')
        expect(captured_params[:wf_order_type]).to eq('desc')
      end

      it 'should handle status field mapping for Elasticsearch' do
        # Mock ItilEsFilter to capture the parameters
        captured_params = {}
        allow(Itil::ItilEsFilter).to receive(:new) do |params, _request_id|
          captured_params = params
          mock_filter = instance_double('Itil::ItilEsFilter')
          allow(mock_filter).to receive(:filter).and_return([])
          mock_filter
        end

        get :index, params: controller_params({
          type: 'CHANGE',
          order_by: 'status',
          order_type: 'asc'
        })[:params]

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(captured_params[:wf_order]).to eq('status')
        expect(captured_params[:wf_order_type]).to eq('asc')
      end

      it 'should not interfere with private API parameter handling' do
        stub_private_api
        stub_change_search_list(@account.itil_changes.where(deleted: false).ids)

        # Private API should use its own parameter mapping
        index_params = build_private_index_params(order_by: 'priority', order_type: 'asc')

        get(:index, controller_params(index_params, true))

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        stub_public_api
      end

      it 'should handle requests without sorting parameters gracefully' do
        # Mock ItilEsFilter to capture the parameters
        captured_params = {}
        allow(Itil::ItilEsFilter).to receive(:new) do |params, _request_id|
          captured_params = params
          mock_filter = instance_double('Itil::ItilEsFilter')
          allow(mock_filter).to receive(:filter).and_return([])
          mock_filter
        end

        get :index, params: controller_params({
          type: 'CHANGE'
        })[:params]

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }  # Should not have wf_order or wf_order_type when no sorting params provided
        expect(captured_params[:wf_order]).to be_nil
        expect(captured_params[:wf_order_type]).to be_nil
      end
    end
  end

  def create_picklist_value(field_id, field_type, pos, value)
    picklist_value = FactoryBot.build(:itil_picklist_value, pickable_id: field_id, pickable_type: field_type, position: pos, value: value, account_id: @account.id)
    picklist_value.save
    picklist_value
  end
end
