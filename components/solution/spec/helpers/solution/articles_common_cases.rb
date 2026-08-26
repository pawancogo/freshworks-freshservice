# frozen_string_literal: true

module Solution
  module ArticlesCommonCases

    def test_show_access_denied_for_requester
      @agent.make_current
      requester = add_new_user(@account)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(requester.single_access_token, 'X')
      get :show, controller_params(id: get_permanent_article.id)
      assert_response 403
      match_json(request_error_pattern(:access_denied))
    end

    def test_show_unavailable_article
      get :show, controller_params(id: 99999)
      assert_response :missing
    end

    # rubocop:disable Metrics/AbcSize
    def test_create_article
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      params = {title: title, description: paragraph, status: 1, article_type: 2, folder_id: get_folder.id, user_id: @agent.id }
      post :create, construct_params(params)
      assert_response 201
      match_json(solution_article_pattern(Solution::Article.last))
      article = Solution::Article.last
      assert article.title == title
      assert article.desc_un_html.strip == paragraph
      assert article.user_id == @agent.id
      assert article.status == 1
      assert article.art_type == 2
    end

    def test_create_article_with_html_content
      title = Faker::Name.name
      paragraph = "<h2 style=\"color: rgb(0, 0, 0); margin-top: 1em; margin-bottom: 0.25em; overflow: hidden; border-bottom-width: 1px; border-bottom-style: solid; border-bottom-color: rgb(170, 170, 170); font-family: 'Linux Libertine', Georgia, Times, serif, 'Helvetica Neue', Helvetica, Arial, sans-serif; line-height: 1.3;\">\n<span id=\"Etymology\">Etymology</span><span style=\"-webkit-user-select: none; font-size: small; font-weight: normal; margin-left: 1em; line-height: 1em; display: inline-block; white-space: nowrap; unicode-bidi: isolate; font-family: sans-serif, 'Helvetica Neue', Helvetica, Arial, sans-serif;\"><span style=\"margin-right: 0.25em; color: rgb(85, 85, 85);\">[</span><a href=\"https://en.wikipedia.org/w/index.php?title=Tamils&amp;action=edit&amp;section=1\" title=\"Edit section: Etymology\" style=\"color: rgb(11, 0, 128); background-image: none;\">edit</a><span style=\"margin-left: 0.25em; color: rgb(85, 85, 85);\">]</span></span>\n</h2>"
      params = {title: title, description: paragraph, status: 1, article_type: 2, folder_id: get_folder.id, user_id: @agent.id }
      post :create, construct_params(params)
      assert_response 201
      match_json(solution_article_pattern(Solution::Article.last))
      article = Solution::Article.last
      assert article.title == title
      assert article.description == paragraph
      assert article.user_id == @agent.id
      assert article.status == 1
      assert article.art_type == 2
    end
    # rubocop:enable Metrics/AbcSize

    def test_create_article_with_failure_in_db_save
      Solution::Article.any_instance.stubs(:save).returns(false)
      params = {title: 'Permanent article', description: 'test', status: 1, article_type: 2, user_id: @agent.id, folder_id: get_folder.id }
      post :create, construct_params(params)
      assert_response 500
    ensure
      Solution::Article.any_instance.unstub(:save)
    end

    def test_create_article_with_user_id
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      params = {title: title, description: paragraph, status: 1, article_type: 2, agent_id: @agent.id, folder_id: get_folder.id }
      post :create, construct_params(params)
      assert_response 400
      match_json([bad_request_error_pattern('agent_id', :invalid_field)])
    end

    # rubocop:disable Metrics/AbcSize
    def test_create_article_with_tags
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      params = {title: title, description: paragraph, status: 1, article_type: 2, tags: %w[tag1 tag2 tag2], user_id: @agent.id, folder_id: get_folder.id }
      post :create, construct_params(params)
      assert_response 201
      match_json(solution_article_pattern(Solution::Article.last))
      article = Solution::Article.last
      assert article.title == title
      assert article.desc_un_html.strip == paragraph
      assert article.user_id == @agent.id
      assert article.status == 1
      assert article.art_type == 2
      assert article.tags.map(&:name) == %w[tag1 tag2]
    end
    # rubocop:enable Metrics/AbcSize

    def test_create_article_without_params
      post :create, construct_params({})
      assert_response 400
      match_json([bad_request_error_pattern('title', :missing_field),
        bad_request_error_pattern('description', :missing_field),
        bad_request_error_pattern('status', :missing_field),
        bad_request_error_pattern('folder_id', :missing_field)])
    end

    def test_create_article_with_invalid_params
      params = { description: 1, title: 1, status: 'a', article_type: 'c', tags: 'a', folder_id: get_folder.id }
      post :create, construct_params(params)
      assert_response 400
      match_json([bad_request_error_pattern('status', :not_included, list: [1, 2].join(','), code: :invalid_value),
        bad_request_error_pattern('article_type', :not_included, list: [1, 2].join(','), code: :invalid_value),
        bad_request_error_pattern('description', :datatype_mismatch, code: :datatype_mismatch, expected_data_type: 'String', given_data_type: 'Integer', prepend_msg: :input_received),
        bad_request_error_pattern('tags', :datatype_mismatch, code: :datatype_mismatch, expected_data_type: 'Array', given_data_type: 'String', prepend_msg: :input_received),
        bad_request_error_pattern('title', :datatype_mismatch, code: :datatype_mismatch, expected_data_type: 'String', given_data_type: 'Integer', prepend_msg: :input_received)])
    end

    def test_create_article_with_invalid_status_article_type
      params = { description: '<b>aaaa</b>', title: 'Sample title', status: 3, article_type: 4, folder_id: get_folder.id }
      post :create, construct_params(params)
      assert_response 400
      match_json([bad_request_error_pattern('status', :not_included, list: [1, 2].join(',')),
        bad_request_error_pattern('article_type', :not_included, list: [1, 2].join(','))])
    end

    def test_create_article_with_title_exceeding_max_length
      title = 'a' * 260
      params = { description: '<b>aaaa</b>', title: title, status: 1, article_type: 1, folder_id: get_folder.id }
      post :create, construct_params(params)
      assert_response 400
      match_json([bad_request_error_pattern('title', :too_long_too_short, current_count: title.length, element_type: 'characters',
        max_count: Solution::Constants::TITLE_MAX_LENGTH, min_count: Solution::Constants::TITLE_MIN_LENGTH)])
    end

    def test_create_article_with_title_less_than_min_length
      title = 'aa'
      params = { description: '<b>aaaa</b>', title: title, status: 1, article_type: 1, folder_id: get_folder.id }
      post :create, construct_params(params)
      assert_response 400
      match_json([bad_request_error_pattern('title', :too_long_too_short, current_count: title.length, element_type: 'characters',
        max_count: Solution::Constants::TITLE_MAX_LENGTH, min_count: Solution::Constants::TITLE_MIN_LENGTH)])
    end

    def test_create_article_in_unavailable_folder
      params = { description: '<b>aaaa</b>', title: 'aaaa', status: 2, article_type: 1, user_id: @agent.id, folder_id: 123434 }
      post :create, construct_params(params)
      assert_response 400
      match_json([bad_request_error_pattern('folder_id', :absent_in_db, resource: 'folder', attribute: 'folder_id')])
    end

    def test_update_article
      @agent.make_current
      folder_id = get_folder_without_approval_settings.id
      draft_article = get_draft_article_without_approvals
      params = { title: 'new title after update', status: 2, user_id: @agent.id, folder_id: folder_id }
      patch :update, construct_params({ id: draft_article.id }, params)
      assert_response 200
      assert draft_article.reload.title == 'new title after update'
      assert draft_article.status == 2
      assert draft_article.user_id == @agent.id
      assert draft_article.folder_id == folder_id
    end

    def test_update_and_publish_a_draft
      @agent.make_current
      draft = get_draft_article_without_approvals
      params = { status: 2 }
      patch :update, construct_params({ id: draft.id }, params)
      assert_response 200
      assert draft.reload.status == 2
    end

    def test_update_draft_with_unavailable_agent_id
      @agent.make_current
      params = { user_id: 9999 }
      patch :update, construct_params({ id: get_permanent_article.id }, params)
      assert_response 400
      match_json([bad_request_error_pattern('user_id', I18n.t('solutions.errors.user_not_found'))])
    end

    def test_update_unavailable_article
      params = { title: 'new title' }
      patch :update, construct_params({ id: 9999 }, params)
      assert_response :missing
    end

    def test_update_article_type
      @agent.make_current
      draft = get_draft_article
      params = { article_type: 1 }
      patch :update, construct_params({ id: draft.id }, params)
      assert_response 200
      assert draft.reload.art_type == 1
    end

    def test_update_article_with_user_id_without_privilege
      @agent.make_current
      article = get_permanent_article
      User.any_instance.stubs(:privilege?).with(:publish_solution, article, options: { workspace_id: nil }).returns(false)
      params = { user_id: @agent.id }
      patch :update, construct_params({ id: article.id}, params)
      assert_response 403
      match_json(request_error_pattern(:access_denied))
    ensure
      User.any_instance.unstub(:privilege?)
    end

    def test_last_modified_user
      user = add_test_agent(@account)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials((user).single_access_token, 'X')
      article = @account.solution_articles.last
      patch :update, construct_params({ id:  article.id}, {title: "updating title - #{user.id}"})
      assert_response 200
      article.reload
      assert_equal article.title, "updating title - #{user.id}"
      assert_equal article.modified_by, user.id
    ensure
      user.destroy
    end

    # Delete article
    def test_delete_article
      @agent.make_current
      delete :destroy, construct_params({id: get_draft_article.id })
      assert_response 204
    end

    def test_delete_unavailable_article
      delete :destroy, construct_params({id: 9999 })
      assert_response :missing
    end

    def test_delete_without_delete_solution_but_owned_by
      skip()
      test_agent = add_test_agent(@account, {role: Role.find_by(name: 'Problem Manager').id})
      log_in(test_agent)
      @test_article = create_article( {title: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}",
        folder_id: @solution_folder.id, user_id: test_agent.id, status: '2', art_type: '1' } )
      delete :destroy, { id: @test_article.id, format: 'json'}
      expect(response).to be_successful
      @account.solution_articles.exists?(@test_article.id).should be false
    end

    # group scope
    # rubocop:disable Metrics/AbcSize
    def test_agent_with_group_scope_to_create_article_in_assigned_folder
      group_scope_setup
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials((@correct_group_agent).single_access_token, 'X')
      params = {title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 1, article_type: 2, folder_id: @correct_group_folder.id }
      post :create, construct_params(params)
      result = parse_response(@response.body).deep_symbolize_keys
      assert_response 201
      article = Solution::Article.last
      assert_equal result[:article][:title], article.title
      assert_equal result[:article][:description], article.description
      assert_equal result[:article][:user_id], article.user_id
      assert_equal result[:article][:status], article.status
      assert_equal result[:article][:article_type], article.art_type
    end

    def test_agent_with_group_scope_to_create_article_in_not_assigned_folder
      group_scope_setup
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials((@correct_group_agent).single_access_token, 'X')
      params = {title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 1, article_type: 2, folder_id: @incorrect_group_folder.id }
      post :create, construct_params(params)
      result = parse_response(@response.body).deep_symbolize_keys
      assert_response 403
      assert_equal result[:code], 'folder_access_denied'
      assert_equal result[:message], "User with id #{@correct_group_agent.id} does not have access to the folder with id #{@incorrect_group_folder.id}"
    end

    def test_agent_with_group_scope_to_update_article_in_assigned_folder
      group_scope_setup
      @correct_group_agent.make_current
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials((@correct_group_agent).single_access_token, 'X')
      params = {title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 1, art_type: 2, folder_id: @correct_group_folder.id, user_id: @correct_group_agent.id }
      article = Solution::Article.new(params)
      article.save
      params = { id: article.id, title: 'new title after update', status: 2, article_type: 1 }
      patch :update, construct_params(params)
      assert_response 200
      result = parse_response(@response.body).deep_symbolize_keys
      article.reload
      assert_equal result[:article][:title], article.title
      assert_equal result[:article][:status], article.status
      assert_equal result[:article][:article_type], article.art_type
    end
    # rubocop:enable Metrics/AbcSize

    # review_date
    def test_create_article_with_invalid_review_date
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      params = {title: title, description: paragraph, status: 1, article_type: 2, folder_id: get_folder.id, user_id: @agent.id, review_date: Time.now.year.to_s }
      post :create, construct_params(params)
      assert_response 400
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:errors][0][:message], "It should be a valid date in the 'combined date and time ISO8601' format"
    end

    def test_create_article_with_review_date_only_time
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      params = {title: title, description: paragraph, status: 1, article_type: 2, folder_id: get_folder.id, user_id: @agent.id, review_date: Time.now.to_s }
      post :create, construct_params(params)
      assert_response 400
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:errors][0][:message], "It should be a valid date in the 'combined date and time ISO8601' format"
    end

    def test_create_article_with_past_review_date
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      params = {title: title, description: paragraph, status: 1, article_type: 2, folder_id: get_folder.id, user_id: @agent.id, review_date: (Time.now.to_date - 5.days).to_s }
      post :create, construct_params(params)
      assert_response 400
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:errors][0][:message], I18n.t('solution.error_msg.article.past_date')
    end

    def test_create_article_with_empty_review_date
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      params = {title: title, description: paragraph, status: 1, article_type: 2, folder_id: get_folder.id, user_id: @agent.id, review_date: '' }
      post :create, construct_params(params)
      assert_response 201
      match_json(solution_article_pattern(Solution::Article.last))
    end

    def test_create_article_with_review_date
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      params = {title: title, description: paragraph, status: 1, article_type: 2, folder_id: get_folder.id, user_id: @agent.id, review_date: (Time.now.to_date + 5.days).to_s }
      post :create, construct_params(params)
      assert_response 201
      match_json(solution_article_pattern(Solution::Article.last))
    end

    # rubocop:disable Metrics/AbcSize
    def test_create_article_with_review_date_and_check_webhook
      params = {title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, folder_id: get_folder.id, user_id: @agent.id, review_date: (Time.now.to_date + 5.days).to_s }
      post :create, construct_params(params)
      assert_response 201
      article = @account.solution_articles.last
      assert_equal article.status, 2
      assert_equal article.review_date.to_date, params[:review_date].to_date
      assert_nil article.modified_by, nil
      article.remind!
      article.reload
      assert_equal article.status, 1
      assert_nil article.additional_data[:review_date], nil
      assert_nil article.modified_by, nil
    end
    # rubocop:enable Metrics/AbcSize

    def test_create_article_with_review_and_check_enque_job
      Sidekiq::Testing.disable! do
        queue = Sidekiq::Queue.new('task_remainders')
        initial_size = queue.size
        title = Faker::Name.name
        paragraph = Faker::Lorem.paragraph
        params = {title: title, description: paragraph, status: 2, article_type: 2, folder_id: get_folder.id, user_id: @agent.id, review_date: (Time.now.to_date + 5.days).to_s }
        post :create, construct_params(params)
        assert_response 201
        assert_equal (queue.size - initial_size), 1
        match_json(solution_article_pattern(Solution::Article.last))
      end
    end

    def test_update_article_review_date_to_empty
      @agent.make_current
      article = get_article_with_review_date
      params = {id: article.id, review_date: '' }
      patch :update, construct_params(params)
      assert_response 200
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_nil response_data[:article][:review_date], nil
    end

    def test_update_article_empty_to_review_date
      @agent.make_current
      article = get_permanent_article
      params = {id: article.id, review_date: (Time.now.to_date + 5.days).to_s }
      put :update, construct_params(params)
      assert_response 200
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:article][:review_date].to_date.to_s, params[:review_date]
    end

    # Article test with keywords
    def test_create_art_with_keywords_invalid_data_type
      params = {keywords: 'sample test', title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 1, folder_id: get_folder.id, user_id: @agent.id }
      post :create, construct_params(params)
      assert_response 400
      match_json([bad_request_error_pattern('keywords', :datatype_mismatch, code: :datatype_mismatch, expected_data_type: 'Array', given_data_type: 'String', prepend_msg: :input_received)])
    end

    def test_create_art_with_keywords_less_than_min_length
      keywords = %w[A]
      params = {keywords: keywords, title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 1, folder_id: get_folder.id, user_id: @agent.id }
      post :create, construct_params(params)
      assert_response 400
      match_json([bad_request_error_pattern('keywords', :too_long_too_short, current_count: keywords.first.length, element_type: 'characters',
        max_count: Solution::Constants::KEYWORD_MAX_LENGTH, min_count: Solution::Constants::KEYWORD_MIN_LENGTH)])
    end

    def test_create_art_with_keywords_greater_than_max_length
      keywords = ['KB' * 50]
      params = {keywords: keywords, title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 1, folder_id: get_folder.id, user_id: @agent.id }
      post :create, construct_params(params)
      assert_response 400
      match_json([bad_request_error_pattern('keywords', :too_long_too_short, current_count: keywords.first.length, element_type: 'characters',
        max_count: Solution::Constants::KEYWORD_MAX_LENGTH, min_count: Solution::Constants::KEYWORD_MIN_LENGTH)])
    end

    def test_create_art_with_keywords_greater_than_max_count
      keywords = %w[KB2.0] * 51
      params = {keywords: keywords, title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 1, folder_id: get_folder.id, user_id: @agent.id }
      post :create, construct_params(params)
      assert_response 400
      match_json([bad_request_error_pattern('keywords', :too_long, current_count: keywords.length, element_type: I18n.t('solution.error_msg.article.keywords'),
        max_count: Solution::Constants::KEYWORDS_MAX_COUNT)])
    end

    def test_create_art_with_keywords
      params = {keywords: %w[hardware not working laptop not working], title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 1, folder_id: get_folder.id, user_id: @agent.id }
      post :create, construct_params(params)
      assert_response 201
      response_data = parse_response(response.body).deep_symbolize_keys
      assert_equal response_data[:article][:keywords], @account.solution_articles.last.keywords
    end

    def test_update_art_with_keywords
      @agent.make_current
      article = get_article_with_keywords
      new_keywords = article.keywords + ['macbook pro laptop', 'Dell laptop']
      put :update, construct_params({ id: article.id, keywords: new_keywords})
      assert_response 200
      assert_equal article.reload.keywords, new_keywords
    end

    def test_update_art_with_empty_keywords
      @agent.make_current
      article = get_article_with_keywords
      put :update, construct_params({ id: article.id, keywords: []})
      assert_response 200
      assert_equal article.reload.keywords, []
    end

    # external article test cases
    def test_create_external_article_with_valid_params
      title = Faker::Name.name
      url = 'https://en.wikipedia.org/wiki/English_Wikipedia'
      params = { title: title, folder_id: get_folder.id, user_id: @agent.id, url: url }
      post :create, construct_params(params)
      assert_response 201
      match_json(solution_article_pattern(Solution::Article.last))
      article = Solution::Article.last
      assert article.url == url
    end

    def test_create_external_article_with_invalid_params
      title = Faker::Name.name
      url = 'https://en.wikipedia.org/wiki/English_Wikipedia'
      paragraph = Faker::Lorem.paragraph
      params = { title: title, description: paragraph, folder_id: get_folder.id, user_id: @agent.id, url: url, attachments: [123], review_date: 123, remarks: 'test' }
      post :create, construct_params(params)
      assert_response 400
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern('description', :invalid_field, message: 'Unexpected/invalid field in request'),
        bad_request_error_pattern('attachments', :invalid_field, message: 'Unexpected/invalid field in request'),
        bad_request_error_pattern('review_date', :invalid_field, message: 'Unexpected/invalid field in request'),
        bad_request_error_pattern('remarks', :invalid_field, message: 'Unexpected/invalid field in request')])
    end

    def test_create_external_article_with_invalid_url
      title = Faker::Name.name
      url = 1234
      params = { title: title, folder_id: get_folder.id, user_id: @agent.id, url: url }
      post :create, construct_params(params)
      assert_response 400
      match_json([bad_request_error_pattern('url', 'The value provided is of type Integer.is invalid', code: 'invalid_value')])
    end

    def test_create_external_article_with_status_draft
      url = 'https://en.wikipedia.org/wiki/English_Wikipedia'
      params = { title: Faker::Name.name, folder_id: get_folder.id, user_id: @agent.id, url: url, status: 1}
      post :create, construct_params(params)
      assert_response 400
      result = parse_response(@response.body)
      assert_equal result['errors'][0]['message'], 'Cannot set status of external article as draft'
    end

    def test_update_external_article_url
      @agent.make_current
      ext_art = get_external_article
      params = {id: ext_art.id, url: 'https://support.freshservice.com/support/solutions/articles'}
      put :update, construct_params(params)
      assert_response 200
      assert_equal ext_art.reload.url, params[:url]
    end

    def test_delete_external_article
      @agent.make_current
      ext_art = get_external_article
      delete :destroy, construct_params({id: ext_art.id})
      assert_response 204
    end

    # def test_convert_normal_article_to_external_article
    #   TODO :Code bug : will add test once bug gets fixed
    # end

    # approval test cases
    # rubocop:disable Metrics/AbcSize
    def test_send_for_approval_draft_article
      enable_approvals_feature
      article = get_draft_article_with_approvals
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials((article.user).single_access_token, 'X')
      put :send_for_approval, construct_params({id: article.id}, {})
      assert_response 200
      article.reload
      approval = article.approvals.first
      assert_equal article.approval_status, 0
      assert_equal article.approvals.size, 1
      assert_equal approval.member_id, article.folder.approval_settings[:approver_ids][0]
      assert_equal approval.user_id, article.user_id
    ensure
      disable_approvals_feature
    end
    # rubocop:enable Metrics/AbcSize

    def test_send_for_approval_published_article
      enable_approvals_feature
      article = get_published_article_with_approvals
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials((article.user).single_access_token, 'X')
      put :send_for_approval, construct_params({id: article.id}, {})
      assert_response 403
      result = parse_response(response.body)
      assert_equal result['code'], 'should_not_be_published_article'
      assert_equal result['message'], 'Published article cannot be sent for approval.'
    ensure
      disable_approvals_feature
    end

    def test_send_for_approval_who_is_not_article_author
      enable_approvals_feature
      article = get_draft_article_with_approvals
      put :send_for_approval, construct_params({id: article.id}, {})
      assert_response 403
      result = parse_response(response.body)
      assert_equal result['code'], 'not_owner_of_article'
      assert_equal result['message'], 'Only article author can send article for approval.'
    ensure
      disable_approvals_feature
    end

    def test_send_for_approval_without_approval_settings
      @agent.make_current
      enable_approvals_feature
      article = get_draft_article_without_approvals
      patch :send_for_approval, construct_params({id: article.id}, {})
      assert_response 403
      result = parse_response(response.body)
      assert_equal result['code'], 'cannot_send_article_for_approval'
      assert_equal result['message'], 'Article without approval settings cannot be sent for approval.'
    ensure
      disable_approvals_feature
    end

    def test_send_for_approval_external_article
      enable_approvals_feature
      @agent.make_current
      ext_art = get_external_article
      put :send_for_approval, construct_params({id: ext_art.id}, {})
      assert_response 403
      result = parse_response(@response.body)
      assert_equal result['code'], 'cannot_send_external_articles_for_approval'
      assert_equal result['message'], 'External articles cannot be sent for approval.'
    ensure
      disable_approvals_feature
      User.reset_current
    end

    def test_send_for_approval_for_article_in_approval_requested_state
      enable_approvals_feature
      article = get_draft_article_with_approvals
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials((article.user).single_access_token, 'X')
      put :send_for_approval, construct_params({id: article.id}, {})
      assert_response 200
      article.reload
      assert_equal article.approval_status, 0
      put :send_for_approval, construct_params({id: article.id}, {})
      assert_response 206
      result = parse_response(@response.body)
      assert_equal result['message'], 'Articles in awaiting approval status cannot be edited.'
      assert_equal result['code'], 'cannot_edit_approval_requested_article'
    ensure
      disable_approvals_feature
    end

    def test_send_for_approval_unavailable_article
      enable_approvals_feature
      patch :send_for_approval, construct_params({id: 121221}, {})
      assert_response 404
    ensure
      disable_approvals_feature
    end

    def test_article_status_should_not_change_if_requester_like
      enable_approvals_feature
      article = get_published_and_approved_article
      like = article.thumbs_up
      requester = add_new_user(@account)
      requester.make_current
      article.thumbs_up = like + 1
      article.save
      article.reload
      assert_equal article.status, 2
      assert_equal article.thumbs_up, like + 1
      assert_nil article.modified_by, nil
    ensure
      disable_approvals_feature
      User.reset_current
    end

    def test_article_status_should_not_change_if_requester_dislike
      enable_approvals_feature
      article = get_published_and_approved_article
      dislike = article.thumbs_down
      requester = add_new_user(@account)
      requester.make_current
      article.thumbs_down = dislike + 1
      article.save
      article.reload
      assert_equal article.status, 2
      assert_equal article.thumbs_down, dislike + 1
      assert_nil article.modified_by, nil
    ensure
      disable_approvals_feature
      User.reset_current
    end
  end
end
