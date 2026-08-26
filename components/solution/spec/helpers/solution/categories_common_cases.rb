# frozen_string_literal: true
module Solution
  module CategoriesCommonCases
    def wrap_cname(params)
      { categories_v2: params }
    end

    def get_params
      { name: Faker::Name.name, description: Faker::Lorem.paragraph }
    end

    def setup_to_run
      @portal = @account.main_portal.make_current
      @account.add_feature(:msp_plugin)
      @portal.solution_categories.new({name: Faker::Name.name, description: Faker::Lorem.paragraph}).save
      @category = @portal.solution_categories.last
      @default_category = @portal.solution_categories.first
      return if @default_category.is_default
      @default_category.is_default = true
      @default_category.save(validate: false)
    end

    # index
    # rubocop:disable Metrics/AbcSize
    def test_index
      get :index, controller_params(page: 1, per_page: 5 )
      response_data = parse_response(response.body).deep_symbolize_keys
      categories = @account.main_portal.solution_categories.limit(5)
      assert_response 200
      result = true
      response_data[:categories].zip(categories).each do |res, act|
        unless res[:id].eql?(act.id) && res[:name].eql?(act.name) && res[:description].eql?(act.description) && res[:position].eql?(act.get_position)
          result = false
          break
        end
      end
      assert_equal true, result
    end
    # rubocop:enable Metrics/AbcSize

    def test_index_with_invalid_page_and_per_page
      get :index, controller_params(page: 'test', per_page: 'test' )
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:errors][0][:message], 'It should be of type Positive Integer'
      assert_equal response_data[:errors][1][:message], 'It should be a Positive Integer less than or equal to 100'
      assert_response 400
    end

    # show category
    # rubocop:disable Metrics/AbcSize
    def test_show_a_category
      setup_to_run
      get :show, construct_params({id: @category.id})
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:category][:id], @category.id
      assert_equal response_data[:category][:name], @category.name
      assert_equal response_data[:category][:description], @category.description
      assert_equal response_data[:category][:position], @category.get_position
      assert_equal response_data[:category][:default_category], @category.is_default
      assert_response 200
    end
    # rubocop:enable Metrics/AbcSize

    def test_show_unavailalbe_category
      get :show, construct_params({id: 99999})
      assert_response 404
    end

    # Create Category
    def test_create_category
      params = get_params
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:category][:name], params[:name]
      assert_equal response_data[:category][:description], params[:description]
      assert_equal response_data[:category][:default_category], false
      assert_response 201
    end

    def test_create_category_without_description
      params = { name: Faker::Name.name }
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:category][:name], params[:name]
      assert_nil response_data[:category][:description], nil
      assert_equal response_data[:category][:default_category], false
      assert_response 201
    end

    def test_create_category_without_name
      post :create, construct_params({})
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:errors][0][:message], 'This field cannot be empty'
      assert_response 400
    end

    def test_create_category_with_existing_name
      setup_to_run
      post :create, construct_params({name: @category.name})
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:errors][0][:message], 'It should be a unique value'
      assert_response 409
    end

    def test_create_category_with_invalid_name
      post :create, construct_params({name: 1})
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:errors][0][:message], 'The value provided is of type Integer.It should be of type String'
      assert_response 400
    end

    def test_create_category_with_invalid_params
      params = get_params
      params[:field] = Faker::Lorem.paragraph
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:errors][0][:message], 'Unexpected/invalid field in request'
      assert_response 400
    end

    def test_create_category_with_name_exceeding_max_length
      post :create, construct_params({name: 'a' * 260, description: Faker::Lorem.paragraph })
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:errors][0][:message], 'Has 260 characters, it can have maximum of 255 characters'
      assert_response 400
    end

    # rubocop:disable Metrics/AbcSize
    def test_create_category_with_visible_in_and_show_category
      setup_to_run
      portal = Portal.new({name: 'Sample Portal', account_id: @account.id, portal_url: ''})
      portal.save(validate: false)
      params = get_params
      params[:visible_in_portals] = [portal.id]
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:category][:name], params[:name]
      assert_equal response_data[:category][:description], params[:description]
      assert_equal response_data[:category][:default_category], false
      assert_equal response_data[:category][:visible_in_portals], [portal.id, @portal.id]
      assert_response 201
      # using same category id to test show category
      category_id = response_data[:category][:id]
      get :show, construct_params({id: category_id})
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:category][:id], category_id
      assert_equal response_data[:category][:name], params[:name]
      assert_equal response_data[:category][:description], params[:description]
      assert_response 200
      portal.destroy
    end
    # rubocop:enable Metrics/AbcSize

    def test_create_category_without_visible_in
      params = get_params
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:category][:name], params[:name]
      assert_equal response_data[:category][:description], params[:description]
      assert_equal response_data[:category][:default_category], false
      assert_response 201
    end

    def test_create_category_with_invalid_visible_in
      setup_to_run
      params = get_params
      params[:visible_in_portals] = [9999, 8888]
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:errors][0][:message], 'invalid portal ids : [9999, 8888]'
      assert_response 400
    end

    def test_create_category_with_invalid_datatype_in_visible_in
      setup_to_run
      params = get_params
      params[:visible_in_portals] = 'sample'
      post :create, construct_params(params)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:errors][0][:message], 'The value provided is of type String.It should be of type Array'
      assert_response 400
    end

    def test_create_category_with_current_portal_in_params
      # avoid duplicate current_portal entry to portal_solution_categories
      setup_to_run
      params = get_params
      params[:visible_in_portals] = [@portal.id]
      post :create, construct_params(params)
      assert_response 201
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:category][:visible_in_portals], params[:visible_in_portals]
    end

    # Update category
    def test_update_category
      setup_to_run
      name = Faker::Name.name
      description = Faker::Lorem.paragraph
      portal_ids = @account.portal_ids
      params = {
        name: name,
        description: description,
        visible_in_portals: portal_ids
      }
      put :update, construct_params({ id: @category.id }, params)
      assert_response 200
      match_json(solution_category_pattern(@category.reload))
      assert @category.name == name
      assert @category.description == description
    end

    def test_update_category_with_empty_description
      setup_to_run
      params = { name: Faker::Name.name, description: nil }
      old_portal_ids = @category.portal_ids
      put :update, construct_params({ id: @category.id }, params)
      assert_response 200
      match_json(solution_category_pattern(@category.reload))
      assert @category.description == nil
      assert_equal @category.portal_ids, old_portal_ids
    end

    def test_update_unavailable_category
      params = { name: Faker::Name.name, description: Faker::Lorem.paragraph }
      put :update, construct_params({id: 9999}, params)
      assert_response :missing
    end

    def test_update_category_visible_in
      setup_to_run
      old_name = @category.name
      params = { name: old_name, visible_in_portals: [@account.portal_ids.last] }
      put :update, construct_params({id: @category.id}, params)
      assert_response 200
      match_json(solution_category_pattern(@category.reload))
    end

    def test_update_category_without_main_portal
      setup_to_run
      main_portal = @account.main_portal.id
      portal = Portal.new({name: 'Sample Portal 2', account_id: @account.id, portal_url: ''})
      portal.save(validate: false)
      params = {
        name: Faker::Name.name,
        description: Faker::Lorem.paragraph,
        visible_in_portals: [portal.id]
      }
      put :update, construct_params({id: @category.id}, params)
      assert_response 200
      match_json(solution_category_pattern(@category.reload))
      assert_includes @category.portal_ids, main_portal
      assert_includes @category.portal_ids, portal.id
    end

    def test_update_category_description
      setup_to_run
      old_name = @category.name
      description = Faker::Lorem.paragraph
      params_hash = { name: old_name, description: description }
      put :update, construct_params({ id: @category.id }, params_hash)
      assert_response 200
      match_json(solution_category_pattern(@category.reload))
      assert @category.name == old_name
      assert @category.description == description
    end

    # delete category
    def test_delete_category
      setup_to_run
      delete :destroy, construct_params({id: @category.id})
      assert_response 204
    end

    def test_delete_unavailable_category
      delete :destroy, construct_params({id: 9999})
      assert_response 404
    end

    # default category exception cases
    def test_cannot_update_default_category
      setup_to_run
      params_hash = { description: Faker::Lorem.paragraph }
      put :update, construct_params({id: @default_category.id}, params_hash)
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:errors][0][:message], 'Default category cannot be modified/deleted.'
      assert_response 400
    end

    def test_delete_default_category
      setup_to_run
      delete :destroy, construct_params({ id: @default_category.id})
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:errors][0][:message], 'Default category cannot be modified/deleted.'
      assert_response 400
    end
  end
end
