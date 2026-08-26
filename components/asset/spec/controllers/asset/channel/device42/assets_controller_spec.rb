# frozen_string_literal: true
require_relative('../../../../spec_helper')
module Asset
  RSpec.describe Asset::Channel::Device42::AssetsController, type: :controller, v2_controller: true do
    routes { Asset::Engine.routes }
    include(ResponseFormatHelper)
    include(JsonPattern)
    include(ControllerTestHelper)
    include(Asset::AssetsTestHelper)
    include AsyncApiJobsHelper
    include(WorkspaceTestHelper)

    PICKLIST_ERROR_REGEX_PATTERN = /Cannot add more than #{Cmdb::PicklistValue::CHOICE_COUNT_LIMIT} choices for field cd_instance_type_\d+ for account id \d+/
    before_all do
      secret = Psych.load_file(
        Rails.root.join('config/service_configs.yml')
      )[Rails.env]['service_configs']['device_42']
      body = {
        "iss": 'device_42',
        "iat": (Time.now.utc.to_f * 1000).to_i,
        "exp": ((Time.now.utc + 7.days).to_f * 1000).to_i,
        "aud": 'Freshservice'
      }
      @token = JWT.encode(body, secret)
    end

    before(:each) do
      setup
      Cmdb::ConfigItem.destroy_all
      request.headers['Authorization'] = "Token #{@token}"
    end

    def wrap_cname(params = {})
      { asset: params }
    end

    it('create with valid params without type fields') do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.services.id
      post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id))
      assert_response(201)
      asset = Cmdb::ConfigItem.find_by(name: asset_name)
      expect(asset).to_not(be_nil)
      asset.destroy
    end

    it('should show all assets in index including deleted') do
      assets_array = []
      3.times { (assets_array << create_config_item) }
      assets_array.first.update(deleted: true)
      get(:index, controller_params(order_by: 'id', order_type: 'asc'))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response['assets'].count).to be_eql(3)
    end

    it('should show all assets in index including deleted when workspace_id is supplied') do
      assets_array = []
      test_workspace = create_workspace(primary: false)
      3.times { ( assets_array << create_config_item(workspace_id: test_workspace.display_id) ) }
      assets_array.first.update(deleted: true)
      get(:index, controller_params(order_by: 'id', order_type: 'asc', workspace_id: test_workspace.display_id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response['assets'].count).to be_eql(3)
    end

    it('device42_id should be visible in index') do
      asset = create_config_item({ci_type_id: Cmdb::CiType.hardware.id, device42_id: '6B29FC40-CA47-1067-B31D-00DD010662DA'})
      get(:index, controller_params(order_by: 'id', order_type: 'asc'))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response['assets'].count).to be_eql(1)
      expect(actual_response['assets'].first['id']).to be_eql(asset.id)
      expect(actual_response['assets'].first['device42_id']).to be_eql(asset.device42_id)
    end

    context '#create' do
      it('create with device42_id') do
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.hardware.id
        product = create_itil_product(ci_type_id: asset_type_id, status: 1)
        type_fields_hash = { "product_#{asset_type_id}": product.id, "asset_state_#{asset_type_id}": 'In Use' }
        device42_id = '6B29FC40-CA47-1067-B31D-00DD010662DA'
        post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, device42_id: device42_id, type_fields: type_fields_hash))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(name: asset_name)
        expect(asset).to_not(be_nil)
        expect(asset.device42_id).to eq(device42_id)
        asset.destroy
      end

      it('create with device42_id for service type asset') do
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        device42_id = '6B29FC40-CA47-1067-B31D-00DD010662DA'
        post(:create, construct_params(name: asset_name, asset_type_id: Cmdb::CiType.services.id, device42_id: device42_id))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(name: asset_name)
        expect(asset).to_not(be_nil)
        expect(asset.device42_id).to eq(device42_id)
        asset.destroy
      end

      it('should not create when device42_id value is a number') do
        post(:create, construct_params(name: "#{Faker::Lorem.words(number: 1).join}", asset_type_id: Cmdb::CiType.services.id, device42_id: 354656))
        assert_response(400)
        expect(parsed_response['description']).to eq('Validation failed')
        expect(parsed_response['errors'].first).to eq({'field' => 'device42_id', 'message' => 'The value provided is of type Integer.It should be of type String', 'code' => 'datatype_mismatch'})
      end

      it('should create asset with valid user email') do
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.hardware.id
        product = create_itil_product(ci_type_id: asset_type_id, status: 1)
        type_fields_hash = { "product_#{asset_type_id}": product.id, "asset_state_#{asset_type_id}": 'In Use' }
        post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, type_fields: type_fields_hash, user_email: @agent.email))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(name: asset_name)
        expect(asset).to_not(be_nil)
        expect(asset.user_id).to be(@agent.id)
      end

      it('should create asset by ignoring invalid user email') do
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.hardware.id
        product = create_itil_product(ci_type_id: asset_type_id, status: 1)
        type_fields_hash = { "product_#{asset_type_id}": product.id, "asset_state_#{asset_type_id}": 'In Use' }
        post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, type_fields: type_fields_hash, user_email: 'dummy@freshservice.com'))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(name: asset_name)
        expect(asset).to_not(be_nil)
        expect(asset.user_id).to be(nil)
      end

      it('should create with source fields as device42') do
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        post(:create, construct_params(name: asset_name, asset_type_id: Cmdb::CiType.services.id))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(name: asset_name)
        expect(asset).to_not(be_nil)
        expect(asset.author_type).to eq(Cmdb::CmdbHelper::DEVICE_42_AUTHOR)
        expect(asset.last_updated_source).to eq(Cmdb::CmdbHelper::DEVICE_42_AUTHOR)
        expect(asset.sources.count).to eq(1)
        expect(asset.sources.first.value).to eq(Cmdb::CmdbHelper::AUTHORS_LABEL['Device 42'])
      end

      it('should create with source asset ids') do
        asset_name = Faker::Lorem.words(number: 1).join
        post(:create, construct_params(name: asset_name, asset_type_id: Cmdb::CiType.services.id, source_asset_ids: { intune_id: 'test'}))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(name: asset_name)
        expect(asset).to_not(be_nil)
        expect(asset.meta['source_asset_ids']).to be_eql({ 'intune_id' => 'test'})
      end

      it('should throw validation error if unknown source asset ids are given on create') do
        asset_name = Faker::Lorem.words(number: 1).join
        put(:create, construct_params(name: asset_name, asset_type_id: Cmdb::CiType.services.id, source_asset_ids: { intunex_id: 'test'}))
        assert_response(400)
        match_json([bad_request_error_pattern('intunex_id', :invalid_field)])
      end

      it('should throw validation error if source asset ids are given with invalid string on create') do
        asset_name = Faker::Lorem.words(number: 1).join
        put(:create, construct_params(name: asset_name, asset_type_id: Cmdb::CiType.services.id, source_asset_ids: { intune_id: 't' * 257}))
        assert_response(400)
        match_json([bad_request_error_pattern('intune_id', 'Value is too long')])
      end

      it('should skip mandatory validation on create') do
        set_field_as_mandatory(name: 'description')
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.hardware.id
        product = create_itil_product(ci_type_id: asset_type_id, status: 1)
        type_fields_hash = { "product_#{asset_type_id}": product.id, "asset_state_#{asset_type_id}": 'In Use' }
        post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, type_fields: type_fields_hash))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(name: asset_name)
        expect(asset).to_not(be_nil)
      end

      it('should skip uniqueness validation on create') do
        create_config_item(asset_tag: 'test')
        set_field_as_mandatory(name: 'asset_tag', is_unique: true)
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.hardware.id
        product = create_itil_product(ci_type_id: asset_type_id, status: 1)
        type_fields_hash = { "product_#{asset_type_id}": product.id, "asset_state_#{asset_type_id}": 'In Use' }
        post(:create, construct_params(name: asset_name, asset_tag: 'test', asset_type_id: asset_type_id, type_fields: type_fields_hash))
        assert_response(201)
        asset = Cmdb::ConfigItem.find_by(name: asset_name)
        expect(asset).to_not(be_nil)
        expect(asset.asset_tag).to eq('test')
      end

      context 'create asset with product in params' do
        before_all do
          @hardware_asset_type = Cmdb::CiType.hardware
          Cmdb::Discovery::Configuration.create(key: 'MacBookPro10,1', value: 'Apple MacBook Pro 15', entry_type: 1)
        end

        it('should create asset with product') do
          asset_name = "#{Faker::Lorem.words(number: 1).join}"
          product = create_itil_product(ci_type_id: @hardware_asset_type.id, status: 1)
          type_fields_hash = { 'product': {'name': product.name, 'manufacturer': 'test' }, "asset_state_#{@hardware_asset_type.id}": 'In Use' }
          post(:create, construct_params(name: asset_name, asset_type_id: @hardware_asset_type.id, type_fields: type_fields_hash))
          assert_response(201)
          asset = Cmdb::ConfigItem.find_by(name: asset_name)
          expect(asset).to_not(be_nil)
          expect(asset.product_id).to eq(product.id)
        end

        it('should create asset with product for consumable type asset') do
          asset_name = "#{Faker::Lorem.words(number: 1).join}"
          product_name = "#{Faker::Lorem.words(number: 1).join}"
          manufacturer_name = "#{Faker::Lorem.words(number: 1).join}"
          type_fields_hash = { 'product': {'name': product_name, 'manufacturer': manufacturer_name } }
          post(:create, construct_params(name: asset_name, asset_type_id: Cmdb::CiType.consumable.id, type_fields: type_fields_hash))
          assert_response(201)
          asset = Cmdb::ConfigItem.find_by(name: asset_name)
          product = Itil::Product.find_by(name: product_name)
          expect(asset).to_not(be_nil)
          expect(asset.product_id).to eq(product.id)
          expect(product.manufacturer).to eq(manufacturer_name)
        end

        it('should create a new product and associate with asset') do
          asset_name = "#{Faker::Lorem.words(number: 1).join}"
          product_name = "#{Faker::Lorem.words(number: 1).join}"
          manufacturer_name = "#{Faker::Lorem.words(number: 1).join}"
          type_fields_hash = { 'product': {'name': product_name, 'manufacturer': manufacturer_name }, "asset_state_#{@hardware_asset_type.id}": 'In Use' }
          post(:create, construct_params(name: asset_name, asset_type_id: @hardware_asset_type.id, type_fields: type_fields_hash))
          assert_response(201)
          asset = Cmdb::ConfigItem.find_by(name: asset_name)
          product = Itil::Product.find_by(name: product_name)
          expect(asset).to_not(be_nil)
          expect(asset.product_id).to eq(product.id)
          expect(product.manufacturer).to eq(manufacturer_name)
        end

        it('should create asset with product using mac model mapping') do
          asset_name = "#{Faker::Lorem.words(number: 1).join}"
          product_name = 'MacBookPro10,1'
          type_fields_hash = { 'product': {'name': product_name, 'manufacturer': 'Apple' }, "asset_state_#{@hardware_asset_type.id}": 'In Use' }
          post(:create, construct_params(name: asset_name, asset_type_id: @hardware_asset_type.id, type_fields: type_fields_hash))
          assert_response(201)
          asset = Cmdb::ConfigItem.find_by(name: asset_name)
          product = Itil::Product.find_by(name: Cmdb::Discovery::Configuration.get_mac_model_from_cache(product_name))
          expect(asset).to_not(be_nil)
          expect(asset.product_id).to eq(product.id)
        end

        it('should update the existing product name to the corresponding name from mac model mapping') do
          asset_name = "#{Faker::Lorem.words(number: 1).join}"
          product_name = 'MacBookPro10,1'
          mac_product = create_itil_product(name: product_name, ci_type_id: @hardware_asset_type.id, status: 1)
          type_fields_hash = { 'product': {'name': product_name, 'manufacturer': 'Apple' }, "asset_state_#{@hardware_asset_type.id}": 'In Use' }
          post(:create, construct_params(name: asset_name, asset_type_id: @hardware_asset_type.id, type_fields: type_fields_hash))
          assert_response(201)
          asset = Cmdb::ConfigItem.find_by(name: asset_name)
          expect(asset).to_not(be_nil)
          expect(asset.product_id).to eq(mac_product.id)
          expect(mac_product.reload.name).to eq(Cmdb::Discovery::Configuration.get_mac_model_from_cache(product_name))
        end

        it('should find the existing product using mac model mapping') do
          asset_name = "#{Faker::Lorem.words(number: 1).join}"
          product_name = 'MacBookPro10,1'
          mac_product = create_itil_product(name: Cmdb::Discovery::Configuration.get_mac_model_from_cache(product_name), ci_type_id: @hardware_asset_type.id, status: 1)
          type_fields_hash = { 'product': {'name': product_name, 'manufacturer': 'Apple' }, "asset_state_#{@hardware_asset_type.id}": 'In Use' }
          post(:create, construct_params(name: asset_name, asset_type_id: @hardware_asset_type.id, type_fields: type_fields_hash))
          assert_response(201)
          asset = Cmdb::ConfigItem.find_by(name: asset_name)
          expect(asset).to_not(be_nil)
          expect(asset.product_id).to eq(mac_product.id)
        end

        it('should raise validation when product and asset type does not match') do
          product_name = "#{Faker::Lorem.words(number: 1).join}"
          product = create_itil_product(name: product_name, ci_type_id: Cmdb::CiType.consumable.id, status: 1)
          type_fields_hash = { 'product': {'name': product_name, 'manufacturer': 'Apple' }, "asset_state_#{@hardware_asset_type.id}": 'In Use' }
          post(:create, construct_params(name: "#{Faker::Lorem.words(number: 1).join}", asset_type_id: @hardware_asset_type.id, type_fields: type_fields_hash))
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq({'field' => 'product', 'message' => "The product which corresponds to this ID: #{product.id} is not associated with the asset type with ID: #{@hardware_asset_type.id}", 'code' => 'invalid_value'})
        end
      end

      context 'asset state cases when no asset state is sent' do
        before(:each) do
          @asset_name = "#{Faker::Lorem.words(number: 1).join}"
          @asset_type_id = Cmdb::CiType.hardware.id
          product = create_itil_product(ci_type_id: @asset_type_id, status: 1)
          @type_fields_hash = { "product_#{@asset_type_id}": product.id }
        end

        it('should set asset state as In Use if user is sent') do
          post(:create, construct_params(name: @asset_name, asset_tag: 'test', asset_type_id: @asset_type_id, user_id: @agent.id, type_fields: @type_fields_hash))
          assert_response(201)
          asset = Cmdb::ConfigItem.find_by(name: @asset_name)
          expect(asset).to_not(be_nil)
          expect(asset.asset_state).to eq(Cmdb::CmdbHelper::IN_USE)
        end

        it('should set asset state as In Stock if user is not sent') do
          post(:create, construct_params(name: @asset_name, asset_tag: 'test', asset_type_id: @asset_type_id, type_fields: @type_fields_hash))
          assert_response(201)
          asset = Cmdb::ConfigItem.find_by(name: @asset_name)
          expect(asset).to_not(be_nil)
          expect(asset.asset_state).to eq(Cmdb::CmdbHelper::IN_STOCK)
        end

        it('should use asset state from payload if it is sent') do
          @type_fields_hash["asset_state_#{@asset_type_id}"] = 'In Transit'
          post(:create, construct_params(name: @asset_name, asset_tag: 'test', asset_type_id: @asset_type_id, type_fields: @type_fields_hash))
          assert_response(201)
          asset = Cmdb::ConfigItem.find_by(name: @asset_name)
          expect(asset).to_not(be_nil)
          expect(asset.asset_state).to eq(Cmdb::CmdbHelper::IN_TRANSIT)
        end

        it('should not do asset state processing if non hardware types are created') do
          post(:create, construct_params(name: @asset_name, asset_tag: 'test', asset_type_id: Cmdb::CiType.services.id))
          assert_response(201)
          asset = Cmdb::ConfigItem.find_by(name: @asset_name)
          expect(asset).to_not(be_nil)
          expect(asset.asset_state).to be_nil
        end
      end

      context 'VALIDATION_BYPASSED_STATIC_DROPDOWN_FIELDS cases' do

        before_all do
          Account.current.enable_advanced_cloud_hierarchy_migration!
          SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, new_cloud_hierarchy_fixtures)
        end

        after(:all) do
          Account.current.clear_advanced_cloud_hierarchy_migration!
        end

        before(:each) do
          @asset_name = "#{Faker::Lorem.words(number: 1).join}"
          @asset_type_id = Cmdb::CiType.hardware.id
          product = create_itil_product(ci_type_id: @asset_type_id, status: 1)
          @type_fields_hash = { "product_#{@asset_type_id}": product.id, "asset_state_#{@asset_type_id}": 'In Use' }
        end

        it('should use region/AZ from payload if it is sent') do
          @type_fields_hash["region_#{@asset_type_id}"] = 'us-west-2'
          @type_fields_hash["cd_availability_zone_#{@asset_type_id}"] = 'us-west-2b'
          post(:create, construct_params(name: @asset_name, asset_tag: 'test', asset_type_id: @asset_type_id, type_fields: @type_fields_hash))
          assert_response(201)
          asset = Cmdb::ConfigItem.find_by(name: @asset_name)
          expect(asset).to_not(be_nil)
          expect(asset.levelfield_values["region_#{@asset_type_id}"]).to eq('us-west-2')
          expect(asset.levelfield_values["cd_availability_zone_#{@asset_type_id}"]).to eq('us-west-2b')
        end

        it('should skip region/AZ from payload if it is not part of supported choices') do
          @type_fields_hash["region_#{@asset_type_id}"] = 'us-west-2test'
          @type_fields_hash["cd_availability_zone_#{@asset_type_id}"] = 'us-west-2btest'
          post(:create, construct_params(name: @asset_name, asset_tag: 'test', asset_type_id: @asset_type_id, type_fields: @type_fields_hash))
          assert_response(201)
          asset = Cmdb::ConfigItem.find_by(name: @asset_name)
          expect(asset).to_not(be_nil)
          expect(asset.levelfield_values["region_#{@asset_type_id}"]).to eq('us-west-2test')
          expect(asset.levelfield_values["cd_availability_zone_#{@asset_type_id}"]).to eq('us-west-2btest')
        end
      end
    end

    context '#update' do
      it('should update device42_id ') do
        device42_id = '6B29FC40-CA47-1067-B31D-00DD010662DA'
        asset = create_config_item({ci_type_id: Cmdb::CiType.services.id, device42_id: device42_id})
        expect(asset.reload.device42_id).to eq(device42_id)
        new_device42_id = 'EF63BCBA-1AC5-4590-AFFC-CE68A8A34030'
        put(:update, construct_params(id: asset.display_id, device42_id: new_device42_id))
        assert_response(200)
        expect(asset.reload.device42_id).to eq(new_device42_id)
      end

      it('should not update device42_id when its value is greater than max value') do
        asset = create_config_item({ci_type_id: Cmdb::CiType.hardware.id, device42_id: '1234'})
        expect(asset.reload.device42_id).to eq('1234')
        put(:update, construct_params(id: asset.display_id, device42_id: Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_STRING + 1)))
        expect(parsed_response['description']).to eq('Validation failed')
        expect(parsed_response['errors'].first).to eq({'field' => 'device42_id', 'message' => 'Has 256 characters, it can have maximum of 255 characters', 'code' => 'invalid_value'})
      end

      it('should not update device42_id when its value is already taken') do
        asset = create_config_item({ci_type_id: Cmdb::CiType.hardware.id, device42_id: '1234'})
        asset2 = create_config_item({ci_type_id: Cmdb::CiType.hardware.id })
        expect(asset.reload.device42_id).to eq('1234')
        put(:update, construct_params(id: asset2.display_id, device42_id: '1234'))
        expect(parsed_response['description']).to eq('Validation failed')
        expect(parsed_response['errors'].first).to eq({'field' => 'device42_id', 'message' => 'It should be a unique value', 'code' => 'duplicate_value'})
      end

      it('should update with valid user email') do
        new_agent = add_agent(@account, role_ids: [@account.roles.account_admin_role.id], active: 1)
        asset = create_config_item({ci_type_id: Cmdb::CiType.services.id, user_id: new_agent.id})
        expect(asset.reload.user_id).to eq(new_agent.id)
        put(:update, construct_params(id: asset.display_id, user_email: @agent.email))
        assert_response(200)
        expect(asset.reload.user_id).to eq(@agent.id)
      end

      it('should update asset by ignoring invalid user email') do
        asset = create_config_item({ci_type_id: Cmdb::CiType.services.id, user_id: @agent.id})
        expect(asset.reload.user_id).to eq(@agent.id)
        put(:update, construct_params(id: asset.display_id, user_email: 'dummy@freshservice.com'))
        assert_response(200)
        expect(asset.reload.user_id).to eq(@agent.id)
      end

      it('should update with source fields as device42') do
        asset = create_config_item({ci_type_id: Cmdb::CiType.services.id})
        expect(asset.author_type).to eq(Cmdb::CmdbHelper::USER_AUTHOR)
        expect(asset.last_updated_source).to eq(Cmdb::CmdbHelper::USER_AUTHOR)
        expect(asset.sources.map { |source| source['value'] }).not_to include(Cmdb::CmdbHelper::AUTHORS_LABEL['Device 42'])
        put(:update, construct_params(id: asset.display_id, name: 'New name'))
        expect(asset.reload.name).to eq('New name')
        expect(asset.last_updated_source).to eq(Cmdb::CmdbHelper::DEVICE_42_AUTHOR)
        expect(asset.sources.map { |source| source['value'] }).to include(Cmdb::CmdbHelper::AUTHORS_LABEL['Device 42'])
      end

      it('should restore asset during update if asset is deleted') do
        asset = create_config_item({ ci_type_id: Cmdb::CiType.services.id, deleted: true, disabled: true })
        put(:update, construct_params(id: asset.display_id, name: 'New name'))
        expect(asset.reload.name).to eq('New name')
        expect(asset.deleted).to eq(false)
        expect(asset.disabled).to eq(false)
      end

      it('should skip mandatory validation on update') do
        asset = create_config_item({ci_type_id: Cmdb::CiType.services.id})
        set_field_as_mandatory(name: 'description')
        put(:update, construct_params(id: asset.display_id, impact: 'high'))
        assert_response(200)
        asset = Cmdb::ConfigItem.find_by(name: asset.name)
        expect(asset.impact_name).to eql('high')
      end

      it('should skip uniqueness validation on update') do
        create_config_item({ci_type_id: Cmdb::CiType.services.id, asset_tag: 'test'})
        asset = create_config_item({ci_type_id: Cmdb::CiType.services.id})
        set_field_as_mandatory(name: 'asset_tag', is_unique: true)
        put(:update, construct_params(id: asset.display_id, description: 'New description', asset_tag: 'test'))
        assert_response(200)
        asset = Cmdb::ConfigItem.find_by(name: asset.name)
        expect(asset.description).to eql('New description')
        expect(asset.asset_tag).to eq('test')
      end

      it('should update source asset ids on update') do
        asset = create_config_item({ci_type_id: Cmdb::CiType.services.id})
        put(:update, construct_params(id: asset.display_id, impact: 'high', source_asset_ids: { intune_id: 'test'}))
        assert_response(200)
        asset = Cmdb::ConfigItem.find_by(name: asset.name)
        expect(asset.meta['source_asset_ids']).to be_eql({ 'intune_id' => 'test'})
      end

      it('should update source asset ids along with existing value on update') do
        asset = create_config_item({ci_type_id: Cmdb::CiType.services.id, meta: {health: 'test'}})
        put(:update, construct_params(id: asset.display_id, impact: 'high', source_asset_ids: { intune_id: 'test'}))
        assert_response(200)
        asset = Cmdb::ConfigItem.find_by(name: asset.name)
        expect(asset.meta['health']).to be_eql('test')
        expect(asset.meta['source_asset_ids']).to be_eql({ 'intune_id' => 'test'})
      end

      it('should throw validation error if unknown source asset ids are given on update') do
        asset = create_config_item({ci_type_id: Cmdb::CiType.services.id})
        put(:update, construct_params(id: asset.display_id, impact: 'high', source_asset_ids: { intunex_id: 'test'}))
        assert_response(400)
        match_json([bad_request_error_pattern('intunex_id', :invalid_field)])
      end

      it('should throw validation error if source asset ids are given with invalid string on update') do
        asset = create_config_item({ci_type_id: Cmdb::CiType.services.id})
        put(:update, construct_params(id: asset.display_id, impact: 'high', source_asset_ids: { intune_id: 'test' * 255 }))
        assert_response(400)
        match_json([bad_request_error_pattern('intune_id', 'Value is too long')])
      end

      it 'should not change the author_type while updating the asset type' do
        asset = create_config_item({ci_type_id: @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:aws_vm]).id})
        asset.author_type = Cmdb::CmdbHelper::AWS_DISCOVERY_AUTHOR
        asset.save(validate: false)
        asset.source_mappings.create(source_id: Cmdb::ConfigItemSource.find_by(value: 'AWS Discovery').choice_id)
        asset.source_mappings.create(source_id: Cmdb::ConfigItemSource.find_by(value: 'Discovery Probe').choice_id)
        put(:update, construct_params(id: asset.display_id, asset_type_id: Cmdb::CiType.computer.id, type_fields: { "product_#{Cmdb::CiType.hardware.id}": Itil::Product.first.id, "asset_state_#{Cmdb::CiType.hardware.id}": 'In Use' }))
        expect(asset.reload.ci_type_id).to be_eql(Cmdb::CiType.computer.id)
        expect(asset.author_type).to be_eql(Cmdb::CmdbHelper::AWS_DISCOVERY_AUTHOR)
      end

      context 'update asset with product in params' do
        before_all do
          @hardware_asset_type = Cmdb::CiType.hardware
          @product = create_itil_product(ci_type_id: @hardware_asset_type.id, status: 1)
          Cmdb::Discovery::Configuration.create(key: 'MacBookPro10,1', value: 'Apple MacBook Pro 15', entry_type: 1)
        end

        it('should update asset with product') do
          asset = create_config_item({ci_type_id: Cmdb::CiType.hardware.id, product_id: @product.id})
          new_product = create_itil_product(ci_type_id: @hardware_asset_type.id, status: 1)
          put(:update, construct_params(id: asset.display_id, type_fields: { 'product': {'name': new_product.name, 'manufacturer': 'test' } } ))
          assert_response(200)
          asset.reload
          expect(asset.product_id).to eq(new_product.id)
        end

        it('should update asset with product for consumable type asset') do
          asset = create_config_item({ci_type_id: Cmdb::CiType.consumable.id, product_id: @product.id})
          product_name = "#{Faker::Lorem.words(number: 1).join}"
          manufacturer_name = "#{Faker::Lorem.words(number: 1).join}"
          put(:update, construct_params(id: asset.display_id, type_fields: { 'product': {'name': product_name, 'manufacturer': manufacturer_name } } ))
          assert_response(200)
          asset.reload
          product = Itil::Product.find_by(name: product_name)
          expect(asset.product_id).to eq(product.id)
          expect(product.manufacturer).to eq(manufacturer_name)
        end

        it('should create a new product and associate with asset') do
          asset = create_config_item({ci_type_id: Cmdb::CiType.hardware.id, product_id: @product.id})
          product_name = "#{Faker::Lorem.words(number: 1).join}"
          manufacturer_name = "#{Faker::Lorem.words(number: 1).join}"
          put(:update, construct_params(id: asset.display_id, type_fields: { 'product': {'name': product_name, 'manufacturer': manufacturer_name } } ))
          assert_response(200)
          asset.reload
          product = Itil::Product.find_by(name: product_name)
          expect(asset.product_id).to eq(product.id)
          expect(product.manufacturer).to eq(manufacturer_name)
        end

        it('should update asset with product using mac model mapping') do
          asset = create_config_item({ci_type_id: Cmdb::CiType.hardware.id, product_id: @product.id})
          product_name = 'MacBookPro10,1'
          put(:update, construct_params(id: asset.display_id, type_fields: { 'product': {'name': product_name, 'manufacturer': 'Apple' } } ))
          assert_response(200)
          asset.reload
          product = Itil::Product.find_by(name: Cmdb::Discovery::Configuration.get_mac_model_from_cache(product_name))
          expect(asset.product_id).to eq(product.id)
          expect(product.manufacturer).to eq('Apple')
        end

        it('should update the existing product name to the corresponding name from mac model mapping') do
          product_name = 'MacBookPro10,1'
          mac_product = create_itil_product(name: product_name, ci_type_id: @hardware_asset_type.id, status: 1)
          asset = create_config_item({ci_type_id: Cmdb::CiType.hardware.id, product_id: mac_product.id})
          put(:update, construct_params(id: asset.display_id, type_fields: { 'product': {'name': product_name, 'manufacturer': 'Apple' } } ))
          assert_response(200)
          asset.reload
          expect(asset.product_id).to eq(mac_product.id)
          expect(mac_product.reload.name).to eq(Cmdb::Discovery::Configuration.get_mac_model_from_cache(product_name))
        end

        it('should find the existing product using mac model mapping') do
          product_name = 'MacBookPro10,1'
          mac_product = create_itil_product(name: Cmdb::Discovery::Configuration.get_mac_model_from_cache(product_name), ci_type_id: @hardware_asset_type.id, status: 1)
          asset = create_config_item({ci_type_id: Cmdb::CiType.hardware.id, product_id: @product.id})
          put(:update, construct_params(id: asset.display_id, type_fields: { 'product': {'name': product_name, 'manufacturer': 'Apple' } } ))
          assert_response(200)
          asset.reload
          expect(asset.product_id).to eq(mac_product.id)
        end

        it('should raise validation when product and asset type does not match') do
          product = create_itil_product(ci_type_id: Cmdb::CiType.consumable.id, status: 1)
          asset = create_config_item({ci_type_id: Cmdb::CiType.hardware.id, product_id: @product.id})
          put(:update, construct_params(id: asset.display_id, type_fields: { 'product': {'name': product.name, 'manufacturer': 'test' } } ))
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq({'field' => 'product', 'message' => "The product which corresponds to this ID: #{product.id} is not associated with the asset type with ID: #{asset.ci_type_id}", 'code' => 'invalid_value'})
        end
      end
    end

    describe('bulk-destroy') do

      it 'should render bad request error for bulk destroy with invalid params' do
        delete(:bulk_destroy, controller_params)
        assert_response(400)
        match_json([bad_request_error_pattern('ids', :missing_field)])
      end

      it 'should render bad request error for bulk destroy with greater than max limit' do
        delete(:bulk_destroy, controller_params(ids: (1..101).map { |i| i }.join(',')))
        assert_response(400)
        expect(request_error_pattern(:max_assets, 400).to_json).to(eq(response.body))
      end

      it 'should render success and return job details' do
        @items = []
        2.times do |i|
          @items << create_config_item({ ci_type_id: Cmdb::CiType.hardware.id, created_at: Time.zone.now - i.days})
        end
        request_id = SecureRandom.uuid
        allow_any_instance_of(ActionController::TestRequest).to(receive(:uuid).and_return(request_id))
        allow(CloudAdapter::Storage).to receive(:store)
        delete(:bulk_destroy, controller_params(ids: @items.map(&:id).join(',')))
        assert_response(202)
        actual_response = parse_response(response.body)
        job_details = job_details_from_redis(Account.current.id, request_id)
        expect(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['QUEUED'].to_s).to(eq(job_details['status_id']))
        expect(actual_response['job_id']).to(eq(request_id))
        expect(actual_response['href']).to(match("/api/channel/device42/jobs/#{request_id}"))
      end
    end

    context 'dynamic dropdown choices' do

      it 'should save dropdown values dynamically if choice does not exist' do
        Erm::Migrate::ItamDynamicDropdown.migrate
        @account.enable_itam_dynamic_dropdown!
        vm_type = @account.ci_types.where('ref_id = ?', Cmdb::CmdbConstants::CI_TYPES[:virtual_machine]).first
        instance_type_field = vm_type.ci_type_fields.where('name = ?', "cd_instance_type_#{vm_type.id}").first
        asset_name = Faker::Lorem.characters(number: 30)
        expected_choice = Faker::Lorem.characters(number: 30)
        Sidekiq::Testing.inline! { create_config_item({ ci_type_id: vm_type.id, name: asset_name, from_cloud_discovery: true, level_field_attributes: { instance_type_field.name => expected_choice } }) }
        actual_values = @account.config_items.last.ci_type.ci_type_fields.where("name like '%instance_type%'").first.picklist_values.map(&:value)
        expect(actual_values).to include(expected_choice)
      end

      it 'should throw column constraint violation exception if dynamic dropdown value exceeds column length constraint' do
        @account.enable_advanced_cloud_hierarchy_migration!
        Erm::Migrate::ItamDynamicDropdown.migrate
        @account.enable_itam_dynamic_dropdown!
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        instance_type_value = Faker::Lorem.characters(number: 260)
        error_field = "cd_instance_type_#{Cmdb::CiType.computer.id}"
        post(:create, construct_params(name: asset_name, asset_type_id: Cmdb::CiType.compute_aws_vm.id, type_fields: { error_field => instance_type_value }))
        match_json([bad_request_error_pattern(error_field, :too_long_too_short, current_count: instance_type_value.length, element_type: 'characters', min_count: 0, max_count: ApiConstants::MAX_LENGTH_STRING)])
        assert_response(400)
      end

      it 'should not create a new choice dynamically if choice already exists' do
        Erm::Migrate::ItamDynamicDropdown.migrate
        @account.enable_itam_dynamic_dropdown!
        computer_type = Cmdb::CiType.computer
        state_field = computer_type.ci_type_fields.where('name = ?', "state_#{computer_type.id}").first
        asset_name = Faker::Lorem.characters(number: 30)
        expected_choice = Faker::Lorem.characters(number: 30)
        state_field.picklist_values.new(value: expected_choice).save!
        Sidekiq::Testing.inline! { create_config_item({ ci_type_id: computer_type.id, name: asset_name, from_cloud_discovery: true, level_field_attributes: { state_field.name => expected_choice } }) }
        actual_values = @account.config_items.last.ci_type.ci_type_fields.where("name like '%state%'").first.picklist_values.map(&:value)
        expect(actual_values).to include(expected_choice)
      end
    end

    context 'picklist validations' do
      before do
        @account.enable_advanced_cloud_hierarchy_migration!
        Erm::Migrate::ItamDynamicDropdown.migrate
        @account.enable_itam_dynamic_dropdown!
        allow_any_instance_of(Cmdb::PicklistValue).to receive(:limit_reached?).and_return(true)
        allow(Rails.logger).to receive(:error)
      end

      it 'should return an error if picklist choice limit is reached' do
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        instance_type_value = Faker::Lorem.characters(number: 100)
        asset_type_id = Cmdb::CiType.compute_aws_vm.id
        computer_type_id = Cmdb::CiType.computer.id
        type_fields_hash = { "cd_instance_type_#{computer_type_id}": instance_type_value }
        post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, type_fields: type_fields_hash))
        expect(Rails.logger).to have_received(:error).with(PICKLIST_ERROR_REGEX_PATTERN)
      end

      it 'should trim picklist choice value' do
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        leading_spaces = ' ' * rand(1..5) # Random 1 to 5 spaces
        instance_type_value = Faker::Lorem.characters(number: 100)
        instance_type_value_with_space = leading_spaces + instance_type_value
        asset_type_id = Cmdb::CiType.compute_aws_vm.id
        computer_type_id = Cmdb::CiType.computer.id
        type_fields_hash = { "cd_instance_type_#{computer_type_id}": instance_type_value_with_space }
        post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, type_fields: type_fields_hash))
        picklist_value = Cmdb::PicklistValue.last
        expect(picklist_value.value).to eq(instance_type_value)
      end

      it 'should not modify picklist choice value if value is nil' do
        asset_name = "#{Faker::Lorem.words(number: 1).join}"
        asset_type_id = Cmdb::CiType.compute_aws_vm.id
        computer_type_id = Cmdb::CiType.computer.id
        type_fields_hash = { "cd_instance_type_#{computer_type_id}": nil}
        pickable_id = Cmdb::CiTypeField.find_by(name: "cd_instance_type_#{computer_type_id}")
        post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, type_fields: type_fields_hash))
        picklist_values = Cmdb::PicklistValue.where(pickable_id: pickable_id)
        assert_response(400)
        expect(picklist_values.map(&:value)).not_to include(nil)
      end

      it 'should not enqueue the sidekiq job for picklist choice position assignment if redis lock is already acquired' do
        computer_type = Cmdb::CiType.computer
        state_field = computer_type.ci_type_fields.where('name = ?', "state_#{computer_type.id}").first
        picklist_position_redis_key = Itil::RedisKeys::CMDB_PICKLIST_POSITION_LOCK % { account_id: @account.id, dd_field_id: state_field.id }
        allow(BaseRedis).to receive(:set_with_nx).with(picklist_position_redis_key, true, 35).and_return(false)
        allow(SidekiqWorker).to receive(:enqueue_in)
        asset_name = Faker::Lorem.characters(number: 30)
        expected_choice = Faker::Lorem.characters(number: 30)
        Sidekiq::Testing.inline! { create_config_item({ ci_type_id: computer_type.id, name: asset_name, from_cloud_discovery: true, level_field_attributes: { state_field.name => expected_choice } }) }
        expect(SidekiqWorker).not_to have_received(:enqueue_in).with(30.seconds, Asset::PicklistPositionWorker, { account_id: @account.id, dd_field_name: state_field.name })
      end
    end

    context 'enble ancestory' do
      before(:each) do
        @hardware_type = @account.ci_types.hardware
        @computer_type = @account.ci_types.computer
        @laptop_type = @account.ci_types.laptop
        @request.env['HTTP_ACCEPT'] = 'application/json'
      end

      it 'enables a disabled CI type upon create request' do
        ci_type = @hardware_type
        ci_type.update(disabled: true)
        expect(ci_type.reload.disabled?).to be true
        product = create_itil_product(ci_type_id: ci_type.id, status: 1)
        fields_hash = {
          "product_#{ci_type.id}" => product.id,
          "asset_state_#{ci_type.id}" => 'In Use'
        }
        post :create, params: {
          asset: {
            name: 'Test Asset',
            ci_type_id: ci_type.id,
            level_field_attributes: fields_hash
          }
        }
        expect(ci_type.reload.disabled?).to be false
      end

      it 'does nothing when CI type is already enabled' do
        ci_type = @hardware_type
        expect(ci_type.reload.disabled?).to be false
        product = create_itil_product(ci_type_id: ci_type.id, status: 1)
        fields_hash = {
          "product_#{ci_type.id}" => product.id,
          "asset_state_#{ci_type.id}" => 'In Use'
        }
        post :create, params: {
          asset: {
            name: 'Test Asset',
            ci_type_id: ci_type.id,
            level_field_attributes: fields_hash
          }
        }
        expect(ci_type.reload.disabled?).to be false
      end

      it 'should handle invalid ci_type_id during update action' do
        asset = create_config_item(ci_type_id: @hardware_type.id)
        put :update, params: {
          id: asset.display_id,
          asset: {
            ci_type_id: 99999
          }
        }
        expect(response).to have_http_status(:bad_request)
      end

      it 'enables all disabled CI types during update action' do
        parent_ci_type = @hardware_type
        parent_ci_type.update(disabled: true)
        child_ci_type = @computer_type
        child_ci_type.update(disabled: true)
        enabled_ci_type = @laptop_type
        enabled_ci_type.update(disabled: false)
        asset = create_config_item(ci_type_id: enabled_ci_type.id)
        expect(parent_ci_type.reload.disabled?).to be true
        expect(child_ci_type.reload.disabled?).to be true
        expect(enabled_ci_type.reload.disabled?).to be false
        allow_any_instance_of(Cmdb::CiType).to receive(:enable_ancestors).and_call_original
        put :update, params: {
          id: asset.display_id,
          asset: {
            ci_type_id: child_ci_type.id
          }
        }
        expect(response).to have_http_status(:ok)
        expect(child_ci_type.reload.disabled?).to be false
        expect(parent_ci_type.reload.disabled?).to be false
      end
    end
  end
end
