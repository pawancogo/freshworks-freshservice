# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Change::ChangeFiltersController, type: :controller, v2_controller: true do

  routes { Change::Engine.routes }

  include JsonPattern
  include ::ControllerTestHelper
  include Itil::ItilModuleHelper
  include Itil::FilterHelper
  include Itil::AdminHelper
  include ::Itil::ChangeHelper
  include Change::ChangesTestHelper
  include WorkspaceHelper
  include Change::Filter

  before { setup }

  it 'show filter with invalid filter id' do
    get(:show, controller_params(id: 12345))
    assert_response(404)
  end

  it 'show filter without filter visibility' do
    user1 = add_test_agent
    login_as(user1)
    filter = create_itil_filter(:change, visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] })
    user2 = add_test_agent
    login_as(user2)
    @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user2.single_access_token, 'X')
    get :show, controller_params(id: filter.id)
    assert_response(403)
  end

  it 'show filter with filter visibility' do
    filter = create_filter(query_hash: [])
    get :show, controller_params(id: filter.id)
    assert_response(200)
    match_json(filter_pattern(filter.reload))
  end

  it 'show filter with default filter id' do
    id = 'all'
    get :show, controller_params(id: id)
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    result = result[:change_filter]
    expect(result[:id]).to(eq(id))
    expect(result[:name]).to(eq('All Changes'))
    expect(result[:default]).to(eq(true))
    expect(result[:query_hash].first.values).to(eq(Itil::Filters::CustomChangeFilter.default_field_filters[id.to_sym].last.values.push('default')))
    expect(result[:order_by]).to(eq('created_at'))
    expect(result[:order_type]).to(eq('desc'))
  end

  it'change filter with dropdown choice' do
    change_dd_field = create_custom_field_dropdown('change', 'test_comma_dd', ['Chennai, Tamil Nadu', 'Indore, Madhya Pradesh', 'Bangalore, Karnataka'])
    params = get_filter_params
    params[:query_hash] = [
            { condition: change_dd_field.label, operator: 'is_in', type: 'custom_field', value: ['Chennai, Tamil Nadu']}
          ]
    filter = create_filter(ActionController::Parameters.new(params))
    get :show, controller_params(id: filter.id)
    assert_response(200)
    match_json(filter_pattern(filter.reload))
    change_dd_field.destroy
  end

  it 'change my filter method' do
    account = Account.current
    user = User.first
    key = MemcacheKeys.multi_key(:user_change_filters, account.id, user.id)
    MemcacheKeys.delete_from_cache(key)
    account.change_filters.my_filters(user, :change)
    account.ticket_filters.esm_user_ticket_filters(user)
  end

  context '# API verification' do
    def wrap_cname(params)
      { change_filter: params }
    end

    def get_advanced_query_hash
      {
        all: [
          { 'condition' => 'created_at', 'operator' => 'is_greater_than', 'type' => 'default', 'value' => 'six_months' }
        ],
        any: [
          { 'condition' => 'priority', 'operator' => 'is_in', 'type' => 'default', 'value' => %w(1 2) }
        ]
      }
    end

    def get_change_filter_params
      {
        name: "Sample Change Filter #{Time.zone.now}",
        query_hash: [
          { condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months' }
        ],
        order_by: 'created_at',
        order_type: ::Ticket::ApiTicketConstants::ORDER_TYPE.first,
        visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      }
    end

    before(:each) do
      setup
    end

    it_behaves_like 'module_filter_actions', module_name: 'change'

    context 'change_filters_v2' do
      before(:each) do
        stub_private_api
      end

      it('show advanced filter') do
        filter = create_itil_filter(:change, { advanced_data_hash: get_advanced_query_hash, visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] } })
        get(:show, controller_params(id: filter.id))
        assert_response(200)
      end

      it('list advanced filter') do
        @agent.make_current
        filter = create_itil_filter(:change, { advanced_data_hash: get_advanced_query_hash, visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] } })
        MemcacheKeys.delete_from_cache(MemcacheKeys.multi_key(:user_change_filters, Account.current.id, @agent.id))
        get(:index, controller_params)
        assert_response(200)
        resp = JSON.parse(response.body)
        resp_filter = resp['change_filters'].select { |f| f['id'] == filter.id }.first
        expect(resp_filter['advanced']).to(eq(true))
      end

      it('create advanced filter') do
        params = get_change_filter_params
        params.delete(:query_hash)
        params[:advanced_query_hash] = { all: [
          { condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months' }
        ]}
        post(:create, construct_params(params))
        assert_response(200)
      end

      it('create advanced filter with association filters') do
        params = get_change_filter_params
        params.delete(:query_hash)
        params[:advanced_query_hash] = { all: [
          { condition: 'requester_requester_group_ids', operator: 'is_in', type: 'default', value: [{ id: Account.current.requester_groups.sample.id }], evaluate_on: 'requester' },
          { condition: 'associated_assets', operator: 'is_in', type: 'default', value: [{ id: Account.current.config_items.sample.id }], evaluate_on: 'associated_assets' }
        ]}
        post(:create, construct_params(params))
        assert_response(200)
      end

      it('create advanced filter with lookup/multi fields') do
        params = get_change_filter_params
        params.delete(:query_hash)
        lf_field = create_change_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users] })
        mf_field = create_change_multi_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users] })
        mf_dd_field = create_change_multiselect_dropdown_field
        params[:advanced_query_hash] = { all: [
          { condition: lf_field.field_display_name, operator: 'is_in', type: 'custom_field', value: [{ 'id' => @agent.id.to_s }, { 'id' => '-1' }], datasource: 5 },
          { condition: mf_field.field_display_name, operator: 'is_in', type: 'custom_field', value: [{ 'id' => @agent.id.to_s }, { 'id' => '-1' }], datasource: 5 },
          { condition: mf_dd_field.field_display_name, operator: 'is_in', type: 'custom_field', value: [mf_dd_field.picklist_values.first.value, '-1'] }
        ]}
        post(:create, construct_params(params))
        assert_response(200)
      end

      it('create advanced filter with number/decimal fields') do
        params = get_change_filter_params
        params.delete(:query_hash)
        number_field = create_custom_field('change', { field_type: 'custom_number' })
        decimal_field = create_custom_field('change', { field_type: 'custom_decimal' })
        Account.current.clear_change_fields_from_cache
        params[:advanced_query_hash] = { all: [
          { condition: number_field.field_display_name, operator: 'is', type: 'custom_field', value: '123' },
          { condition: decimal_field.field_display_name, operator: 'is_not', type: 'custom_field', value: '456.78' }
        ]}
        post(:create, construct_params(params))
        assert_response(200)
      end

      it('create advanced filter with nested fields') do
        params = get_change_filter_params
        params.delete(:query_hash)
        params[:advanced_query_hash] = { all: [
          { condition: 'category', operator: 'is_in', type: 'default', value: ['Hardware'], nested_fields: [{ condition: 'sub_category', operator: 'is_in', type: 'default', value: ['Computer'] }, { condition: 'item_category', operator: 'is_in', type: 'default', value: ['Mac'] }]}
        ]}
        post(:create, construct_params(params))
        assert_response(200)
      end

      it('create advanced filter with ITAM nested fields when flag is enabled') do
        Account.current.enable_itam_powered_from_device42!
        params = get_change_filter_params
        params.delete(:query_hash)
        params[:advanced_query_hash] = {'all': [{'condition': 'associated_itam_category', 'operator': 'is', 'value': ['devices'], 'type': 'default', 'evaluate_on': 'associated_inventory',
          'nested_fields': [{'condition': 'associated_itam_devices', 'operator': 'is_in', 'value': [{'id': '2581', 'name': 'test device'}], 'type': 'default'}]}
        ]}
        post(:create, construct_params(params))
        assert_response(200)
        Account.current.clear_itam_powered_from_device42!
      end
    end

    # Change Specific create cases starts
    describe '#create' do
      context 'private' do
        before(:each) do
          stub_private_api
        end

        it 'should create change filter with custom lookup field' do
          begin
            lookup_field = create_change_lookup_field
            params = get_change_lookup_filter_params(lookup_field)
            post :create, construct_params(params)
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            result = JSON.parse(response.body).deep_symbolize_keys[:change_filter].to_s
            expect(result).to include(params[:name])
          ensure
            lookup_field.destroy
          end
        end

        it 'should create a filter with mw_id' do
          mw = create_change_window
          params = get_filter_params
          params[:query_hash] = [
            {'condition': 'change_window_id', 'operator': 'is_in', 'type': 'default', 'value': ["#{mw.id}"]}
          ]
          post :create, construct_params(params)
          result = JSON.parse(response.body).deep_symbolize_keys[:change_filter].to_s
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(result).to include(params[:name])
        end

        it 'should not create change filter with invalid custom lookup field query hash' do
          params = get_filter_params
          params[:query_hash] = [{ condition: 'field_name', operator: 'is_in', type: 'custom_field', value: ([{ id: 1, value: 'sample@freshservice.com' }]), datasource: 9999 }]
          post :create, construct_params(params)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        ensure
        end

        it 'should not create change filter with business object in query hash' do
          lookup_field = create_change_lookup_field
          params = get_change_lookup_filter_params(lookup_field)
          params[:query_hash][0][:datasource] = "bo_#{Time.zone.now.to_i}"
          post :create, construct_params(params)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          lookup_field.destroy
        end

        it 'meta values for change_filter should be blank with invalid datasource' do
          lookup_field = create_change_lookup_field
          params = get_change_lookup_filter_params(lookup_field)
          allow(LookupFields::ViewHandler).to receive(:get_datasource_value_with_ws).and_return([{id: 100, value: 'Dummy'}])
          post :create, construct_params(params)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(parsed_response['change_filter']['meta']["itil_change_additional_data.#{lookup_field.column_name}"]).to be_blank
        ensure
          lookup_field.destroy
        end
      end
    end
    # Change Specific create cases ends
  end

  private

  def module_type
    'change'
  end

  def default_filters_by_module
    Change::Filter::DEFAULT_VISIBLE_FILTERS
  end
end
