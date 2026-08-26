# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('spec/support/itil/admin_helper.rb')

RSpec.describe Release::ReleasesController, type: :controller, v2_controller: true do
  routes { Release::Engine.routes }

  include Itil::ChangeHelper
  include Itil::ReleaseHelper
  include Itil::ModulesAssociationHelper
  include Itil::ItilModuleHelper
  include Cmdb::CmdbTestHelper
  include ReleaseTestHelper
  include Itil::AdminHelper
  include Itil::FilterHelper
  include Release::ReleaseTaskTestHelper
  include RolesHelper
  include UsersHelper
  include GroupHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerTestHelper

  before(:each) do
    setup
  end

  def wrap_cname(params = {})
    { release: params }
  end

  let(:release) { create_release }

  let(:user) { add_test_agent(@account) }

  def my_filter
    @account.release_filters.find_by(name: 'My Releases', model_class_name: 'Itil::Release')
  end

  def create_perso_column_view
    rpv = @agent.release_personalised_columns_view.new(data_set: ({ columns: ({ requester: 1, ticket_subject: 2, display_id: 2, state: 3, sla_status: 4, department_name: 5, status_approval: 6 }) }), workspace_id: 2)
    rpv.save
  end

  def default_order_fields
    %w(created_at updated_at priority status subject requester_name release_type_name department_name planned_start_date planned_end_date workspace_name category sub_category item_category)
  end

  def module_type
    'release'
  end

  def default_params_hash(params = {})
    {
      filter: (params[:filter] || 'all'),
      include: (params[:include] || 'requester, release_status, agent, department, group'),
      order_by: (params[:order_by] || 'created_at'),
      order_type: (params[:order_type] || 'asc'),
      page: (params[:page] || '1'),
      version: '_',
      type: 'RELEASE'
    }
  end

  def build_private_index_params(params = {})
    params_hash = default_params_hash(params)
    params_hash[:query_hash] = params[:query_hash] if params[:query_hash]
    params_hash[:only] = params[:only] if params[:only]
    params_hash[:fallback] = params[:fallback] if params[:fallback]
    params_hash[:requester_id] = params[:requester_id] if params[:requester_id]
    params_hash[:email] = params[:email] if params[:email]
    params_hash
  end

  def stub_release_search_list(release_ids)
    result_hash = { 'total' => release_ids.count, 'results' => release_ids }.to_json
    req_client = Response.new('')
    req_client.status = 200
    req_client.body = result_hash
    allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
    stub_private_api
    set_authorization_nil
  end

  class Response
    attr_accessor :code, :body, :status

    def initialize(code = 200, body = {}, status = 200)
      @code = code
      @body = body
      @status = status
    end
  end

  def enable_move_ws_checks
    @accessible_workspace = create_workspaces({template_type: 1})
    @agent.user_roles.each do |user_role|
      RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: @accessible_workspace.display_id}).call
    end
    test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_ci view_releases manage_releases delete_releases edit_releases move_releases])
    RoleAssignmentService::Create.new({role_hash: {role_id: test_role.id, workspace_id: @accessible_workspace.display_id}, user_obj: @agent}).call
    RoleAssignmentService::Create.new({role_hash: {role_id: test_role.id, workspace_id: Workspace.primary_workspace_display_id}, user_obj: @agent}).call
    @agent.workspace_privileges.create(workspace_id: @accessible_workspace.display_id)
    @agent.workspace_privileges.create(workspace_id: Workspace.primary_workspace_display_id)
    log_in(@agent)
  end

  def disable_move_ws_checks
    @agent.user_roles.each do |user_role|
      RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: Workspace.primary_workspace_display_id}).call
    end
    @agent.workspace_privileges.find_by(workspace_id: Workspace.primary_workspace_display_id).try(:destroy)
  end

  def move_ws_values
    pw_id = Workspace.primary_workspace.display_id
    @group = create_group(@account, workspace_id: pw_id)
    @agent_group = @agent.agent_groups.create(group_id: @group.id, observer: false, workspace_id: pw_id)
    @move_release = create_release(workspace_id: pw_id)
    @move_params = { workspace_id: pw_id, group_id: @group.id, owner_id: @agent_group.user_id }
  end

  def destroy_move_ws_values
    @group&.destroy
    @agent_group&.destroy
    @move_release&.destroy
  end

  def set_agent_locale_to_english
    @agent.language = 'en'
    @agent.save
  end

  def set_agent_locale_to_french
    @agent.language = 'fr'
    @agent.save
  end

  describe '#List view API cases' do
    # advanced filter index API testcase starts.
    it_behaves_like 'advanced_filters_v2', module_name: :release
    # advanced filter index API testcase ends.

    # bulk action testcase starts
    it_behaves_like 'api_bulk_actions', module_name: :release
    # bulk action testcase ends

    # Quick Actions test cases starts
    it_behaves_like 'api_quick_actions', module_name: :release
    # Quick Actions test cases ends

    # export API testcase starts.
    it_behaves_like 'export_api_action', module_name: :release
    # export API testcase ends.

    # ember set_view_preference API testcase starts.
    it_behaves_like 'set_view_preference', module_name: :release
    # ember set_view_preference API testcase ends.

    # ember advanced_filters_v2 bulk actions testcase starts.
    it_behaves_like 'advanced_filters_v2 bulk actions', module_name: 'release'
    # ember advanced_filters_v2 bulk actions testcase ends.
    it 'should exclude unassigned changes filter based on workspace privilege at group level' do
      User.current = add_test_esm_agent(@account)
      allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return( { group: { ws:  [2], gp: [0, 44]} })
      query = "(((group_id:44 OR (owner_id:#{User.current.id} AND group_id:0)) AND workspace_id:2))"
      expect(Object.new.extend(Dashboard::Search::QueryHelper).workspace_permission('release')).to eq(query)
    end
  end

  it 'should close release when there are required custom dropdown with default_category feature not available' do
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
    allow_any_instance_of(Account).to receive(:features_included?).with(:default_category).and_return(false)
    release_item = create_release
    release_item.owner = @agent
    release_item.save!

    custom_field = create_custom_field('release', { field_type: 'custom_dropdown' })
    @account.release_fields.find_by(id: custom_field.id).update(required: true)
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ReleaseField', workspace_id: Workspace.current.display_id)
    DataVersion::Account.set(account_id: @account.id, entity: 'Itil::ReleaseField')
    selected_choice = custom_field.reload.picklist_values.first.value
    put :update, params: construct_params({ id: release_item.display_id, type: 'RELEASE'}, { description: 'abec', status: Itil::ReleaseConstants::COMPLETED, custom_fields: { custom_field.field_display_name => selected_choice } })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(selected_choice).to(eq(parse_response(@response.body)['release']['custom_fields']["#{custom_field.field_display_name}"]))
  ensure
    custom_field.destroy
  end

  it 'should close release when there are required for closure custom dropdown with default_category feature not available' do
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
    allow_any_instance_of(Account).to receive(:features_included?).with(:default_category).and_return(false)
    release_item = create_release
    release_item.owner = @agent
    release_item.save!

    custom_field = create_custom_field('release', { field_type: 'custom_dropdown' })
    @account.release_fields.find_by(id: custom_field.id).update(required_for_closure: true)
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ReleaseField', workspace_id: Workspace.current.display_id)
    DataVersion::Account.set(account_id: @account.id, entity: 'Itil::ReleaseField')
    selected_choice = custom_field.reload.picklist_values.first.value
    put :update, params: construct_params({ id: release_item.display_id, type: 'RELEASE'}, { description: 'abec', status: Itil::ReleaseConstants::COMPLETED, custom_fields: { custom_field.field_display_name => selected_choice } })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(selected_choice).to(eq(parse_response(@response.body)['release']['custom_fields']["#{custom_field.field_display_name}"]))
  ensure
    custom_field.destroy
  end

  it 'should close release when there are (required & required for closure) custom dropdown with default_category feature not available' do
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
    allow_any_instance_of(Account).to receive(:features_included?).with(:default_category).and_return(false)
    release_item = create_release
    release_item.owner = @agent
    release_item.save!

    custom_field1 = create_custom_field('release', { field_type: 'custom_dropdown' })
    @account.release_fields.find_by(id: custom_field1.id).update(required: true)

    custom_field2 = create_custom_field('release', { field_type: 'custom_dropdown' })
    @account.release_fields.find_by(id: custom_field2.id).update(required_for_closure: true)
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ReleaseField', workspace_id: Workspace.current.display_id)
    DataVersion::Account.set(account_id: @account.id, entity: 'Itil::ReleaseField')
    selected_choice1 = custom_field1.reload.picklist_values.first.value
    selected_choice2 = custom_field2.reload.picklist_values.first.value
    put :update, params: construct_params({ id: release_item.display_id, type: 'RELEASE'}, { description: 'abec', status: Itil::ReleaseConstants::COMPLETED, custom_fields: { custom_field1.field_display_name => selected_choice1, custom_field2.field_display_name => selected_choice2 } })[:params]
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(selected_choice1).to(eq(parse_response(@response.body)['release']['custom_fields']["#{custom_field1.field_display_name}"]))
    expect(selected_choice2).to(eq(parse_response(@response.body)['release']['custom_fields']["#{custom_field2.field_display_name}"]))
  ensure
    custom_field1.destroy
    custom_field2.destroy
  end

  describe '#private API' do

    before(:each) do
      stub_private_api
      set_authorization_nil
    end

    after(:each) do
      stub_public_api
    end

    context 'translations' do
      before(:each) do
        stub_private_api
        set_agent_locale_to_french
        request.headers['Accept-Language'] = 'fr'
      end

      after(:each) do
        set_agent_locale_to_english
        I18n.locale = 'en'
        stub_public_api
      end

      it 'release form fields translations' do
        get :api_form_fields, controller_params(type: 'release')
        form_fields = @account.release_fields_from_cache
        result = JSON.parse(response.body)['release_fields']
        assert_response(200)
        expect(:fr).to(eq(I18n.locale))
        result.each do |item|
          field = form_fields.find { |field| (field.id == item['id']) }
          expect(field&.translated_label).to(eq(item['label']))
          expect(field&.api_choices(true)&.first[:label]).to(eq(item['choices'].first['label'])) if item['field_type'] == 'custom_dropdown'
          expect(field&.api_choices(true)&.first[:label]).to(eq(item['choices'].first['label'])) if item['field_type'] == 'custom_multi_select_dropdown'
          expect(field&.api_translated_nested_choices&.first[:label]).to(eq(item['choices'].first['label'])) if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(item['field_type'])
          expect(Itil::DepartmentBlueprint.render_as_json(Account.current.departments, view: :choices)).to(eq(item['choices'])) if item['field_type'] == 'default_department'
        end
      end

      it 'release activity translations' do
        new_release = create_release
        get :activities, controller_params(id: new_release.display_id, type: 'RELEASE')
        assert_response(200)
        expect(:fr).to(eq(I18n.locale))
        # since it's a newly created release, only one activity will be there
        expected_string = Liquid::Template.parse(h I18n.t('itil.activities.releases.new_release.short')).render('user_path' => '').strip
        expected_string[0] = expected_string[0].upcase
        expect(parse_response(response.body)['activities'].last['content']).to eql(expected_string)
      end
    end

    it_behaves_like 'api_form_fields', module_name: :release

    context 'create' do
      it 'should create release with description as empty string when description is not sent' do
        params_hash = {
        subject: Faker::Lorem.words(number: 10).join(' '),
        status: 1,
        priority: 1,
        planned_start_date: DateTime.now.utc.iso8601,
        planned_end_date: (DateTime.now + 1.day).utc.iso8601,
        release_type: 1
        }
        post :create, construct_params(params_hash.merge!(type: 'RELEASE'))
        response_hash = JSON.parse(response.body)
        expect(response_hash['release']['description']).to eq('')
        expect(response_hash['release']['description_text']).to eq('')
      end

      it 'should create release with status as completed' do
        params_hash = release_api_params(status: Itil::ReleaseConstants::COMPLETED)
        post :create, construct_params(params_hash.merge!(type: 'RELEASE'))
        response_hash = JSON.parse(response.body)
        release = @account.releases.find_by(display_id: response_hash['release']['id'])
        expect(response_hash).to match_json_expression(Release::ReleaseBlueprint.render_as_json(release, {view: :private_api_show, root: :release}))
      end

      it 'should create release with asset with default release_search_reindex' do
        config_item = get_asset_item
        params_hash = release_api_params.merge(assets: ([{ display_id: config_item.display_id }]))
        post :create, construct_params(params_hash.merge!(type: 'RELEASE'))
        response_hash = JSON.parse(response.body)
        release = @account.releases.find_by(display_id: response_hash['release']['id'])
        assert_includes(release.config_items.pluck(:display_id), config_item.display_id)
        assert_response(201)
      ensure
        release.destroy
        config_item.destroy
      end
    end

    context 'update' do
      it 'should update release with status as completed' do
        params_hash = release_api_params(status: Itil::ReleaseConstants::COMPLETED)
        post :update, construct_params(params_hash.merge!(id: release.display_id, type: 'RELEASE'))
        response_hash = JSON.parse(response.body)
        release = @account.releases.find_by(display_id: response_hash['release']['id'])
        expect(response_hash).to match_json_expression(Release::ReleaseBlueprint.render_as_json(release, {view: :private_api_show, root: :release}))
      end

      it 'should update release with status as completed and update work fields' do
        work_start_date = (DateTime.now + 1.day).utc.iso8601
        work_end_date = (DateTime.now + 3.day).utc.iso8601
        params_hash = release_api_params.merge(
          {
            status: Itil::ReleaseConstants::COMPLETED,
            planned_start_date: DateTime.now.utc.iso8601,
            planned_end_date: (DateTime.now + 4.day).utc.iso8601,
            work_start_date: work_start_date,
            work_end_date: work_end_date
          }
        )
        put :update, construct_params(params_hash.merge!(id: release.display_id, type: 'RELEASE'))
        response_hash = JSON.parse(response.body)
        release = @account.releases.find_by(display_id: response_hash['release']['id'])
        expect(response_hash).to match_json_expression(Release::ReleaseBlueprint.render_as_json(release, {view: :private_api_show, root: :release}))
        expect(Time.zone.parse(response_hash['release']['work_start_date'])).to eql(Time.zone.parse(work_start_date))
        expect(Time.zone.parse(response_hash['release']['work_end_date'])).to eql(Time.zone.parse(work_end_date))

        # updating planned start and end date should not update work_start_date and work_end_date
        # if status is 'COMPLETED'
        params_hash = {
          planned_start_date: (DateTime.now - 4.day).utc.iso8601,
          planned_end_date: (DateTime.now + 8.day).utc.iso8601
        }
        put :update, construct_params(params_hash.merge!(id: release.display_id, type: 'RELEASE'))
        response_hash = JSON.parse(response.body)
        expect(Time.zone.parse(response_hash['release']['work_start_date'])).to eql(Time.zone.parse(work_start_date))
        expect(Time.zone.parse(response_hash['release']['work_end_date'])).to eql(Time.zone.parse(work_end_date))

        # updating status to open should sync work dates and planned dates
        put :update, construct_params({ id: release.display_id, type: 'RELEASE', status: Itil::ReleaseConstants::OPEN })
        response_hash = JSON.parse(response.body)
        expect(Time.zone.parse(response_hash['release']['work_start_date'])).to eql(Time.zone.parse(params_hash[:planned_start_date]))
        expect(Time.zone.parse(response_hash['release']['work_end_date'])).to eql(Time.zone.parse(params_hash[:planned_end_date]))
      end

      it 'should update release with status as completed and work dates as planned dates if they are not set prior' do
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
        release.update!(
          planned_start_date: nil,
          planned_end_date: nil,
          work_start_date: nil,
          work_end_date: nil,
        )
        put :update, construct_params(
          {
            planned_start_date: (DateTime.now - 4.day).utc.iso8601,
            planned_end_date: (DateTime.now + 8.day).utc.iso8601,
            id: release.display_id,
            type: 'RELEASE',
            status: Itil::ReleaseConstants::COMPLETED
          }
        )
        response_hash = JSON.parse(response.body)
        expect(response_hash['release']['work_start_date']).to eql(response_hash['release']['planned_start_date'])
        expect(response_hash['release']['work_end_date']).to eql(response_hash['release']['planned_end_date'])
      end

      it 'should update release without changing the requester if updater is a different agent (non-requester)' do
        test_agent = add_test_esm_agent(@account)
        test_agent.allow_save = false
        test_agent.user_roles_attributes = [{ role_id: @account.roles.find_by(name: SpecConstants::SUPERVISOR).id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] , group_id: nil }]
        test_agent.save
        test_agent.reload

        login_as(test_agent)
        params_hash = release_api_params(status: Itil::ReleaseConstants::COMPLETED)
        initial_requester_id = release.requester_id
        put :update, construct_params(params_hash.merge!(id: release.display_id, type: 'RELEASE'))
        assert_response(200)
        release.reload
        expect(release.requester_id).to eql(initial_requester_id)
      end
    end

    context 'index' do
      it 'should return 400 with invalid params private' do
        index_params = build_ember_index_params(filter: 'x')
        get :index, params: controller_params(index_params, true)[:params]
        assert_response(400)
      end

      it 'should return 400 with invalid params value private' do
        index_params = build_ember_index_params(order_by: 12)
        get :index, params: controller_params(index_params, true)[:params]
        assert_response(400)
      end

      context 'with search stub' do
        before(:each) do
          stub_release_search_list(@account.releases.where(deleted: false).ids)
        end

        it 'should filter releases with valid default filter params private' do
          index_params = build_ember_index_params(filter: 'all')
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
        end

        it 'should filter releases with valid custom filter params private' do
          my_filter = @account.release_filters.find_by(name: 'My Releases', model_class_name: 'Itil::Release')
          index_params = build_ember_index_params(filter: my_filter.id)
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
        end

        it 'should filter releases with default filter private' do
          index_params = build_ember_index_params
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
        end

        it 'should filter releases with monitored_by default filter private' do
          index_params = build_ember_index_params(filter: 'monitored_by')
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
        end

        it 'should filter releases with deleted default filter private' do
          index_params = build_ember_index_params(filter: 'deleted')
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
        end

        it 'should filter releases with requester filter private' do
          user = add_new_user(@account)
          rel = @account.releases.first
          rel.update(requester_id: user.id)
          index_params = build_ember_index_params(requester_id: user.id)
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
          response = parse_response(@response.body)
          expect(response['releases'].first['requester_id']).to(eq(user.id))
        ensure
          user.destroy
        end

        it 'should filter releases with requester email private' do
          user = add_new_user(@account)
          rel = @account.releases.first
          rel.update(requester_id: user.id)
          index_params = build_ember_index_params(email: user.email)
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
          response = parse_response(@response.body)
          expect(response['releases'].first['requester_id']).to(eq(user.id))
        ensure
          user.destroy
        end

        it 'should filter releases with filter and requester private' do
          user = add_new_user(@account)
          rel = @account.releases.first
          rel.update(requester_id: user.id, status: 3)
          index_params = build_ember_index_params(filter: 'my_open', requester_id: user.id)
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)

          Itil::Release.where(deleted: 0).first.update(requester_id: user.id, status: 1)
          index_params = build_ember_index_params(filter: 'my_open', requester_id: user.id)
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
        ensure
          user.destroy
        end

        it 'should filter releases with responder filter in query hash private' do
          rel = create_release
          rel.owner = @agent
          rel.save!
          index_params = build_ember_index_params(query_hash: [{ condition: 'agent_id', operator: 'is_in', type: 'default', value: ([@agent.id.to_s]) }].to_json)
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
          response = parse_response(@response.body)
          rel_count = @account.releases.where(owner_id: @agent.id, deleted: false).count
          expect(rel_count).to(eq(response['releases'].size))
        ensure
          rel.destroy
        end

        it 'should filter releases with custom field with name as deleted' do
          custom_nested_field = create_custom_field('release', { field_type: 'nested_field', label: 'deleted' })
          rel = create_release
          rel.custom_field.update("#{custom_nested_field.column_name}".to_sym => custom_nested_field.reload.choices.first[0])
          index_params = build_ember_index_params(query_hash: [{ condition: 'deleted', operator: 'is', type: 'custom_field', value: custom_nested_field.reload.choices.first[0] }].to_json)
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
        ensure
          custom_nested_field.destroy
          rel.destroy
        end

        it 'should filter releases with department filter in query hash private' do
          dept = Itil::Department.create!({ name: Faker::Lorem.characters(number: 15) })
          rel = create_release
          rel.department = dept
          rel.save!
          index_params = build_ember_index_params(query_hash: [{ condition: 'department_id', operator: 'is_in', type: 'default', value: ([dept.id.to_s]) }].to_json)
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
          response = parse_response(@response.body)
          rel_count = @account.releases.where(department_id: dept.id, deleted: false).count
          expect(rel_count).to(eq(response['releases'].size))
        ensure
          rel.destroy
          dept.destroy
        end

        it 'should fetch only count from es private' do
          index_params = build_ember_index_params(only: 'count')
          rel_count = @account.releases.where(deleted: false).count
          allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to(receive(:fetch_count).and_return('total' => rel_count))
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
          response = parse_response(@response.body)
          expect(rel_count).to(eq(response['count']))
        end

        it 'should fetch only count from es for default filter private' do
          index_params = build_ember_index_params(filter: 'deleted', only: 'count')
          rel_count = @account.releases.where(deleted: true).count
          allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to(receive(:fetch_count).and_return('total' => rel_count))
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
          response = parse_response(@response.body)
          expect(rel_count).to(eq(response['count']))
        end

        it 'should fetch only count from es for query hash filter private' do
          rel = @account.releases.first
          rel.owner = @agent
          rel.save!
          rel_count = @account.releases.where(owner_id: @agent.id, deleted: false).count
          allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to(receive(:fetch_count).and_return('total' => rel_count))
          index_params = build_ember_index_params(only: 'count', query_hash: [{ condition: 'agent_id', operator: 'is_in', type: 'default', value: ([@agent.id.to_s]) }].to_json)
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
          response = parse_response(@response.body)
          expect(rel_count).to(eq(response['count']))
        end

        it 'should fetch only count from db when es fails private' do
          index_params = build_ember_index_params(only: 'count')
          rel_count = @account.releases.where(deleted: false).count
          expect_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to receive(:fetch_count).and_raise('all_releases')
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
          response = parse_response(@response.body)
          expect(rel_count).to(eq(response['count']))
        end

        it 'should filter releases without personalised columns private' do
          @agent.release_personalised_columns_view.destroy if @agent.release_personalised_columns_view
          get :index, params: controller_params(build_ember_index_params)[:params]
          assert_response(200)
        end

        it 'should filter releases with personalised columns private' do
          cols = { columns: { requester: 1 , ticket_subject: 2 , display_id: 2, department_name: 3, status: 4, category: 5, sub_category: 6, item_category: 7 }}
          if @agent.release_personalised_columns_view.nil? || @agent.release_personalised_columns_view.blank?
            @agent.release_personalised_columns_view.new(data_set: cols).save
          else
            @agent.release_personalised_columns_view.first.data_set = cols
            @agent.release_personalised_columns_view.first.save
          end
          get :index, params: controller_params(build_ember_index_params)[:params]
          assert_response(200)
        end

        it 'should filter releases with personalised columns and custom fields private' do
          count = 0
          cols = @account.release_fields.map(&:name).index_with { count += 1 }
          if @agent.release_personalised_columns_view.nil? || @agent.release_personalised_columns_view.blank?
            @agent.release_personalised_columns_view.new(data_set: ({ columns: cols })).save
          else
            @agent.release_personalised_columns_view.first.data_set = { columns: cols }
            @agent.release_personalised_columns_view.first.save
          end
          get :index, params: controller_params(build_ember_index_params)[:params]
          assert_response(200)
        end

        it 'should return 400 with invalid include params private' do
          index_params = build_ember_index_params(include: 'x, y, z')
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(400)
        end

        it 'should sideload include for releases with valid include params private' do
          index_params = build_ember_index_params(include: 'agent, requester, department, group')
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
        end

        it 'should sideload include for releases without requester include param private' do
          index_params = build_ember_index_params(include: 'agent, department, group')
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
        end

        it 'should sideload include for releases with valid include params without ember private' do
          index_params = build_ember_index_params(include: 'requester')
          index_params.delete(:filter)
          get(:index, controller_params(index_params, true))
          assert_response(200)
        end
      end

      it 'should load releases with and without wlm legacy private' do
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
        post :filtered_index, params: controller_params(list_headers: true, type: 'RELEASE')[:params]
        assert_response(200)

        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
        post :filtered_index, params: controller_params(list_headers: true, type: 'RELEASE')[:params]
        assert_response(200)
      end
    end
  end

  describe '#public API' do
    before(:each) do
      stub_public_api
    end

    context 'index' do
      before(:each) do
        stub_public_api
      end

      it 'should return 400 with include params' do
        index_params = build_public_index(include: 'stats')
        get :index, params: controller_params(index_params, true)[:params]
        pattern = [bad_request_error_pattern('include', :invalid_field)]
        assert_response(400)
        match_json(pattern)
      end

      it 'should return 400 with invalid params' do
        index_params = build_public_index(filter_name: 'x')
        get :index, params: controller_params(index_params, true)[:params]
        pattern = [bad_request_error_pattern('filter_name', :not_included, list: 'my_open,unassigned,completed,incompleted,deleted,all')]
        assert_response(400)
        match_json(pattern)
      end

      it 'should filter releases with valid filter params' do
        %w(my_open unassigned completed incompleted deleted all).each do |filter|
          index_params = build_public_index(filter_name: filter)
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
        end
      end

      it 'should filter releases with default filter' do
        index_params = build_public_index
        get :index, params: controller_params(index_params, true)[:params]
        assert_response(200)
      end

      it 'should filter deleted releases using default filter for deleted releases' do
        rel = create_release
        rel.update(deleted: true)
        index_params = build_public_index(filter_name: 'deleted')
        get :index, params: controller_params(index_params, true)[:params]
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['releases'].detect { |pro| pro['id'].eql?(rel.display_id) }['id']).to(eq(rel.display_id))
      end

      it 'should fetch releases with filter and requester' do
        user = add_new_user(@account)
        rel = @account.releases.first
        rel.update(requester_id: user.id, status: 3)
        index_params = build_public_index(filter_name: 'my_open', requester_id: user.id)
        get :index, params: controller_params(index_params, true)[:params]
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['releases'].size).to(eq(0))
        Itil::Release.where(deleted: 0).first.update(requester_id: user.id, status: 1)
        index_params = build_public_index(filter_name: 'my_open', requester_id: user.id)
        get :index, params: controller_params(index_params, true)[:params]
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['releases'].size).to(eq(1))
      ensure
        user.destroy
      end
    end

    context 'create' do
      it 'should create release with status as completed' do
        params_hash = release_api_params(status: Itil::ReleaseConstants::COMPLETED)
        post :create, construct_params(params_hash.merge!(type: 'RELEASE'))
        response_hash = JSON.parse(response.body)
        release = @account.releases.find_by(display_id: response_hash['release']['id'])
        expect(response_hash).to match_json_expression(Release::ReleaseBlueprint.render_as_json(release, {view: :public_api_show, root: :release}))
      end

      it 'should create release with description as empty string when description is not sent' do
        params_hash = {
          subject: Faker::Lorem.words(number: 10).join(' '),
          status: 1,
          priority: 1,
          planned_start_date: DateTime.now.utc.iso8601,
          planned_end_date: (DateTime.now + 1.day).utc.iso8601,
          release_type: 1
        }
        post :create, construct_params(params_hash.merge!(type: 'RELEASE'))
        response_hash = JSON.parse(response.body)
        expect(response_hash['release']['description']).to eq('')
        expect(response_hash['release']['description_text']).to eq('')
      end
    end

    context 'update' do
      it 'should update release with status as completed' do
        params_hash = release_api_params(status: Itil::ReleaseConstants::COMPLETED)
        post :update, construct_params(params_hash.merge!(id: release.display_id, type: 'RELEASE'))
        response_hash = JSON.parse(response.body)
        release = @account.releases.find_by(display_id: response_hash['release']['id'])
        expect(response_hash).to match_json_expression(Release::ReleaseBlueprint.render_as_json(release, {view: :public_api_show, root: :release}))
      end

      %w(public private).each do |api_version|
        it "should update release subject with spl characters - #{api_version}" do
          if api_version == 'private'
            stub_private_api
            set_authorization_nil
          end
          subject = '< Getting < ~!@#$%^&*()_+{}|":?>>` sd` fsd> , < d,. back up to speed > DFS > FDFSDF'
          test_release = create_release({ planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 1.hour) })
          put :update, construct_params({ id: test_release.reload.display_id, type: 'RELEASE' }, { subject: subject })
          assert_response(200)
          result_subject = parse_response(@response.body)['release']['subject']
          result_subject = CGI.unescapeHTML(result_subject) if api_version == 'public'
          expect(subject).to eq(result_subject)
        ensure
          test_release&.destroy
        end
      end
    end

    it_behaves_like 'itil_adjacent_items', module_name: :release

    describe '#activites' do
      before(:each) do
        stub_private_api
      end

      after(:each) do
        stub_public_api
      end

      context 'valid' do
        it 'should fetch activities with next_page_url if there are a lot of activities' do
          # create a lot of activities to make sure pagination is handled
          25.times do
            cloned_activity = release.activities.first.dup
            cloned_activity.save!
          end

          last_activity = release.activities.order(:id).last
          get :activities, controller_params(id: release.display_id, start_token: last_activity.id, type: 'RELEASE')
          assert_response(200)
          result = parse_response(response.body)
          result['activities'].each do |activity|
            expect(activity['actor']).not_to be nil
            expect(activity['content']).not_to be nil
            expect(activity['sub_contents']).not_to be nil
            expect(activity['created_at']).not_to be nil
            expect(result['next_page_url']).not_to be nil
          end

          # should get response when even when start token is not present
          get :activities, controller_params(id: release.display_id, type: 'RELEASE')
          assert_response(200)
          result = parse_response(response.body)
          expect(result['activities'].count).to be > 0
        end

        it 'should fetch activities without next_page_url if there are not a lot of activities' do
          last_activity = release.activities.last
          get :activities, controller_params(id: release.display_id, start_token: last_activity.id, type: 'RELEASE')
          assert_response(200)
          result = parse_response(response.body)
          result['activities'].each do |activity|
            expect(activity['actor']).not_to be nil
            expect(activity['content']).not_to be nil
            expect(activity['sub_contents']).not_to be nil
            expect(activity['created_at']).not_to be nil
            expect(result['next_page_url']).to be nil
          end
        end

        it 'should return activities when long description is used in activities' do
          cloned_activity = release.activities.first.dup
          cloned_activity.save!

          activity = release.activities.last
          activity.description = Itil::ReleaseConstants::ACCEPTED_ACTIVITY_DESCRIPTIONS[0]
          activity.save!

          get :activities, controller_params(id: release.display_id, type: 'RELEASE')
          assert_response(200)
          result = parse_response(response.body)
          result['activities'].each do |activity|
            expect(activity['actor']).not_to be nil
            expect(activity['content']).not_to be nil
            expect(activity['sub_contents']).not_to be nil
            expect(activity['created_at']).not_to be nil
            expect(result['next_page_url']).to be nil
          end
        end
      end

      context 'invalid' do
        it 'should not fetch activities for invalid release' do
          get :activities, controller_params(id: -5, type: 'RELEASE')
          assert_response(404)
        end
        it 'should not fetch activities if the user does not have required privileges' do
          allow_any_instance_of(User).to receive(:privilege?).and_call_original
          allow_any_instance_of(User).to receive(:privilege?).with(:view_releases, anything, anything).and_return(false)
          get :activities, controller_params(id: release.display_id, type: 'RELEASE')
          assert_response(403)
        end
      end
    end
    describe '#tabs' do
      before(:each) do
        allow_any_instance_of(Itil::PcrPathHelper).to receive(:ember_enabled?).and_return(true)
      end
      it_behaves_like 'itil_tabs', module_name: :release
      it 'should load associated change count in tabs api call' do
        items = []
        30.times do
          created_change = create_change
          items << created_change
          map_itil_records(release, created_change.id, :change, :link)
        end
        get :tabs, params: { id: release.display_id, type: 'RELEASE' }, format: :json
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        tabs = JSON.parse(response.body)
        association_tab_found = false
        tabs.each do |tab|
          if tab['name'] == 'associations'
            association_tab_found = true
            expect(tab['count']).to be_eql(release.list_changes.visible.size)
          end
        end
        expect(association_tab_found).to be(true)
      end
    end
  end

  describe 'Sanitizing picklist values' do
    before_all do
      @global_ws = create_workspaces({template_type: Workspace::TEMPLATE_TYPE[:global], display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
      @primary_ws = create_workspaces({primary: true, template_type: Workspace::TEMPLATE_TYPE[:it], display_id: Workspace.primary_workspace_display_id})
      @primary_ws.make_current
    end
    context 'Release create' do
      it 'custom dropdown values should be sanitized' do
        custom_field = create_custom_field_dropdown('release', Faker::Lorem.word, ['Test&amp;3'], @primary_ws.display_id)
        params = release_api_params.merge(custom_fields: { custom_field.field_display_name => 'Test&3'})
        post :create, construct_params(params.merge!(type: 'RELEASE'))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        response_body = parse_response(response.body)
        expect(response_body.dig('release', 'custom_fields', custom_field.field_display_name)).to eq('Test&amp;3')
      end

      it 'custom nested field values should be sanitized' do
        custom_field = create_custom_field('release', field_type: 'nested_field', workspace_id: @primary_ws.display_id)
        picklist_value = create_picklist_value(custom_field.id, 'Itil::CustomFormField', 3, 'Test&amp;1')
        sub_picklist_value = create_picklist_value(picklist_value.id, 'Itil::PicklistValue', 1, 'Test&amp;2')
        create_picklist_value(sub_picklist_value.id, 'Itil::PicklistValue', 1, 'Test&amp;3')
        picklist_field_value = picklist_value
        params = release_api_params.merge(custom_fields: { custom_field.field_display_name => 'Test&1'})
        custom_field.nested_fields.each do |nested_field|
          sub_picklist_value = picklist_field_value.sub_picklist_values.first
          params.dig(:custom_fields).merge!(nested_field.field_display_name => CGI.unescapeHTML(sub_picklist_value.value))
          picklist_field_value = sub_picklist_value
        end
        post :create, construct_params(params.merge!(type: 'RELEASE'))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        response_body = parse_response(response.body)
        expect(response_body.dig('release', 'custom_fields', custom_field.field_display_name)).to eq(picklist_value.value)
        custom_field.nested_fields.each do |nested_field|
          sub_picklist_value = picklist_value.sub_picklist_values.first
          expect(response_body.dig('release', 'custom_fields', nested_field.field_display_name)).to eq(sub_picklist_value.value)
          picklist_value = sub_picklist_value
        end
      end
    end

    context 'Release update' do
      it 'custom dropdown values should be sanitized' do
        custom_field = create_custom_field_dropdown('release', Faker::Lorem.word, ['Test&amp;3'], @primary_ws.display_id)
        release = create_release(release_api_params.merge({workspace_id: @primary_ws.display_id}))
        post :update, construct_params({ custom_fields: { custom_field.field_display_name => 'Test&3' }, id: release.reload.display_id, type: 'RELEASE'})
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_body = parse_response(response.body)
        expect(response_body.dig('release', 'custom_fields', custom_field.field_display_name)).to eq('Test&amp;3')
      end

      it 'custom nested field values should be sanitized' do
        custom_field = create_custom_field('release', field_type: 'nested_field', workspace_id: @primary_ws.display_id)
        picklist_value = create_picklist_value(custom_field.id, 'Itil::CustomFormField', 3, 'Test&amp;1')
        sub_picklist_value = create_picklist_value(picklist_value.id, 'Itil::PicklistValue', 1, 'Test&amp;2')
        create_picklist_value(sub_picklist_value.id, 'Itil::PicklistValue', 1, 'Test&amp;3')
        picklist_field_value = picklist_value
        release = create_release(release_api_params.merge({workspace_id: @primary_ws.display_id}))
        params = { custom_fields: { custom_field.field_display_name => 'Test&1'} }
        custom_field.nested_fields.each do |nested_field|
          sub_picklist_value = picklist_field_value.sub_picklist_values.first
          params.dig(:custom_fields).merge!(nested_field.field_display_name => CGI.unescapeHTML(sub_picklist_value.value))
          picklist_field_value = sub_picklist_value
        end
        post :update, construct_params(params.merge!(id: release.reload.display_id, type: 'RELEASE'))
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_body = parse_response(response.body)
        expect(response_body.dig('release', 'custom_fields', custom_field.field_display_name)).to eq(picklist_value.value)
        custom_field.nested_fields.each do |nested_field|
          sub_picklist_value = picklist_value.sub_picklist_values.first
          expect(response_body.dig('release', 'custom_fields', nested_field.field_display_name)).to eq(sub_picklist_value.value)
          picklist_value = sub_picklist_value
        end
      end
    end
  end

  def create_picklist_value(field_id, field_type, pos, value)
    picklist_value = FactoryBot.build(:itil_picklist_value, pickable_id: field_id, pickable_type: field_type, position: pos, value: value, account_id: @account.id)
    picklist_value.save
    picklist_value
  end
end
