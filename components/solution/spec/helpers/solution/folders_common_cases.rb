# frozen_string_literal: true

module Solution
  module FoldersCommonCases
    include GroupsTestHelper

    VISIBILITY_HASH = { anyone: 1, logged_users: 2, agents: 3, departments: 4, groups: 5, requester_groups: 6 }

    def get_category
      @account.solution_categories.where(is_default: false).first
    end

    def get_default_category
      @account.solution_categories.where(is_default: true).first
    end

    def get_folder
      @account.folders.where(is_default: false, visibility: VISIBILITY_HASH[:anyone]).first
    end

    def get_default_folder
      @account.folders.where(is_default: true).first
    end

    def get_params
      { name: Faker::Name.name, description: Faker::Lorem.paragraph }
    end

    def get_params_with_manage_by
      params = get_params_with_visibility
      params[:category_id] = get_category.id
      # rubocop:disable RuboCop/PluckFinder
      ids = @account.groups.limit(3).pluck(:id)
      # rubocop:enable RuboCop/PluckFinder
      params[:manage_by_group_ids] = ids
      params
    end

    def get_params_with_visibility
      { name: Faker::Name.name, description: Faker::Lorem.paragraph, visibility: VISIBILITY_HASH[:anyone] }
    end

    def group_scope_setup
      @group1 = create_group(@account, { name: Faker::Name.name })
      @group2 = create_group(@account, { name: Faker::Name.name })
      role_params = { name: Faker::Name.name, privilege_list: %w[view_solutions manage_solutions] }
      role = create_role(role_params)
      role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
      @group1_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr, group_id: @group1.id)
      @group2_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr, group_id: @group2.id)
    end

    def create_and_get_department_id
      test_department = FactoryBot.build(:itil_department, account_id: @account.id)
      test_department.save
      test_department.id
    end

    # Show Folder
    def test_show_folder
      folder = get_folder
      get :show, construct_params({id: folder.id})
      assert_response 200
      match_json(solution_folder_pattern(folder, Current.private_api?))
    end

    def test_show_folder_with_approvals
      enable_approvals_feature
      params = get_params
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:anyone]
      params[:approval_settings] = {
        approver_ids: @account.agents_from_cache.map(&:user_id)[0..2],
        approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
      }
      post :create, construct_params(params)
      assert_response 201
      folder = Solution::Folder.last
      get :show, construct_params({id: folder.id})
      match_json(solution_folder_pattern(folder, Current.private_api?))
      assert_response 200
    ensure
      disable_approvals_feature
    end

    def test_show_unavailalbe_folder
      get :show, construct_params({id: 99999})
      assert_response 404
    end

    # Create Folder
    def test_create_folder_with_visibility_everyone
      params = get_params_with_visibility
      params[:category_id] = get_category.id
      post :create, construct_params(params)
      assert_response 201
      match_json(solution_folder_pattern(Solution::Folder.last, Current.private_api?))
    end

    def test_create_folder_with_visibility_logged_in_users
      params = get_params
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:logged_users]
      post :create, construct_params(params)
      assert_response 201
      match_json(solution_folder_pattern(Solution::Folder.last, Current.private_api?))
    end

    def test_create_folder_with_visibility_all_agents
      params = get_params
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:agents]
      post :create, construct_params(params)
      assert_response 201
      match_json(solution_folder_pattern(Solution::Folder.last, Current.private_api?))
    end

    def test_create_folder_with_visibility_departments
      params = get_params
      params[:category_id] = get_category.id
      # rubocop:disable RuboCop/PluckFinder
      ids = @account.departments.limit(3).pluck(:id)
      # rubocop:enable RuboCop/PluckFinder
      ids = create_and_get_department_id if ids.blank?
      params[:visibility] = VISIBILITY_HASH[:departments]
      params[:department_ids] = ids
      post :create, construct_params(params)
      assert_response 201
      match_json(solution_folder_pattern(Solution::Folder.last, Current.private_api?))
    end

    def test_create_folder_with_visibility_agent_groups
      params = get_params
      params[:category_id] = get_category.id
      # rubocop:disable RuboCop/PluckFinder
      ids = @account.groups.limit(3).pluck(:id)
      # rubocop:enable RuboCop/PluckFinder
      params[:visibility] = VISIBILITY_HASH[:groups]
      params[:group_ids] = ids
      post :create, construct_params(params)
      assert_response 201
      match_json(solution_folder_pattern(Solution::Folder.last, Current.private_api?))
    end

    def test_create_folder_without_description
      params = get_params_with_visibility
      params[:category_id] = get_category.id
      params.delete(:description)
      post :create, construct_params(params)
      assert_response 201
      match_json(solution_folder_pattern(Solution::Folder.last, Current.private_api?))
    end

    def test_create_folder_without_category_id
      params = get_params_with_visibility
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], 'This field cannot be empty'
    end

    def test_create_folder_without_name_and_visibility
      params = get_params
      params[:category_id] = get_category.id
      params.delete(:name)
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], 'This field cannot be empty'
      assert_equal response_data[:errors][1][:message], 'This field cannot be empty'
    end

    def test_create_folder_with_visibility_blank
      params = get_params
      params[:category_id] = get_category.id
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], 'This field cannot be empty'
    end

    def test_create_folder_with_invalid_visibility
      params = get_params
      params[:category_id] = get_category.id
      params[:visibility] = 99999
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], "It should be one of these values: '1,2,3,4,5,6'"
    end

    def test_create_folder_with_existing_name
      folder = get_folder
      post :create, construct_params({ name: folder.name, category_id: folder.category_id, visibility: VISIBILITY_HASH[:anyone] })
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 409
      assert_equal response_data[:errors][0][:message], 'should be unique'
    end

    def test_create_folder_with_invalid_name
      post :create, construct_params({ name: 12345, category_id: get_category.id, visibility: VISIBILITY_HASH[:anyone] })
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], 'The value provided is of type Integer.It should be of type String'
    end

    def test_create_folder_with_unexpected_field
      params = get_params_with_visibility
      params[:category_id] = get_category.id
      params[:field] = Faker::Lorem.paragraph
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], 'Unexpected/invalid field in request'
    end

    def test_create_folder_with_unavailable_category_id
      params = get_params_with_visibility
      params[:category_id] = 99999
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], 'There is no category matching the given category_id'
    end

    def test_create_folder_with_default_category_id
      params = get_params_with_visibility
      params[:category_id] = get_default_category.id
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solution.folders.default_category')
    end

    def test_create_folder_with_visibility_departments_and_invalid_ids
      params = get_params
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:departments]
      params[:department_ids] = [77777, 88888, 99999]
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solution.error_msg.invalid_ids', name: :department, ids: params[:department_ids])
    end

    def test_create_folder_with_visibility_agent_groups_and_invalid_ids
      params = get_params
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:groups]
      params[:group_ids] = [77777, 88888]
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solution.error_msg.invalid_ids', name: :group, ids: params[:group_ids])
    end

    def test_create_folder_with_visibility_requester_groups_and_invalid_ids
      params = get_params
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:requester_groups]
      params[:requester_group_ids] = [77777, 99999]
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solution.error_msg.invalid_ids', name: 'requester group', ids: params[:requester_group_ids])
    end

    def test_create_folder_with_departments_visibility_and_without_ids
      params = get_params
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:departments]
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:field], 'department_ids'
      assert_equal response_data[:errors][0][:message], 'This field cannot be empty'
    end

    def test_create_folder_with_agent_groups_visibility_and_without_ids
      params = get_params
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:groups]
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:field], 'group_ids'
      assert_equal response_data[:errors][0][:message], 'This field cannot be empty'
    end

    def test_create_folder_with_requester_groups_visibility_and_without_ids
      params = get_params
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:requester_groups]
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:field], 'requester_group_ids'
      assert_equal response_data[:errors][0][:message], 'This field cannot be empty'
    end

    # Create - Approval test with approvals feature
    def test_create_folder_with_correct_approval_settings
      enable_approvals_feature
      params = get_params
      agent_ids = @account.agents_from_cache.map(&:user_id)[0..2]
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:anyone]
      params[:approval_settings] = {
        approver_ids: agent_ids,
        approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
      }
      post :create, construct_params(params)
      assert_response 201
      match_json(solution_folder_pattern(Solution::Folder.last, Current.private_api?))
    ensure
      disable_approvals_feature
    end

    def test_create_folder_with_invalid_approval_settings
      enable_approvals_feature
      params = get_params
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:anyone]
      params[:approval_settings] = 'test'
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], 'The value provided is of type String.It should be of type key/value pair'
    ensure
      disable_approvals_feature
    end

    def test_create_folder_with_missing_approver_ids
      enable_approvals_feature
      params = get_params
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:anyone]
      params[:approval_settings] = {
        approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
      }
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solutions.errors.approval_ids_missing')
      ensure
        disable_approvals_feature
    end

    def test_create_folder_with_missing_approval_type
      enable_approvals_feature
      params = get_params
      agent_ids = @account.agents_from_cache.map(&:user_id)[0..2]
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:anyone]
      params[:approval_settings] = {
        approver_ids: agent_ids
      }
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solutions.errors.approval_type_missing')
    ensure
      disable_approvals_feature
    end

    def test_create_folder_with_invalid_approver_ids
      enable_approvals_feature
      params = get_params
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:anyone]
      params[:approval_settings] = {
        approver_ids: [234567],
        approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
      }
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solution.folders.requesters_not_allowed')
    ensure
      disable_approvals_feature
    end

    def test_create_folder_with_empty_approver_ids
      enable_approvals_feature
      params = get_params
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:anyone]
      params[:approval_settings] = {
        approver_ids: [],
        approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
      }
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solutions.errors.approval_ids_missing')
    ensure
      disable_approvals_feature
    end

    def test_create_folder_with_invalid_approval_type
      enable_approvals_feature
      params = get_params
      agent_ids = @account.agents_from_cache.map(&:user_id)[0..2]
      approval_type = Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:majority)
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:anyone]
      params[:approval_settings] = {
        approver_ids: agent_ids,
        approval_type: approval_type
      }
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solutions.errors.invalid_approval_type', approval_type: approval_type)
    ensure
      disable_approvals_feature
    end

    # rubocop:disable Metrics/AbcSize
    def test_create_folder_with_approval_id_is_not_part_of_manage_by
      enable_approvals_feature
      params = get_params
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:groups]
      # rubocop:disable RuboCop/PluckFinder
      params[:group_ids] = @account.groups.limit(3).pluck(:id)
      # rubocop:enable RuboCop/PluckFinder
      group_scope_setup
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@group2_agent.single_access_token, 'X')
      params[:manage_by_group_ids] = [@group1.id]
      params[:approval_settings] = {
        approver_ids: [@group2_agent.id],
        approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
      }
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solution.folders.invalid_approver_ids')
    ensure
      disable_approvals_feature
    end
    # rubocop:enable Metrics/AbcSize

    def test_create_folder_with_approval_id_is_part_of_manage_by
      enable_approvals_feature
      params = get_params
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:groups]
      # rubocop:disable RuboCop/PluckFinder
      params[:group_ids] = @account.groups.limit(3).pluck(:id)
      # rubocop:enable RuboCop/PluckFinder
      group_scope_setup
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@group2_agent.single_access_token, 'X')
      params[:manage_by_group_ids] = [@group2.id]
      params[:approval_settings] = {
        approver_ids: [@group2_agent.id],
        approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
      }
      post :create, construct_params(params)
      assert_response 201
      match_json(solution_folder_pattern(Solution::Folder.last, Current.private_api?))
    ensure
      disable_approvals_feature
    end

    def test_create_folder_with_approval_settings_but_dont_have_approval_feature
      disable_approvals_feature
      params = get_params
      agent_ids = @account.agents_from_cache.map(&:user_id)[0..2]
      params[:category_id] = get_category.id
      params[:visibility] = VISIBILITY_HASH[:anyone]
      params[:approval_settings] = {
        approver_ids: agent_ids,
        approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
      }
      post :create, construct_params(params)
      assert_response 201
      folder = Solution::Folder.last
      assert_nil folder.approval_settings
      assert_equal folder.name, params[:name]
    end

    # Update Folders
    def test_update_folder
      params = get_params
      params[:id] = get_folder.id
      put :update, construct_params(params)
      assert_response 200
      match_json(solution_folder_pattern(Solution::Folder.find_by(id: params[:id]), Current.private_api?))
    end

    def test_update_folder_with_name_description_category_and_visibility
      params = get_params
      params[:id] = get_folder.id
      params[:category_id] = get_category.id
      # rubocop:disable RuboCop/PluckFinder
      ids = @account.groups.limit(3).pluck(:id)
      # rubocop:enable RuboCop/PluckFinder
      params[:visibility] = VISIBILITY_HASH[:groups]
      params[:group_ids] = ids
      put :update, construct_params(params)
      assert_response 200
      match_json(solution_folder_pattern(Solution::Folder.find_by(id: params[:id]), Current.private_api?))
    end

    def test_update_with_default_folder_id
      params = get_params
      params[:id] = get_default_folder.id
      put :update, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solution.folders.default_folder')
    end

    def test_update_folder_with_unavailable_folder_id
      put :update, construct_params({ id: 99999})
      assert_response 404
    end

    def test_update_folder_with_name
      params = { name: Faker::Name.name , id: get_folder.id }
      put :update, construct_params(params)
      assert_response 200
      match_json(solution_folder_pattern(Solution::Folder.find_by(id: params[:id]), Current.private_api?))
    end

    def test_update_folder_with_description
      params = { description: Faker::Lorem.paragraph, id: get_folder.id }
      put :update, construct_params(params)
      assert_response 200
      match_json(solution_folder_pattern(Solution::Folder.find_by(id: params[:id]), Current.private_api?))
    end

    def test_update_folder_with_category_id
      params = { category_id: get_category.id, id: get_folder.id }
      put :update, construct_params(params)
      assert_response 200
      match_json(solution_folder_pattern(Solution::Folder.find_by(id: params[:id]), Current.private_api?))
    end

    def test_update_folder_with_unavailable_category_id
      params = { category_id: 99999, id: get_folder.id }
      put :update, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], 'There is no category matching the given category_id'
    end

    def test_update_folder_with_default_category_id
      params = { category_id: get_default_category.id, id: get_folder.id }
      put :update, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solution.folders.default_category')
    end

    def test_update_folder_with_nil_visibility
      put :update, construct_params({visibility: nil, id: get_folder.id })
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], 'The value provided is of type Null.It should be of type Integer'
    end

    def test_update_folder_with_visibility_and_invalid_value
      put :update, construct_params({visibility: 'test', id: get_folder.id })
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], 'The value provided is of type String.It should be of type Integer'
    end

    def test_update_folder_with_visibility
      params = { visibility: VISIBILITY_HASH[:anyone], id: get_folder.id }
      put :update, construct_params(params)
      assert_response 200
      match_json(solution_folder_pattern(Solution::Folder.find_by(id: params[:id]), Current.private_api?))
    end

    def test_update_folder_with_department_visibility
      # rubocop:disable RuboCop/PluckFinder
      ids = @account.departments.limit(3).pluck(:id)
      # rubocop:enable RuboCop/PluckFinder
      ids = [create_and_get_department_id] if ids.blank?
      params = { visibility: VISIBILITY_HASH[:departments], department_ids: ids, id: get_folder.id }
      put :update, construct_params(params)
      assert_response 200
      match_json(solution_folder_pattern(Solution::Folder.find_by(id: params[:id]), Current.private_api?))
    end

    def test_update_folder_with_article_index_search
      Sidekiq::Testing.disable! do
        # rubocop:disable RuboCop/PluckFinder
        ids = @account.departments.limit(1).pluck(:id)
        folder_id = get_folder.id
        put :update, construct_params({ visibility: VISIBILITY_HASH[:departments], department_ids: ids, id: folder_id })
        assert_response 200
        queue = Sidekiq::Queue.new('es_index_queue')
        initial_size = queue.size
        put :update, construct_params({ visibility: VISIBILITY_HASH[:departments], department_ids: [create_and_get_department_id], id: folder_id })
        assert_response 200
        assert_equal (queue.size - initial_size), 1
        match_json(solution_folder_pattern(Solution::Folder.find_by(id: folder_id), Current.private_api?))
      end
    end

    # Update - Approval test with approvals feature
    def test_update_folder_with_correct_approval_settings
      enable_approvals_feature
      params = get_params
      params[:id] = get_folder.id
      agent_ids = @account.agents_from_cache.map(&:user_id)[0..2]
      params[:approval_settings] = {
        approver_ids: agent_ids,
        approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
      }
      put :update, construct_params(params)
      assert_response 200
      match_json(solution_folder_pattern(Solution::Folder.find_by(id: params[:id]), Current.private_api?))
    ensure
      disable_approvals_feature
    end

    def test_update_folder_for_removing_approval_settings
      enable_approvals_feature
      params = get_params
      params[:id] = get_folder.id
      params[:approval_settings] = {}
      put :update, construct_params(params)
      assert_response 200
      match_json(solution_folder_pattern(Solution::Folder.find_by(id: params[:id]), Current.private_api?))
    ensure
      disable_approvals_feature
    end

    def test_update_folder_with_invalid_approval_settings
      enable_approvals_feature
      params = get_params
      params[:id] = get_folder.id
      params[:approval_settings] = 'acd'
      put :update, construct_params(params)
      assert_response 400
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:errors][0][:message], 'The value provided is of type String.It should be of type key/value pair'
    ensure
      disable_approvals_feature
    end

    def test_update_folder_with_missing_approver_ids
      enable_approvals_feature
      params = get_params
      params[:id] = get_folder.id
      params[:approval_settings] = {
        approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
      }
      put :update, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solutions.errors.approval_ids_missing')
    ensure
      disable_approvals_feature
    end

    def test_update_folder_with_missing_approval_type
      enable_approvals_feature
      params = get_params
      params[:id] = get_folder.id
      agent_ids = @account.agents_from_cache.map(&:user_id)[0..2]
      params[:approval_settings] = {
        approver_ids: agent_ids
      }
      put :update, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solutions.errors.approval_type_missing')
    ensure
      disable_approvals_feature
    end

    def test_update_folder_with_invalid_approver_ids
      enable_approvals_feature
      params = get_params
      params[:id] = get_folder.id
      params[:approval_settings] = {
        approver_ids: [12345],
        approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
      }
      put :update, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solution.folders.requesters_not_allowed')
    ensure
      disable_approvals_feature
    end

    def test_update_folder_with_empty_approver_ids
      enable_approvals_feature
      params = get_params
      params[:id] = get_folder.id
      params[:approval_settings] = {
        approver_ids: [],
        approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
      }
      put :update, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solutions.errors.approval_ids_missing')
    ensure
      disable_approvals_feature
    end

    def test_update_folder_with_invalid_approval_type
      enable_approvals_feature
      params = get_params
      params[:id] = get_folder.id
      agent_ids = @account.agents_from_cache.map(&:user_id)[0..2]
      approval_type = Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:majority)
      params[:approval_settings] = {
        approver_ids: agent_ids,
        approval_type: approval_type
      }
      put :update, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], I18n.t('solutions.errors.invalid_approval_type', approval_type: approval_type)
    ensure
      disable_approvals_feature
    end

    def test_update_folder_with_approval_settings_but_dont_have_approval_feature
      disable_approvals_feature
      params = {
        id: get_folder.id,
        approval_settings:
          {
            approver_ids:  @account.agents_from_cache.map(&:user_id)[0..2],
            approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
          }
      }
      put :update, construct_params(params)
      assert_response 200
      folder = Solution::Folder.find_by(id: params[:id])
      assert_nil folder.approval_settings
    end

    # Delete Folder
    def test_delete_folder
      delete :destroy, construct_params({id: get_folder.id})
      assert_response 204
    end

    def test_delete_default_folder
      delete :destroy, construct_params({ id: get_default_folder.id})
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:errors][0][:message], I18n.t('solution.folders.default_folder')
      assert_response 400
    end

    def test_delete_unavailable_folder
      delete :destroy, construct_params({ id: 9999})
      assert_response 404
    end

    # category_folder api/v2/solutions/categories/[id]/folders
    def test_index_category_folders
      sample_category = get_category
      get :index, controller_params(category_id: sample_category.id, format: :json)
      assert_response 200
      result_pattern = { folders: [] }
      sample_category.folders.limit(30).each do |f|
        result_pattern[:folders] << solution_folder_pattern_index(f, Current.private_api?)
      end
      match_json(result_pattern)
    end

    def test_index_category_folders_unavailable_category
      get :index, controller_params(category_id: 999, format: :json)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_response 400
      assert_equal response_data[:errors][0][:message], 'There is no category matching the given category_id'
    end

    # default index params test
    def test_index_with_invalid_page
      sample_category = get_category
      get :index, controller_params(category_id: sample_category.id, page: 'aaa', per_page: 10)
      assert_response 400
      match_json([bad_request_error_pattern('page', :datatype_mismatch, expected_data_type: 'Positive Integer')])
    end

    # create, update, delete folder with manage by group
    def test_create_folder_with_visibility_everyone_with_manage_by_group
      params = get_params_with_manage_by
      post :create, construct_params(params)
      assert_response 201
      folder = Solution::Folder.last
      # rubocop:disable RuboCop/PluckFinder
      assert_equal folder.managing_group_accesses.pluck(:group_id), params[:manage_by_group_ids]
      # rubocop:enable RuboCop/PluckFinder
      match_json(solution_folder_pattern(folder, Current.private_api?))
    end

    # rubocop:disable Metrics/AbcSize
    def test_update_folder_with_manage_by_group
      params = get_params_with_visibility
      params[:category_id] = get_category.id
      post :create, construct_params(params)
      assert_response 201
      folder = Solution::Folder.last
      # rubocop:disable RuboCop/PluckFinder
      assert_nil folder.managing_group_accesses&.pluck(:group_id)
      # rubocop:enable RuboCop/PluckFinder

      params = {}
      params[:id] = folder.id
      # rubocop:disable RuboCop/PluckFinder
      params[:manage_by_group_ids] = @account.groups.limit(3).pluck(:id)
      # rubocop:enable RuboCop/PluckFinder
      put :update, construct_params(params)
      assert_response 200
      match_json(solution_folder_pattern(folder.reload, Current.private_api?))
      # rubocop:disable RuboCop/PluckFinder
      assert_equal folder.managing_group_accesses.pluck(:group_id), params[:manage_by_group_ids]
      # rubocop:enable RuboCop/PluckFinder
    end
    # rubocop:enable Metrics/AbcSize

    def test_update_folder_with_manage_by_all_group
      params = get_params_with_manage_by
      post :create, construct_params(params)
      assert_response 201
      folder = Solution::Folder.last
      # rubocop:disable RuboCop/PluckFinder
      assert_equal folder.managing_group_accesses.pluck(:group_id), params[:manage_by_group_ids]
      # rubocop:enable RuboCop/PluckFinder
      match_json(solution_folder_pattern(folder, Current.private_api?))

      params = {}
      params[:id] = folder.id
      params[:manage_by_group_ids] = []
      put :update, construct_params(params)
      assert_response 200
      match_json(solution_folder_pattern(folder.reload, Current.private_api?))
      # rubocop:disable RuboCop/PluckFinder
      assert_nil folder.managing_group_accesses&.pluck(:group_id)
      # rubocop:enable RuboCop/PluckFinder
    end

    def test_delete_folder_with_manage_by_group
      params = get_params_with_manage_by
      post :create, construct_params(params)
      assert_response 201
      folder = Solution::Folder.last
      access_id = folder.managing_group_folder.id

      delete :destroy, construct_params({ id: folder.id })
      assert_response 204
      assert_nil Helpdesk::Access.find_by(id: access_id)
    end
  end
end
