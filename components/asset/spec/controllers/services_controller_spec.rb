# frozen_string_literal: true

require_relative('../spec_helper')

RSpec.describe Asset::ServicesController, type: :controller, v2_controller: true do
  routes { Asset::Engine.routes }

  include WorkspaceHelper
  include WorkspacesHelper
  include Cmdb::CmdbTestHelper
  include Asset::AssetsTestHelper
  include Asset::ServicesTestHelper
  include RolesHelper
  include ControllerTestHelper
  include TestCaseMethods

  before { setup }

  def setup
    super
    @account.reload
    @agent.make_current
  end

  before_all do
    User.first.make_current
    @account.features.display_alert_management.create
    @account.features.service_awareness.create
  end
  
  before do
    stub_private_api
  end

  let(:asset_type_id) { @account.ci_types.services.id }

  context 'when ESM is enabled' do

    let(:assets_array) { [create_config_item(workspace_id: @workspace.display_id, ci_type_id: Cmdb::CiType.services.id)] }
    let(:meta_hash) { { 'total_items' => 1, 'total_pages' => 1, 'current_page' => 1 } }

    before_all do

      @account.reload
      @workspace = create_workspaces({state: Workspace::WORKSPACE_STATE[:active], primary: false})
      ci_role = create_role({ privilege_list: [:view_ci] })
      ws_info = {
        workspace_info: [
          {workspace_id: @workspace.display_id, observer_of: [], member_of: [], roles:[{role_id: ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      @user = add_agent(@account, ws_info)
      @user.make_current
    end

  end

  context 'index' do

    it 'should throw 403 when user doesnt have required permission for services module' do
      assets_array = []
      2.times { assets_array << create_config_item({ ci_type_id: asset_type_id }) }
      ci_role = create_role({ privilege_list: [:view_tickets] })
      current_user = User.current
      user = add_agent(@account, {role_ids: [ci_role.id]})
      allow(user).to receive(:privilege?).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      login_as(user)
      get :index, controller_params
      expect(response).to have_http_status(:forbidden)
      login_as(current_user) if current_user.present?
    end

    it 'should fetch all services' do
      assets_array = []
      2.times { assets_array << create_config_item({ ci_type_id: asset_type_id }) }
      get :index, controller_params
      assert_response 200
      actual_response = parse_response(response.body)
      meta_hash = { 'total_items' => 2, 'total_pages' => 1, 'current_page' => 1 }
      expected_response = service_index_pattern(assets_array.reverse, meta_hash) # Default order type is desc.
      assert_equal expected_response, actual_response
    end

    it 'should fetch all services with type fields' do
      assets_array = []
      asset_type_id = @account.ci_types.services.id
      3.times { assets_array << create_config_item({ ci_type_id: asset_type_id }) }
      sideloads = ['type_fields']
      get :index, controller_params({order_by: 'id', order_type: 'asc', include: sideloads.join(',')})
      assert_response 200
      actual_response = parse_response(response.body)
      meta_hash = { 'total_items' => 3, 'total_pages' => 1, 'current_page' => 1 }
      expected_response = service_index_pattern(assets_array, meta_hash, true)
      assert_equal expected_response, actual_response
    end

    it 'should throw error for invalid sort input' do
      get :index, controller_params({order_by: 'invalid', order_type: 'aa'})
      assert_response 400
      expect(JSON.parse(response.body)['errors']).to match_json_expression([
        bad_request_error_pattern('order_by', :not_included, list: (Asset::ServiceConstants.sortable_base_fields + Asset::ServiceConstants.associated_order_by).join(',')),
        bad_request_error_pattern('order_type', :not_included, list: ApiConstants::ORDER_TYPE.map { |ord_typ| ord_typ.to_s }.uniq.join(','))
      ])
    end

    it 'should fetch services given the ids' do
      asset_ids = []
      assets_array = []
      2.times do
        asset = create_config_item({ ci_type_id: asset_type_id })
        asset_ids << asset.display_id
        assets_array << asset
      end
      get :index, controller_params(ids: asset_ids.join(','))
      assert_response 200
      actual_response = parse_response(response.body)
      meta_hash = { 'total_items' => 2, 'total_pages' => 1, 'current_page' => 1 }
      expected_response = service_index_pattern(assets_array.reverse, meta_hash) # Default order type is desc.
      assert_equal expected_response, actual_response
    end

    (Asset::ServiceConstants.sortable_base_fields + Asset::ServiceConstants.associated_order_by - %w(created_at updated_at health)).each do |order_by_field|
      ApiConstants::ORDER_TYPE.map { |ord_typ| ord_typ.to_s.downcase }.uniq.each do |order_by|
        describe "sorted by - #{order_by_field}_#{order_by}" do
          it "should sort services by #{order_by_field}_#{order_by}" do
            assets_array = []
            params_hash = { order_by: order_by_field, order_type: order_by }
            (1..2).each do |n|
              user = add_agent_to_account(@account, { first_name: "user_#{n}_#{Time.now.to_i}", active: true }).user
              group = create_group(@account, { name: "Group_#{n}_#{Time.now.to_i}" })
              group.agent_groups.create(user_id: user.id, group_id: group.id)
              assets_array << create_config_item({
                name: "Test_Asset_#{n}",
                ci_type_id: @account.ci_types.create(name: "services_#{n}_#{Time.now.to_i}", label: "services_#{n}_#{Time.now.to_i}", parent_ci_type: @account.ci_types.services.id, ancestry: @account.ci_types.services.id.to_s),
                group_id: group.id,
                impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN.values[n - 1],
                agent_id: user.id
              })
            end
            get :index, controller_params(params_hash)
            assert_response 200
            actual_response = parse_response(response.body)
            meta_hash = { 'total_items' => 2, 'total_pages' => 1, 'current_page' => 1 }
            assets_array.reverse! if order_by.eql?('desc')
            expected_response = service_index_pattern(assets_array, meta_hash)
            assert_equal expected_response, actual_response
          ensure
            assets_array.each do |asset|
              ci_type = asset.ci_type
              asset.destroy
              ci_type.destroy
            end
          end
        end
      end
    end

    (Asset::ServiceConstants.sortable_base_fields + Asset::ServiceConstants.associated_order_by - %w(created_at updated_at health)).each do |order_by_field|
      ApiConstants::ORDER_TYPE.map { |ord_typ| ord_typ.to_s.downcase }.uniq.each do |order_by|
        describe "sorted by - #{order_by_field}_#{order_by}" do
          it "should sort services by #{order_by_field}_#{order_by} by hitting search" do
            assets_array = []
            params_hash = { order_by: order_by_field, order_type: order_by }
            (1..2).each do |n|
              user = add_agent_to_account(@account, { first_name: "user_#{n}_#{Time.now.to_i}", active: true }).user
              group = create_group(@account, { name: "Group_#{n}_#{Time.now.to_i}" })
              group.agent_groups.create(user_id: user.id, group_id: group.id)
              assets_array << create_config_item({
                name: "Test_Asset_#{n}",
                ci_type_id: @account.ci_types.create(name: "services_#{n}_#{Time.now.to_i}", label: "services_#{n}_#{Time.now.to_i}", parent_ci_type: @account.ci_types.services.id, ancestry: @account.ci_types.services.id.to_s),
                group_id: group.id,
                impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN.values[n - 1],
                agent_id: user.id
              })
            end
            allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(Search::V2::PaginationWrapper.new(order_by.eql?('desc') ? assets_array.reverse : assets_array, { total_entries: 2, page: 1, per_page: 30 }))
            get :index, controller_params(params_hash)
            assert_response 200
            actual_response = parse_response(response.body)
            assets_array.reverse! if order_by.eql?('desc')
            expected_response = service_index_pattern(assets_array, { 'total_items' => 2, 'total_pages' => 1, 'current_page' => 1 })
            assert_equal expected_response, actual_response
          ensure
            assets_array.each do |asset|
              ci_type = asset.ci_type
              asset.destroy
              ci_type.destroy
            end
          end
        end
      end
    end

    ApiConstants::ORDER_TYPE.map { |ord_typ| ord_typ.to_s.downcase }.uniq.each do |order_by|
      describe "Health sort - #{order_by}" do
        it "should sort services on health #{order_by}" do
          assets_array = []
          (1..2).each do
            assets_array << create_config_item({ci_type_id: @account.ci_types.services.id})
          end
          assets_array.first.update({ 'from_health_updater' => true, 'level_field_attributes' => { "health_#{@account.ci_types.services.id}" => Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention] } })
          assets_array.reverse! if order_by.eql?('desc')
          allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(Search::V2::PaginationWrapper.new(assets_array, { total_entries: 2, page: 1, per_page: 30 }))
          get :index, controller_params({ order_by: Asset::ServiceConstants::HEALTH_FIELD, order_type: order_by })
          assert_response 200
          actual_response = parse_response(response.body)
          expected_response = service_index_pattern(assets_array, { 'total_items' => 2, 'total_pages' => 1, 'current_page' => 1 })
          assert_equal expected_response, actual_response
        end
      end
    end

    (Asset::ServiceConstants.sortable_base_fields + Asset::ServiceConstants.associated_order_by - %w(created_at updated_at health)).each do |order_by_field|
      ApiConstants::ORDER_TYPE.map { |ord_typ| ord_typ.to_s.downcase }.uniq.each do |order_by|
        describe "sorted by #{order_by_field}_#{order_by}" do
          it "should fetch services in #{order_by_field}_#{order_by}" do
            # with ERM enabled the call goes to search, if mocked response is not given fallback to db happens.
            assets_array = []
            params_hash = { order_by: order_by_field, order_type: order_by }
            (1..2).each do |n|
              user = add_agent_to_account(@account, { first_name: "user_#{n}_#{Time.now.to_i}", active: true }).user
              group = create_group(@account, { name: "Group_#{n}_#{Time.now.to_i}" })
              group.agent_groups.create(user_id: user.id, group_id: group.id)
              assets_array << create_config_item({
                name: "Test_Asset_#{n}",
                ci_type_id: @account.ci_types.create(name: "services_#{n}_#{Time.now.to_i}", label: "services_#{n}_#{Time.now.to_i}", parent_ci_type: @account.ci_types.services.id, ancestry: @account.ci_types.services.id.to_s),
                group_id: group.id,
                impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN.values[n - 1],
                agent_id: user.id
              })
            end
            get :index, controller_params(params_hash)
            assert_response 200
            actual_response = parse_response(response.body)
            meta_hash = { 'total_items' => 2, 'total_pages' => 1, 'current_page' => 1 }
            assets_array.reverse! if order_by.eql?('desc')
            expected_response = service_index_pattern(assets_array, meta_hash)
            assert_equal expected_response, actual_response
          ensure
            assets_array.each do |asset|
              ci_type = asset.ci_type
              asset.destroy
              ci_type.destroy
            end
          end
        end
      end
    end
  end
end
