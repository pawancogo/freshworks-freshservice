# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe UserFieldGroupsController, type: :controller, v2_controller: true do
  include RolesHelper
  include ControllerTestHelper

  before { setup }

  before_all do
    @account = @account.make_current
    create_admin_roles(8)

    @view_access_role_ids = [@admin_roles[0].id, @admin_roles[4].id]
    @edit_access_role_ids = [@admin_roles[2].id, @admin_roles[3].id]

    @user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [@admin_roles[0].id, @admin_roles[1].id], edit_access_role_ids: [@admin_roles[2].id, @admin_roles[3].id])
    @user_field_group2 = UserFieldGroup.create!(label: 'test fg 2', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [@admin_roles[4].id, @admin_roles[5].id], edit_access_role_ids: [@admin_roles[6].id, @admin_roles[7].id])
  end

  def wrap_cname(params)
    { user_field_group: params }
  end

  describe 'GET #index' do
    it 'should get all field groups' do
      get(:index, params: controller_params[:params])

      assert_response 200
      user_field_groups_response = JSON.parse(response.body)['user_field_groups']
      expect(user_field_groups_response.size).to eq(4) # 2 default field groups + 2 created in before_all
      field_group1 = user_field_groups_response.find { |fg| fg['label'] == 'test fg 1' }
      expect(field_group1['label']).to eq('test fg 1')
      expect(field_group1['name']).to eq('fg_test_fg_1')
      expect(field_group1['default']).to eq(false)
      expect(field_group1['visibility']).to eq(2)
      expect(field_group1['view_access_role_ids']).to contain_exactly(@admin_roles[0].id, @admin_roles[1].id)
      expect(field_group1['edit_access_role_ids']).to contain_exactly(@admin_roles[2].id, @admin_roles[3].id)
      field_group2 = user_field_groups_response.find { |fg| fg['label'] == 'test fg 2' }
      expect(field_group2['label']).to eq('test fg 2')
      expect(field_group2['name']).to eq('fg_test_fg_2')
      expect(field_group2['default']).to eq(false)
      expect(field_group2['visibility']).to eq(2)
      expect(field_group2['view_access_role_ids']).to contain_exactly(@admin_roles[4].id, @admin_roles[5].id)
      expect(field_group2['edit_access_role_ids']).to contain_exactly(@admin_roles[6].id, @admin_roles[7].id)
    end
  end

  describe 'GET #show' do
    it 'should get field group for the given id' do
      get(:show, params: construct_params(id: @user_field_group1.id)[:params])

      assert_response 200
      user_field_groups_response = JSON.parse(response.body)['user_field_group']
      expect(user_field_groups_response['label']).to eq('test fg 1')
      expect(user_field_groups_response['default']).to eq(false)
      expect(user_field_groups_response['visibility']).to eq(2)
      expect(user_field_groups_response['view_access_role_ids']).to contain_exactly(@admin_roles[0].id, @admin_roles[1].id)
      expect(user_field_groups_response['edit_access_role_ids']).to contain_exactly(@admin_roles[2].id, @admin_roles[3].id)
    end
  end

  describe 'POST #create' do
    it 'should create field group' do
      params = {
        label: 'Test 1',
        visibility: UserFieldGroup::visibilities[:specific_admins],
        view_access_role_ids: @view_access_role_ids,
        edit_access_role_ids: @edit_access_role_ids,
      }
      post(:create, params: construct_params(params)[:params])

      assert_response 201
      user_field_groups_response = JSON.parse(response.body)['user_field_group']
      expect(user_field_groups_response['label']).to eq('Test 1')
      expect(user_field_groups_response['default']).to eq(false)
      expect(user_field_groups_response['visibility']).to eq(UserFieldGroup::visibilities[:specific_admins])
      expect(user_field_groups_response['view_access_role_ids']).to contain_exactly(*@view_access_role_ids)
      expect(user_field_groups_response['edit_access_role_ids']).to contain_exactly(*@edit_access_role_ids)
      # verify default attributes got set which are not sent in response
      user_field_group = UserFieldGroup.find(user_field_groups_response['id'])
      expect(user_field_group.name).to eq('fg_test_1')
      expect(user_field_group.api_name).to eq('test_1')
      expect(user_field_group.form_id).to eq(Account.current.contact_form.id)
    end

    it 'should update roles privilege' do
      params = {
        label: 'Test 1',
        visibility: UserFieldGroup::visibilities[:specific_admins],
        view_access_role_ids: @view_access_role_ids,
        edit_access_role_ids: @edit_access_role_ids
      }
      Sidekiq::Testing.inline! do
        post(:create, params: construct_params(params)[:params])
      end
      assert_response 201
      user_field_groups_response = JSON.parse(response.body)['user_field_group']
      expect(Role.find(user_field_groups_response['view_access_role_ids'].last).abilities.include?(:view_field_groups)).to be(true)
      expect(Role.find(user_field_groups_response['edit_access_role_ids'].last).abilities.include?(:edit_field_groups)).to be(true)
    end

    it 'should not update roles privilege' do
      params = {
        label: 'Test 1',
        visibility: UserFieldGroup::visibilities[:specific_admins],
        view_access_role_ids: @view_access_role_ids,
        edit_access_role_ids: @edit_access_role_ids
      }
      post(:create, params: construct_params(params)[:params])
      assert_response 201
      user_field_groups_response = JSON.parse(response.body)['user_field_group']
      expect(Role.find(user_field_groups_response['view_access_role_ids'].last).abilities.include?(:view_field_groups)).to be(false)
      expect(Role.find(user_field_groups_response['edit_access_role_ids'].last).abilities.include?(:edit_field_groups)).to be(false)
    end

    it 'should allow to create field group without view_access_role_ids and edit_access_role_ids' do
      params = {
        label: 'Test 1',
        visibility: UserFieldGroup::visibilities[:specific_admins]
      }
      post(:create, params: construct_params(params)[:params])

      assert_response 201
      user_field_groups_response = JSON.parse(response.body)['user_field_group']
      expect(user_field_groups_response['view_access_role_ids']).to eq([])
      expect(user_field_groups_response['edit_access_role_ids']).to eq([])
    end

    it 'should allow to create field group with all_admins visibility' do
      params = {
        label: 'Test 1',
        visibility: UserFieldGroup::visibilities[:all_admins]
      }
      post(:create, params: construct_params(params)[:params])

      assert_response 201
      user_field_groups_response = JSON.parse(response.body)['user_field_group']
      expect(user_field_groups_response['visibility']).to eq(UserFieldGroup::visibilities[:all_admins])
      expect(user_field_groups_response['view_access_role_ids']).to eq([])
      expect(user_field_groups_response['edit_access_role_ids']).to eq([])
    end

    describe 'validations' do
      it 'should not allow to create field group without label' do
        params = {
          visibility: UserFieldGroup::visibilities[:specific_admins],
          view_access_role_ids: @view_access_role_ids,
          edit_access_role_ids: @edit_access_role_ids,
        }
        post(:create, params: construct_params(params)[:params])

        assert_response 400
        match_json([bad_request_error_pattern('label', 'This field cannot be empty', code: 'missing_field')])
      end

      it 'should not allow to create field group without visibility' do
        params = {
          label: 'Test 1',
          view_access_role_ids: @view_access_role_ids,
          edit_access_role_ids: @edit_access_role_ids,
        }
        post(:create, params: construct_params(params)[:params])

        assert_response 400
        match_json([bad_request_error_pattern('visibility', 'This field cannot be empty', code: 'missing_field')])
      end

      it 'should not allow to create field group with label that already exists' do
        UserFieldGroup.create!(label: 'test 123', name: 'fg_test_123', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])

        params = {
          label: 'test 123',
          visibility: 2,
          view_access_role_ids: @view_access_role_ids,
          edit_access_role_ids: @edit_access_role_ids,
        }
        post(:create, params: construct_params(params)[:params])

        assert_response 400
        match_json([bad_request_error_pattern('label', 'A field group with the name test 123 already exists, each field group has to have a unique name', code: 'invalid_value')])
      end

      it 'should not allow to create field group with visibility values other than 1 and 2' do
        params = {
          label: 'Test 1',
          visibility: 3,
          view_access_role_ids: @view_access_role_ids,
          edit_access_role_ids: @edit_access_role_ids,
        }
        post(:create, params: construct_params(params)[:params])

        assert_response 400
        match_json([bad_request_error_pattern('visibility', "It should be one of these values: '1,2'", code: 'invalid_value')])
      end

      it 'should not allow to create field group when view_access_role_ids is an array' do
        params = {
          label: 'Test 1',
          visibility: UserFieldGroup::visibilities[:specific_admins],
          view_access_role_ids: 1,
          edit_access_role_ids: @edit_access_role_ids,
        }
        post(:create, params: construct_params(params)[:params])

        assert_response 400
        match_json([bad_request_error_pattern('view_access_role_ids', 'The value provided is of type Integer.It should be of type Array', code: 'datatype_mismatch')])
      end

      it 'should not allow to create field group when edit_access_role_ids is an array' do
        params = {
          label: 'Test 1',
          visibility: UserFieldGroup::visibilities[:specific_admins],
          view_access_role_ids: @view_access_role_ids,
          edit_access_role_ids: 1,
        }
        post(:create, params: construct_params(params)[:params])

        assert_response 400
        match_json([bad_request_error_pattern('edit_access_role_ids', 'The value provided is of type Integer.It should be of type Array', code: 'datatype_mismatch')])
      end

      it 'should not allow to create field group when visibility is all_admins and view_access_role_ids are provided' do
        params = {
          label: 'Test 1',
          visibility: UserFieldGroup::visibilities[:all_admins],
          view_access_role_ids: @view_access_role_ids,
          edit_access_role_ids: [],
        }
        post(:create, params: construct_params(params)[:params])

        assert_response 400
        match_json([bad_request_error_pattern('view_access_role_ids', 'Visibility for this group is set to All admins so you do not need to supply a role for defining access', code: 'invalid_value')])
      end

      it 'should not allow to create field group when visibility is all_admins and edit_access_role_ids are provided' do
        params = {
          label: 'Test 1',
          visibility: UserFieldGroup::visibilities[:all_admins],
          view_access_role_ids: [],
          edit_access_role_ids: @edit_access_role_ids
        }
        post(:create, params: construct_params(params)[:params])

        assert_response 400
        match_json([bad_request_error_pattern('edit_access_role_ids', 'Visibility for this group is set to All admins so you do not need to supply a role for defining access', code: 'invalid_value')])
      end

      it 'should not allow to create field groups more than 20 for an account - model validation' do
        Account.current.user_field_groups.where(default: false).destroy_all
        (3..20).each do |n|
          UserFieldGroup.create!(label: "test fg limit #{n}", visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [@admin_roles[0].id, @admin_roles[1].id], edit_access_role_ids: [@admin_roles[2].id, @admin_roles[3].id])
        end
        expect { UserFieldGroup.create!(label: 'test fg limit 21', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [@admin_roles[0].id, @admin_roles[1].id], edit_access_role_ids: [@admin_roles[2].id, @admin_roles[3].id]) }.to raise_error(ActiveRecord::RecordInvalid)
      end

      it 'should not allow to create field groups more than 20 for an account' do
        Account.current.user_field_groups.where(default: false).destroy_all
        (3..20).each do |n|
          UserFieldGroup.create!(label: "test fg limit #{n}", visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [@admin_roles[0].id, @admin_roles[1].id], edit_access_role_ids: [@admin_roles[2].id, @admin_roles[3].id])
        end
        params = {
          label: 'Test 1',
          visibility: UserFieldGroup::visibilities[:specific_admins],
          view_access_role_ids: @view_access_role_ids,
          edit_access_role_ids: @edit_access_role_ids
        }
        post(:create, params: construct_params(params)[:params])

        assert_response 400
        match_json([bad_request_error_pattern('base', 'It is not possible to create an additional field group as you have reached the maximum number of allowed groups which is 20', code: 'invalid_value')])
      end

      it 'should not allow to create field groups with invalid role_ids' do
        params = {
          label: 'Test 1',
          visibility: UserFieldGroup::visibilities[:specific_admins],
          view_access_role_ids: [999999],
          edit_access_role_ids: @edit_access_role_ids
        }
        post(:create, params: construct_params(params)[:params])

        assert_response 400
        match_json([bad_request_error_pattern('view_access_role_ids', 'Invalid roles for assigning access to a field group', code: 'invalid_value')])
      end
    end

    it 'should generate name successfully for label having non-english characters' do
      params = {
        label: '成功',
        visibility: UserFieldGroup::visibilities[:specific_admins],
        view_access_role_ids: @view_access_role_ids,
        edit_access_role_ids: @edit_access_role_ids
      }
      post(:create, params: construct_params(params)[:params])

      assert_response 201
      user_field_groups_response = JSON.parse(response.body)['user_field_group']
      user_field_group = UserFieldGroup.find(user_field_groups_response['id'])
      expect(user_field_group.name).to eq("fg_#{Zlib.crc32(user_field_group.label)}")
    end

    it 'should return error when save is failed' do
      params = {
        label: 'test failure',
        visibility: UserFieldGroup::visibilities[:specific_admins],
        view_access_role_ids: @view_access_role_ids,
        edit_access_role_ids: @edit_access_role_ids
      }
      allow_any_instance_of(UserFieldGroup).to receive(:save).and_return(false)
      allow(controller).to receive(:render_custom_errors).and_call_original

      post(:create, params: construct_params(params)[:params])

      assert_response 500
      expect(controller).to have_received(:render_custom_errors)
    end
  end

  describe 'PUT #update' do
    it 'should update field group' do
      user_field_group = UserFieldGroup.create!(label: 'update test', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: @view_access_role_ids, edit_access_role_ids: @edit_access_role_ids)

      params = {
        label: 'Test update',
        visibility: UserFieldGroup::visibilities[:specific_admins],
        view_access_role_ids: @view_access_role_ids,
        edit_access_role_ids: @edit_access_role_ids
      }
      put(:update, params: construct_params({ id: user_field_group.id }, params)[:params])

      assert_response 200
      user_field_groups_response = JSON.parse(response.body)['user_field_group']
      expect(user_field_groups_response['label']).to eq('Test update')
      expect(user_field_groups_response['default']).to eq(false)
      expect(user_field_groups_response['visibility']).to eq(2)
      expect(user_field_groups_response['view_access_role_ids']).to contain_exactly(*@view_access_role_ids)
      expect(user_field_groups_response['edit_access_role_ids']).to contain_exactly(*@edit_access_role_ids)
    end

    it 'should clear view_access_role_ids and edit_access_role_ids when visibility is changed to all_admins' do
      user_field_group = UserFieldGroup.create!(label: 'update test', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: @view_access_role_ids, edit_access_role_ids: @edit_access_role_ids)

      params = {
        label: 'Test update',
        visibility: UserFieldGroup::visibilities[:all_admins]
      }
      put(:update, params: construct_params({ id: user_field_group.id }, params)[:params])

      assert_response 200
      user_field_groups_response = JSON.parse(response.body)['user_field_group']
      expect(user_field_groups_response['label']).to eq('Test update')
      expect(user_field_groups_response['default']).to eq(false)
      expect(user_field_groups_response['visibility']).to eq(1)
      expect(user_field_groups_response['view_access_role_ids']).to eq([])
      expect(user_field_groups_response['edit_access_role_ids']).to eq([])
    end

    it 'should update field group to clear view_access_role_ids and edit_access_role_ids' do
      user_field_group = UserFieldGroup.create!(label: 'update test', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: @view_access_role_ids, edit_access_role_ids: @edit_access_role_ids)

      params = {
        label: 'Test update',
        visibility: UserFieldGroup::visibilities[:specific_admins],
        view_access_role_ids: [],
        edit_access_role_ids: [],
      }
      put(:update, params: construct_params({ id: user_field_group.id }, params)[:params])

      assert_response 200
      user_field_groups_response = JSON.parse(response.body)['user_field_group']
      expect(user_field_groups_response['label']).to eq('Test update')
      expect(user_field_groups_response['default']).to eq(false)
      expect(user_field_groups_response['visibility']).to eq(2)
      expect(user_field_groups_response['view_access_role_ids']).to eq([])
      expect(user_field_groups_response['edit_access_role_ids']).to eq([])
    end

    it 'should return error when update fails' do
      user_field_group = UserFieldGroup.create!(label: 'update test', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: @view_access_role_ids, edit_access_role_ids: @edit_access_role_ids)

      params = {
        label: 'Test update',
        visibility: UserFieldGroup::visibilities[:specific_admins],
        view_access_role_ids: @view_access_role_ids,
        edit_access_role_ids: @edit_access_role_ids
      }
      allow_any_instance_of(UserFieldGroup).to receive(:update).and_return(false)
      allow(controller).to receive(:render_custom_errors).and_call_original

      put(:update, params: construct_params({ id: user_field_group.id }, params)[:params])

      assert_response 500
      expect(controller).to have_received(:render_custom_errors)
    end

    it 'should not allow to update default field groups' do
      user_field_group = UserFieldGroup.create!(label: 'test default group', default: true, visibility: UserFieldGroup::visibilities[:all_admins])

      params = {
        label: 'Test update',
        visibility: UserFieldGroup::visibilities[:specific_admins],
        view_access_role_ids: [],
        edit_access_role_ids: [],
      }
      put(:update, params: construct_params({ id: user_field_group.id }, params)[:params])

      assert_response 400
      match_json([bad_request_error_pattern('base', 'Updates to default field group is not permitted', code: 'invalid_value')])
    end
  end

  describe 'DELETE #destroy' do
    it 'should delete field group' do
      user_field_group = UserFieldGroup.create!(label: 'delete test', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: @view_access_role_ids, edit_access_role_ids: @edit_access_role_ids)

      delete(:destroy, params: construct_params({ id: user_field_group.id })[:params])

      assert_response 204
      expect(UserFieldGroup.exists?(user_field_group.id)).to be(false)
    end

    it 'should remove user field privilege in roles' do
      user_field_group = UserFieldGroup.create!(label: 'delete test', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: @view_access_role_ids, edit_access_role_ids: @edit_access_role_ids)
      delete(:destroy, params: construct_params({ id: user_field_group.id })[:params])
      assert_response 204
      expect(Role.find(@view_access_role_ids.last).abilities.include?(:view_field_groups)).to be(false)
      expect(Role.find(@edit_access_role_ids.last).abilities.include?(:edit_field_groups)).to be(false)
    end
  end

  describe 'Privilege validation' do
    it 'should not allow to access index without admin_tasks privilege' do
      manage_agent_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_agents])
      agent_with_manage_agent_priv = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{ role_id: manage_agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }] })
      user_id = agent_with_manage_agent_priv.user_id
      login_as(@account.users.find_by(id: user_id))

      get(:index, params: controller_params[:params])

      assert_response(403)
    end

    it 'should not allow to show without admin_tasks privilege' do
      manage_agent_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_agents])
      agent_with_manage_agent_priv = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{ role_id: manage_agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }] })
      user_id = agent_with_manage_agent_priv.user_id
      login_as(@account.users.find_by(id: user_id))

      get(:show, params: construct_params(id: @user_field_group1.id)[:params])

      assert_response(403)
    end

    it 'should not allow to create without admin_tasks privilege' do
      manage_agent_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_agents])
      agent_with_manage_agent_priv = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{ role_id: manage_agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }] })
      user_id = agent_with_manage_agent_priv.user_id
      login_as(@account.users.find_by(id: user_id))
      params = {
        label: 'Test 1',
        visibility: UserFieldGroup::visibilities[:specific_admins],
        view_access_role_ids: @view_access_role_ids,
        edit_access_role_ids: @edit_access_role_ids,
      }

      post(:create, params: construct_params(params)[:params])

      assert_response(403)
    end

    it 'should not allow to update without admin_tasks privilege' do
      manage_agent_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_agents])
      agent_with_manage_agent_priv = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{ role_id: manage_agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }] })
      user_id = agent_with_manage_agent_priv.user_id
      login_as(@account.users.find_by(id: user_id))
      params = {
        label: 'Test 1',
        visibility: UserFieldGroup::visibilities[:specific_admins],
        view_access_role_ids: @view_access_role_ids,
        edit_access_role_ids: @edit_access_role_ids,
      }

      put(:update, params: construct_params({ id: @user_field_group1.id }, params)[:params])

      assert_response(403)
    end

    it 'should not allow to destroy without admin_tasks privilege' do
      manage_agent_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_agents])
      agent_with_manage_agent_priv = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{ role_id: manage_agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }] })
      user_id = agent_with_manage_agent_priv.user_id
      login_as(@account.users.find_by(id: user_id))

      delete(:destroy, params: construct_params({ id: @user_field_group1.id })[:params])

      assert_response(403)
    end
  end

  private

  def create_admin_roles(count)
    @admin_roles = []
    (1..count).each  do |n|
      @admin_roles << create_role({ name: "Admin role #{n}", role_type: Role::ROLE_TYPES[:admin] })
    end
  end
end
