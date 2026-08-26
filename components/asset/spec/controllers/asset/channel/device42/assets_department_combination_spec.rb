# frozen_string_literal: true

# Department + user combination scenarios for Device42 assets API (#create / #update).
# Split from assets_controller_spec.rb for faster, isolated runs.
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
      scope = Cmdb::ConfigItem.unscoped.where(account_id: @account.id)
      scope.destroy_all if scope.exists?
      request.headers['Authorization'] = "Token #{@token}"
    end

    context '#create' do
      context 'create asset with department_id in params' do
        context 'using service asset type without type_fields' do
          context 'with one department' do
            before(:each) do
              @department = create_department
            end

            it('should create asset with department') do
              asset_name = "d42_dept_spec_#{SecureRandom.hex(4)}"
              service_type_id = Cmdb::CiType.services.id
              post(:create, construct_params(name: asset_name, asset_type_id: service_type_id, department_id: @department.id))
              assert_response(201)
              asset = Cmdb::ConfigItem.find_by(name: asset_name)
              expect(asset).to_not(be_nil)
              expect(asset.department_id).to eq(@department.id)
            end
          end

          context 'with one department and single-department user' do
            before(:each) do
              @department = create_department
              @user = add_agent(Account.current, role_ids: [Account.current.roles.account_admin_role.id], active: 1)
              @user.department_users.create(department_id: @department.id)
            end

            it('should create asset with department and used by') do
              asset_name = "d42_dept_user_spec_#{SecureRandom.hex(4)}"
              service_type_id = Cmdb::CiType.services.id
              post(:create, construct_params(name: asset_name, asset_type_id: service_type_id, department_id: @department.id, user_id: @user.id))
              assert_response(201)
              asset = Cmdb::ConfigItem.find_by(name: asset_name)
              expect(asset).to_not(be_nil)
              expect(asset.department_id).to eq(@department.id)
              expect(asset.user_id).to eq(@user.id)
            end
          end
        end

        context 'hardware asset with type_fields' do
          before(:each) do
            @hardware_asset_type = Cmdb::CiType.hardware
            @product = create_itil_product(ci_type_id: @hardware_asset_type.id, status: 1)
          end

          context 'with one department and single-department user' do
            before(:each) do
              @department = create_department
              @user = add_agent(Account.current, role_ids: [Account.current.roles.account_admin_role.id], active: 1)
              @user.department_users.create(department_id: @department.id)
            end

            it('should create asset when department_id is null but user is mapped to one department') do
              asset_name = "#{Faker::Lorem.words(number: 1).join}"
              type_fields_hash = { "product_#{@hardware_asset_type.id}": @product.id, "asset_state_#{@hardware_asset_type.id}": 'In Use' }
              post(:create, construct_params(name: asset_name, asset_type_id: @hardware_asset_type.id, department_id: nil, user_id: @user.id, type_fields: type_fields_hash))
              assert_response(201)
              asset = Cmdb::ConfigItem.find_by(name: asset_name)
              expect(asset).to_not(be_nil)
              expect(asset.department_id).to eq(nil)
              expect(asset.user_id).to eq(@user.id)
            end

            it('should create asset with department when user mapping is not present') do
              asset_name = "#{Faker::Lorem.words(number: 1).join}"
              new_user = add_new_user(Account.current)
              type_fields_hash = { "product_#{@hardware_asset_type.id}": @product.id, "asset_state_#{@hardware_asset_type.id}": 'In Use' }
              post(:create, construct_params(name: asset_name, asset_type_id: @hardware_asset_type.id, department_id: @department.id, user_id: new_user.id, type_fields: type_fields_hash))
              assert_response(201)
              asset = Cmdb::ConfigItem.find_by(name: asset_name)
              expect(asset).to_not(be_nil)
              expect(asset.department_id).to eq(nil)
              expect(asset.user_id).to eq(new_user.id)
            end

            it('should not create asset with department when department_id is invalid') do
              asset_name = "#{Faker::Lorem.words(number: 1).join}"
              type_fields_hash = { "product_#{@hardware_asset_type.id}": @product.id, "asset_state_#{@hardware_asset_type.id}": 'In Use' }
              post(:create, construct_params(name: asset_name, asset_type_id: @hardware_asset_type.id, department_id: 99999999, user_id: @user.id, type_fields: type_fields_hash))
              assert_response(400)
              match_json([bad_request_error_pattern('department_id', '99999999', code: :invalid_value, prepend_msg: 'There is no department which corresponds to this ID: ')])
            end
          end

          context 'with user mapped to more than one department' do
            before(:each) do
              @department = create_department
              other_department = create_department
              @multi_dept_user = add_agent(Account.current, role_ids: [Account.current.roles.account_admin_role.id], active: 1)
              @multi_dept_user.department_users.create(department_id: other_department.id)
              @multi_dept_user.department_users.create(department_id: @department.id)
            end

            it('should create asset when department_id is null but user is mapped to more than one department') do
              asset_name = "#{Faker::Lorem.words(number: 1).join}"
              type_fields_hash = { "product_#{@hardware_asset_type.id}": @product.id, "asset_state_#{@hardware_asset_type.id}": 'In Use' }
              post(:create, construct_params(name: asset_name, asset_type_id: @hardware_asset_type.id, department_id: nil, user_id: @multi_dept_user.id, type_fields: type_fields_hash))
              assert_response(201)
              asset = Cmdb::ConfigItem.find_by(name: asset_name)
              expect(asset).to_not(be_nil)
              expect(asset.department_id).to eq(nil)
              expect(asset.user_id).to eq(@multi_dept_user.id)
            end
          end
        end
      end
    end

    context '#update' do
      context 'update department with department_id in params' do
        context 'department id only (no agents in setup)' do
          before(:each) do
            @old_department = create_department
            @new_department = create_department
          end

          it('should update asset department') do
            asset = create_config_item({ci_type_id: Cmdb::CiType.hardware.id, department_id: @old_department.id})
            put(:update, construct_params(id: asset.display_id, department_id: @new_department.id))
            assert_response(200)
            asset.reload
            expect(asset.department_id).to eq(@new_department.id)
          end
        end

        context 'with old and new department users' do
          before(:each) do
            @old_department = create_department
            @new_department = create_department
            @new_dept_user = add_agent(Account.current, role_ids: [Account.current.roles.account_admin_role.id], active: 1)
            @new_dept_user.department_users.create(department_id: @new_department.id)
            @old_dept_user = add_agent(Account.current, role_ids: [Account.current.roles.account_admin_role.id], active: 1)
            @old_dept_user.department_users.create(department_id: @old_department.id)
          end

          it('should update department when department_id and used by are present') do
            asset = create_config_item({ci_type_id: Cmdb::CiType.hardware.id, department_id: @old_department.id, user_id: @old_dept_user.id})
            put(:update, construct_params(id: asset.display_id, department_id: @new_department.id, user_id: @new_dept_user.id))
            assert_response(200)
            asset.reload
            expect(asset.department_id).to eq(@new_department.id)
            expect(asset.user_id).to eq(@new_dept_user.id)
          end

          it('should update department when department_id is null but user is mapped to one department') do
            asset = create_config_item({ci_type_id: Cmdb::CiType.hardware.id, user_id: @old_dept_user.id})
            put(:update, construct_params(id: asset.display_id, department_id: nil, user_id: @new_dept_user.id))
            assert_response(200)
            asset.reload
            expect(asset.department_id).to eq(nil)
            expect(asset.user_id).to eq(@new_dept_user.id)
          end

          it('should update department when department user mapping is not present') do
            asset = create_config_item({ci_type_id: Cmdb::CiType.hardware.id, user_id: @old_dept_user.id, department_id: @old_department.id})
            dept = create_department
            put(:update, construct_params(id: asset.display_id, department_id: dept.id, user_id: @new_dept_user.id))
            assert_response(200)
            asset.reload
            expect(asset.department_id).to eq(nil)
            expect(asset.user_id).to eq(@new_dept_user.id)
          end
        end
      end
    end
  end
end
