# frozen_string_literal: true
require_relative('../../spec_helper')
module Asset
  RSpec.describe AssetsController, type: :controller, v2_controller: true do
    routes { Asset::Engine.routes }
    include(ResponseFormatHelper)
    include(Asset::AssetsTestHelper)
    include(JsonPattern)
    include(ControllerTestHelper)

    before(:each) do
      setup
      login_as(@user)
      stub_public_api
    end

    before_all do
      common_setup
    end

    def common_setup
      User.first.make_current
      @primary_workspace = Workspace.primary_workspace.make_current
      @ci_role = create_role(privilege_list: (%w(view_ci manage_ci delete_ci)), scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'])
      ws_info = {
        workspace_info: [ { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: @ci_role.id, role_type: 2  }] } ]
      }
      @user ||= add_test_esm_agent(@account, ws_info)
    end

    after do
      Cmdb::ConfigItem.destroy_all
      Itil::Product.destroy_all
      Cmdb::NestedField.destroy_all
      Cmdb::Request.destroy_all
    end

    # ===================================================================
    # FEATURE FLAG TESTS - itam_list_api_enhancement
    # ===================================================================

    context 'when itam_list_api_enhancement feature flag is disabled' do
      before(:each) do
        allow(Account.current).to receive(:itam_list_api_enhancement?).and_return(false)
      end

      it 'should return bad request when asset_type_id is used without feature flag' do
        get(:index, controller_params(asset_type_id: 1))
        assert_response(400)
        match_json([bad_request_error_pattern('asset_type_id', :invalid_field)])
      end

      it 'should return bad request when asset_state is used without feature flag' do
        get(:index, controller_params(asset_state: 'In Use'))
        assert_response(400)
        match_json([bad_request_error_pattern('asset_state', :invalid_field)])
      end

      it 'should return bad request when location_id is used without feature flag' do
        get(:index, controller_params(location_id: 1))
        assert_response(400)
        match_json([bad_request_error_pattern('location_id', :invalid_field)])
      end

      it 'should return multiple errors when multiple filter params are used without feature flag' do
        get(:index, controller_params(asset_type_id: 1, asset_state: 'In Use', location_id: 1))
        assert_response(400)
        match_json([
          bad_request_error_pattern('asset_type_id', :invalid_field),
          bad_request_error_pattern('asset_state', :invalid_field),
          bad_request_error_pattern('location_id', :invalid_field)
        ])
      end
    end

    context 'when itam_list_api_enhancement feature flag is enabled' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:itam_list_api_enhancement?).and_return(true)
        # Create test data
        @hardware_type = Cmdb::CiType.hardware
        @asset_state_in_use = Account.current.ci_asset_states.find_by(name: 'In Use') || create_asset_state(name: 'In Use')
        @location = create_location
      end

      # ===================================================================
      # ASSET_TYPE_ID VALIDATION TESTS
      # ===================================================================

      describe 'asset_type_id parameter validation' do
        it 'should accept valid asset_type_id' do
          get(:index, controller_params(asset_type_id: @hardware_type.id))
          assert_response(200)
        end

        it 'should return error for invalid data type (string)' do
          get(:index, controller_params(asset_type_id: 'invalid'))
          assert_response(400)
          match_json([bad_request_error_pattern('asset_type_id', :datatype_mismatch, expected_data_type: 'Positive Integer', code: 'datatype_mismatch')])
        end

        it 'should return error for invalid data type (decimal)' do
          get(:index, controller_params(asset_type_id: 1.5))
          assert_response(400)
          match_json([bad_request_error_pattern('asset_type_id', :datatype_mismatch, expected_data_type: 'Positive Integer', code: 'datatype_mismatch')])
        end

        it 'should return error for negative integer' do
          get(:index, controller_params(asset_type_id: -1))
          assert_response(400)
          match_json([bad_request_error_pattern('asset_type_id', :datatype_mismatch, expected_data_type: 'Positive Integer', code: 'invalid_value')])
        end

        it 'should return error for zero' do
          get(:index, controller_params(asset_type_id: 0))
          assert_response(400)
          match_json([bad_request_error_pattern('asset_type_id', :datatype_mismatch, expected_data_type: 'Positive Integer', code: 'invalid_value')])
        end

        it 'should return error for blank value' do
          get(:index, controller_params(asset_type_id: ''))
          assert_response(400)
          match_json([bad_request_error_pattern('asset_type_id', :datatype_mismatch, expected_data_type: 'Positive Integer', code: 'datatype_mismatch')])
        end

        it 'should return error for nil value' do
          get(:index, controller_params(asset_type_id: nil))
          assert_response(400)
          match_json([bad_request_error_pattern('asset_type_id', :datatype_mismatch, expected_data_type: 'Positive Integer', code: 'datatype_mismatch')])
        end

        it 'should return error for non-existent asset_type_id' do
          get(:index, controller_params(asset_type_id: 999999))
          assert_response(400)
          match_json([bad_request_error_pattern('asset_type_id', :invalid_or_disabled_asset_type)])
        end

        it 'should return error for disabled asset type' do
          parent_ci_type = Cmdb::CiType.hardware
          disabled_ci_type = create_ci_type(parent_ci_type: parent_ci_type, ancestry: parent_ci_type.ancestry, ancestry_depth: parent_ci_type.ancestry_depth + 1)
          disabled_ci_type.update_column(:disabled, true)
          get(:index, controller_params(asset_type_id: disabled_ci_type.id))
          assert_response(400)
          match_json([bad_request_error_pattern('asset_type_id', :invalid_or_disabled_asset_type)])
        end
      end

      # ===================================================================
      # ASSET_STATE VALIDATION TESTS
      # ===================================================================

      describe 'asset_state parameter validation' do
        it 'should accept valid asset_state' do
          get(:index, controller_params(asset_state: @asset_state_in_use.name))
          assert_response(200)
        end

        it 'should return error for non-existent asset_state' do
          get(:index, controller_params(asset_state: 'NonExistentState'))
          assert_response(400)
          match_json([bad_request_error_pattern('asset_state', :invalid_asset_state, asset_state: 'NonExistentState')])
        end

        it 'should return error for deleted asset_state' do
          deleted_state = create_asset_state(name: 'DeletedState')
          deleted_state.deleted = true
          deleted_state.save(validate: false)
          get(:index, controller_params(asset_state: deleted_state.name))
          assert_response(400)
          match_json([bad_request_error_pattern('asset_state', :invalid_asset_state, asset_state: deleted_state.name)])
        end

        it 'should accept asset_state with special characters' do
          special_state = create_asset_state(name: 'In-Use_#1')
          get(:index, controller_params(asset_state: special_state.name))
          assert_response(200)
        end

        it 'should accept asset_state with whitespace' do
          spaced_state = create_asset_state(name: 'In Use With Spaces')
          get(:index, controller_params(asset_state: spaced_state.name))
          assert_response(200)
        end

        it 'should return error for nil value' do
          get(:index, controller_params(asset_state: nil))
          assert_response(400)
          errors = parse_response(response.body)['errors']
          expect(errors[0]['message']).to be_eql(I18n.t('errors.messages.invalid_asset_state', asset_state: nil))
        end
      end

      # ===================================================================
      # LOCATION_ID VALIDATION TESTS
      # ===================================================================

      describe 'location_id parameter validation' do
        it 'should accept valid location_id' do
          get(:index, controller_params(location_id: @location.id))
          assert_response(200)
        end

        it 'should accept nil location_id' do
          get(:index, controller_params(location_id: nil))
          assert_response(200)
        end

        it 'should return error for invalid data type (string)' do
          get(:index, controller_params(location_id: 'invalid'))
          assert_response(400)
          match_json([bad_request_error_pattern('location_id', :datatype_mismatch, expected_data_type: 'Integer', code: :datatype_mismatch)])
        end

        it 'should return error for invalid data type (decimal)' do
          get(:index, controller_params(location_id: 1.5))
          assert_response(400)
          match_json([bad_request_error_pattern('location_id', :datatype_mismatch, expected_data_type: 'Integer', code: :datatype_mismatch)])
        end

        it 'should return error for negative integer' do
          get(:index, controller_params(location_id: -1))
          assert_response(400)
          match_json([bad_request_error_pattern('location_id', :location, location: -1)])
        end

        it 'should return error for non-existent location_id' do
          get(:index, controller_params(location_id: 999999))
          assert_response(400)
          match_json([bad_request_error_pattern('location_id', :location, location: 999999)])
        end

        it 'should accept null string for location_id (treated as nil)' do
          get(:index, controller_params(location_id: 'null'))
          assert_response(200)
        end
      end

      # ===================================================================
      # PARAMETER COMBINATION TESTS
      # ===================================================================

      describe 'parameter combinations' do
        it 'should accept valid combination of all three parameters' do
          get(:index, controller_params(
            asset_type_id: @hardware_type.id,
            asset_state: @asset_state_in_use.name,
            location_id: @location.id
          ))
          assert_response(200)
        end

        it 'should return multiple errors for multiple invalid parameters' do
          get(:index, controller_params(
            asset_type_id: 'invalid',
            location_id: 'invalid'
          ))
          assert_response(400)
          errors = parse_response(response.body)['errors']
          expect(errors.length).to eq(2)
          expect(errors.map { |e| e['field'] }).to include('asset_type_id', 'location_id')
        end

        it 'should prioritize data type validation over existence validation' do
          get(:index, controller_params(asset_type_id: 'invalid'))
          assert_response(400)
          match_json([bad_request_error_pattern('asset_type_id', :datatype_mismatch, expected_data_type: 'Positive Integer', code: :invalid_value)])
        end
      end

      # ===================================================================
      # COMBINATION WITH QUERY/FILTER/SEARCH PARAMETERS
      # ===================================================================

      describe 'combinations with search, filter, and query parameters' do
        it 'should return error when using filter params with query parameter' do
          get(:index, controller_params( asset_type_id: @hardware_type.id, query: "name: 'test'"))
          assert_response(400)
          errors = parse_response(response.body)['errors']
          expect(errors[0]['message']).to be_eql(I18n.t('errors.messages.filter_search_not_allowed'))
        end

        it 'should return error when using filter params with filter parameter' do
          get(:index, controller_params(
            asset_state: @asset_state_in_use.name,
            filter: "name:'test'"
          ))
          assert_response(400)
          errors = parse_response(response.body)['errors']
          expect(errors[0]['message']).to be_eql(I18n.t('errors.messages.filter_search_not_allowed'))
        end

        it 'should return error when using search parameter with filter params' do
          get(:index, controller_params(
            asset_type_id: @hardware_type.id,
            search: '"name:\'laptop\'"'
          ))
          assert_response(400)
          match_json([bad_request_error_pattern('base', :filter_search_not_allowed)])
        end

        it 'should allow filter params without query/filter parameters' do
          get(:index, controller_params(
            asset_type_id: @hardware_type.id,
            asset_state: @asset_state_in_use.name,
            location_id: @location.id
          ))
          assert_response(200)
        end
      end

      # ===================================================================
      # INCLUDE PARAMETER TESTS
      # ===================================================================

      describe 'include parameter validation' do
        it 'should accept valid include parameter with filter params' do
          get(:index, controller_params(
            asset_type_id: @hardware_type.id,
            include: 'type_fields'
          ))
          assert_response(200)
        end

        it 'should return error for invalid include parameter' do
          get(:index, controller_params(
            asset_type_id: @hardware_type.id,
            include: 'invalid_include'
          ))
          assert_response(400)
          match_json([bad_request_error_pattern('include', :not_included, list: Asset::AssetConstants::SIDE_LOADING.join(', '))])
        end

        it 'should return error for partially invalid include parameter' do
          get(:index, controller_params(
            location_id: @location.id,
            include: 'type_fields,invalid_include'
          ))
          assert_response(400)
          match_json([bad_request_error_pattern('include', :not_included, list: Asset::AssetConstants::SIDE_LOADING.join(', '))])
        end
      end

      # ===================================================================
      # TRASHED PARAMETER TESTS
      # ===================================================================

      describe 'trashed parameter validation' do
        it 'should accept trashed=true with filter params' do
          get(:index, controller_params(
            asset_type_id: @hardware_type.id,
            trashed: true
          ))
          assert_response(200)
        end

        it 'should accept trashed=false with filter params' do
          get(:index, controller_params(
            asset_state: @asset_state_in_use.name,
            trashed: false
          ))
          assert_response(200)
        end

        it 'should accept trashed as string "true"' do
          get(:index, controller_params(
            location_id: @location.id,
            trashed: 'true'
          ))
          assert_response(200)
        end

        it 'should accept trashed as string "false"' do
          get(:index, controller_params(
            asset_type_id: @hardware_type.id,
            trashed: 'false'
          ))
          assert_response(200)
        end

        it 'should return error for invalid trashed parameter' do
          get(:index, controller_params(
            asset_state: @asset_state_in_use.name,
            trashed: 'invalid'
          ))
          assert_response(400)
          match_json([bad_request_error_pattern('trashed', :datatype_mismatch, expected_data_type: 'Boolean', code: :invalid_value)])
        end

        it 'should return error for numeric trashed parameter' do
          get(:index, controller_params(
            location_id: @location.id,
            trashed: 1
          ))
          assert_response(400)
          match_json([bad_request_error_pattern('trashed', :datatype_mismatch, expected_data_type: 'Boolean', code: :invalid_value)])
        end
      end

      # ===================================================================
      # EDGE CASE TESTS
      # ===================================================================

      describe 'edge cases and boundary conditions' do
        it 'should handle asset_state with leading/trailing whitespace' do
          state_with_whitespace = create_asset_state(name: '  SpacedState  ')
          get(:index, controller_params(asset_state: state_with_whitespace.name))
          assert_response(200)
        end

        it 'should handle Unicode characters in asset_state' do
          unicode_state = create_asset_state(name: 'État✓')
          get(:index, controller_params(asset_state: unicode_state.name))
          assert_response(200)
        end

        it 'should handle very large integer values for location_id' do
          get(:index, controller_params(location_id: 2147483647)) # Max 32-bit integer
          assert_response(400)
          match_json([bad_request_error_pattern('location_id', :location, location: 2147483647)])
        end
      end

      # ===================================================================
      # COMPLEX COMBINATION TESTS
      # ===================================================================

      describe 'complex parameter combinations' do
        it 'should handle all valid parameters together' do
          get(:index, controller_params(
            asset_type_id: @hardware_type.id,
            asset_state: @asset_state_in_use.name,
            location_id: @location.id,
            include: 'type_fields',
            trashed: false,
            page: 1,
            per_page: 10,
            order_by: 'name',
            order_type: 'asc',
            workspace_id: @primary_workspace.display_id
          ))
          assert_response(200)
        end

        it 'should return appropriate errors for mixed valid/invalid parameters' do
          get(:index, controller_params(
            asset_type_id: @hardware_type.id,
            location_id: @location.id,
            include: 'invalid_include',
            trashed: 'invalid_boolean'
          ))
          assert_response(400)
          errors = parse_response(response.body)['errors']
          expect(errors.length).to eq(2)
          error_fields = errors.map { |e| e['field'] }
          expect(error_fields).to include('include', 'trashed')
        end
      end

      # ===================================================================
      # POSITIVE SCENARIOS
      # ===================================================================

      describe 'success scenarios' do
        before(:each) do
          Cmdb::ConfigItem.destroy_all
        end

        it 'should return assets matching location filter' do
          test_location = create_location
          assets_array = []
          assets_array << create_config_item({location_id: test_location.id})
          assets_array << create_config_item()
          get(:index, controller_params(location_id: test_location.id))
          assert_response(200)
          actual_response = parse_response(response.body)
          expected_response = asset_index_pattern([assets_array.first])
          expect(actual_response).to(eq(expected_response))
          test_location.destroy
        end

        it 'should return assets matching nil location_id filter' do
          assets_array = []
          assets_array << create_config_item()
          test_location = create_location
          assets_array << create_config_item({location_id: test_location.id})
          get(:index, controller_params(location_id: nil))
          assert_response(200)
          actual_response = parse_response(response.body)
          expected_response = asset_index_pattern([assets_array.first])
          expect(actual_response).to(eq(expected_response))
          test_location.destroy
        end

        it 'should return assets matching string null for location_id filter' do
          assets_array = []
          assets_array << create_config_item()
          test_location = create_location
          assets_array << create_config_item({location_id: test_location.id})
          get(:index, controller_params(location_id: 'null'))
          assert_response(200)
          actual_response = parse_response(response.body)
          expected_response = asset_index_pattern([assets_array.first])
          expect(actual_response).to(eq(expected_response))
          test_location.destroy
        end

        it 'should return assets matching asset_state filter' do
          test_state = create_asset_state(name: 'TestState')
          assets_array = []
          assets_array << create_config_item_with_state(test_state)
          assets_array << create_config_item_with_state(@asset_state_in_use)
          assets_array << create_config_item()
          get(:index, controller_params(asset_state: test_state.name))
          assert_response(200)
          actual_response = parse_response(response.body)
          expected_response = asset_index_pattern([assets_array.first])
          expect(actual_response).to(eq(expected_response))
          test_state.destroy
        end

        it 'should return assets matching asset_type_id filter' do
          test_type = Cmdb::CiType.laptop
          assets_array = []
          assets_array << create_config_item({ ci_type_id: test_type.id })
          assets_array << create_config_item({ ci_type_id: @hardware_type.id })
          assets_array << create_config_item()
          get(:index, controller_params(asset_type_id: test_type.id))
          assert_response(200)
          actual_response = parse_response(response.body)
          expected_response = asset_index_pattern([assets_array.first])
          expect(actual_response).to(eq(expected_response))
        end

        it 'should return assets matching combination of location_id and asset_type_id filters' do
          test_location = create_location
          test_type = Cmdb::CiType.laptop
          assets_array = []
          assets_array << create_config_item({ location_id: test_location.id, ci_type_id: test_type.id })
          assets_array << create_config_item({ location_id: test_location.id, ci_type_id: @hardware_type.id })
          assets_array << create_config_item({ ci_type_id: test_type.id })
          assets_array << create_config_item()

          get(:index, controller_params(location_id: test_location.id, asset_type_id: test_type.id))
          assert_response(200)
          actual_response = parse_response(response.body)
          expected_response = asset_index_pattern([assets_array.first])
          expect(actual_response).to(eq(expected_response))
          test_location.destroy
        end

        it 'should return assets matching combination of asset_state and asset_type_id filters' do
          test_state = create_asset_state(name: 'ActiveState')
          test_type = Cmdb::CiType.laptop
          assets_array = []
          assets_array << create_config_item_with_state(test_state, test_type)
          assets_array << create_config_item_with_state(test_state, @hardware_type)
          assets_array << create_config_item_with_state(@asset_state_in_use, test_type)
          assets_array << create_config_item()
          get(:index, controller_params(asset_state: test_state.name, asset_type_id: test_type.id))
          assert_response(200)
          actual_response = parse_response(response.body)
          expected_response = asset_index_pattern([assets_array.first])
          expect(actual_response).to(eq(expected_response))
          test_state.destroy
        end

        it 'should return assets matching combination of location_id and asset_state filters' do
          test_location = create_location
          ci_type = Cmdb::CiType.laptop
          test_state = create_asset_state(name: 'LocationState')
          assets_array = []
          assets_array << create_config_item_with_state(test_state, ci_type, test_location)
          assets_array << create_config_item_with_state(@asset_state_in_use, ci_type, test_location)
          assets_array << create_config_item_with_state(test_state)
          assets_array << create_config_item()

          get(:index, controller_params(location_id: test_location.id, asset_state: test_state.name))
          assert_response(200)
          actual_response = parse_response(response.body)
          expected_response = asset_index_pattern([assets_array.first])
          expect(actual_response).to(eq(expected_response))
          test_location.destroy
        end

        it 'should return assets matching all three filter parameters combined' do
          test_location = create_location
          test_state = create_asset_state(name: 'CompleteState')
          test_type = Cmdb::CiType.laptop
          assets_array = []
          assets_array << create_config_item_with_state(test_state, test_type, test_location)
          assets_array << create_config_item_with_state(test_state, Cmdb::CiType.hardware, test_location)
          assets_array << create_config_item_with_state(test_state, test_type)
          assets_array << create_config_item({location_id: test_location.id, ci_type_id: test_type.id})
          assets_array << create_config_item()
          get(:index, controller_params(
          location_id: test_location.id,
          asset_state: test_state.name,
          asset_type_id: test_type.id
          ))
          assert_response(200)
          actual_response = parse_response(response.body)
          expected_response = asset_index_pattern([assets_array.first])
          expect(actual_response).to(eq(expected_response))
          test_location.destroy
          test_state.destroy
        end

        it 'should return empty result when no assets match filter criteria' do
          test_location = create_location
          non_matching_location = create_location
          create_config_item({location_id: non_matching_location.id})
          create_config_item()

          get(:index, controller_params(location_id: test_location.id))
          assert_response(200)
          actual_response = parse_response(response.body)
          expected_response = asset_index_pattern([])
          expect(actual_response).to(eq(expected_response))
          test_location.destroy
          non_matching_location.destroy
        end

        it 'should return multiple assets when multiple assets match filter criteria' do
          test_location = create_location
          assets_array = []

          # Create multiple matching assets
          assets_array << create_config_item({location_id: test_location.id, name: 'Asset1'})
          assets_array << create_config_item({location_id: test_location.id, name: 'Asset2'})
          assets_array << create_config_item({location_id: test_location.id, name: 'Asset3'})
          # Create non-matching asset
          create_config_item()

          get(:index, controller_params(location_id: test_location.id, order_by: 'name', order_type: 'asc'))
          assert_response(200)
          actual_response = parse_response(response.body)
          expected_response = asset_index_pattern(assets_array.sort_by(&:name))
          expect(actual_response).to(eq(expected_response))
          test_location.destroy
        end
      end
    end

    # ===================================================================
    # HELPER METHODS
    # ===================================================================

    private

    def create_asset_state(attributes = {})
      state_obj = Account.current.ci_asset_states.new({ name: attributes[:name] || Faker::Lorem.word })
      state_obj.state_id = Account.current.cached_asset_states.values.max + 1
      state_obj.save
      state_obj.reload
    end

    def create_location(attributes = {})
      Account.current.cmdb_locations.create!({
        name: Faker::Address.city
      }.merge(attributes))
    end

    def create_config_item_with_state(state, type = Cmdb::CiType.hardware, location = nil)
      asset = create_config_item({ ci_type_id: type.id, location_id: location&.id, asset_state: state.state_id})
      asset
    end
  end
end
