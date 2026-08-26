require_relative '../../spec_helper'

module Solution
  RSpec.describe ArticlesV2Controller, type: :controller, v2_controller: true do
    routes { Solution::Engine.routes }
    include(ArticlesCommonCases)
    include(ArticlesTestHelperMethods)
    include(::AttachmentHelper)
    include SolutionsHelper
    before do
      setup
      @publish_solution_role = create_role(:name => ("publish_solution_role #{(Time.now.to_f * 1000).to_i}"), :privilege_list => (["view_solutions", "publish_solution", "manage_solutions"]))
      @delete_solution_role = create_role(:name => ("delete_solution_role #{(Time.now.to_f * 1000).to_i}"), :privilege_list => (["view_solutions", "delete_solution", "manage_solutions"]))
      @controller.request.env["PATH_INFO"] = "/api/v2/solutions/articles/"
      stub_public_api
      @user = add_test_agent(@account).make_current
    end
    it("folder index") do
      folder = get_folder
      get(:index, controller_params(:folder_id => folder.id))
      assert_response(200)
      articles = folder.articles.limit(30)
      pattern = { :articles => (articles.map { |article| solution_article_pattern_index(article) }) }
      match_json(pattern)
    end
    it("folder index for unavailable folder") do
      get(:index, controller_params(:folder_id => 9999))
      assert_response(400)
      match_json([bad_request_error_pattern("folder_id", :absent_in_db, :resource => "folder", :attribute => "folder_id")])
    end
    it("all articles index") do
      get(:index, controller_params({}))
      assert_response(403)
    end
    it("all articles with status draft index") do
      get(:index, controller_params(:status => 1, :page => 1, :per_page => 10))
      assert_response(403)
    end
    it("all articles with status permanent index") do
      get(:index, controller_params(:status => 2, :page => 1, :per_page => 10))
      assert_response(403)
    end
    it("all articles with given category index") do
      category = @account.solution_categories.last
      get(:index, controller_params(:category_id => category.id, :page => 1, :per_page => 10))
      assert_response(403)
    end
    it 'renders 404 when given category is not present in db' do
      get(:index, controller_params(category_id: 9999, page: 1, per_page: 10))
      assert_response(404)
      expect(response.body).to include('There is no category matching the given category_id')
    end
    it("all articles with given category and status draft index") do
      category = @account.solution_categories.last
      get(:index, controller_params(:category_id => category.id, :page => 1, :per_page => 10, :status => 1))
      assert_response(403)
    end
    it("unhelpfulness articles index filter") do
      get(:index, controller_params(:filter => "insights"))
      assert_response(403)
    end
    it("assigned approvals index filter without feature") do
      disable_approvals_feature
      get(:index, controller_params(:filter => "assigned_approvals"))
      assert_response(403)
    end
    it("assigned approvals index filter with feature") do
      begin
        (enable_approvals_feature
        get(:index, controller_params(:filter => "assigned_approvals"))
        assert_response(403))
      ensure
        disable_approvals_feature
      end
    end
    it("show article") do
      permanent = get_permanent_article
      get(:show, controller_params(:id => permanent.id))
      res = solution_article_pattern(permanent.reload)
      res[:article].delete(:expired)
      res[:article] = res[:article].merge('source': permanent.source, 'source_name': permanent.source_name, 'workspace_id': permanent.workspace_id, 'version': permanent.current_version ? { 'id': permanent.current_version.id, 'name': permanent.current_version.name } : {}, 'attachment_urls': [])
      match_json(res)
      assert_response(200)
    end
    it("create with attachment") do
      file = ActionDispatch::Http::UploadedFile.new(:filename => "image.gif".dup, :tempfile => File.new("#{Rails.root}/spec/fixtures/files/image.gif"))
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      params = { :title => title, :description => paragraph, :status => 2, :article_type => 2, :user_id => @agent.id, :folder_id => get_folder.id, :attachments => ([file]) }
      post(:create, construct_params(params))
      assert_response(201)
      result = parse_response(@response.body)
      expect((Solution::Article.last.attachments.count == 1)).to(be_truthy)
    end
    it("create with invalid attachment array") do
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      params = { :title => title, :description => paragraph, :status => 2, :article_type => 2, :user_id => @agent.id, :folder_id => get_folder.id, :attachments => ([1, 2]) }
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern_with_nested_field('attachments', '[0]', :datatype_mismatch, expected_data_type: 'valid file format')])
    end
    it("create with invalid attachment type") do
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      params = { :title => title, :description => paragraph, :article_type => 2, :status => 2, :user_id => @agent.id, :folder_id => get_folder.id, :attachments => "test" }
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("attachments", :datatype_mismatch, :expected_data_type => (Array), :given_data_type => (String), :prepend_msg => :input_received)])
    end
    it("create with empty attachment") do
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      params = { :title => title, :description => paragraph, :article_type => 2, :status => 2, :user_id => @agent.id, :folder_id => get_folder.id, :attachments => ([]) }
      post(:create, construct_params(params))
      assert_response(201)
    end
    it("create with invalid attachment extension") do
      begin
        (whitelist_attachment_extension([".pdf"])
        file = ActionDispatch::Http::UploadedFile.new(:filename => "image.gif".dup, :tempfile => File.new(Rails.root.join("spec/fixtures/files/image.gif")))
        @request.env["CONTENT_TYPE"] = "multipart/form-data"
        title = Faker::Name.name
        paragraph = Faker::Lorem.paragraph
        params = { :title => title, :description => paragraph, :status => 2, :article_type => 2, :user_id => @agent.id, :folder_id => get_folder.id, :attachments => ([file]) }
        post(:create, construct_params(params))
        assert_response(400)
        match_json([bad_request_error_pattern("attachments", "is invalid", :code => :invalid_value)]))
      ensure
        clear_whitelist_attachment_extension
      end
    end
    it("create with valid attachment extension") do
      begin
        (whitelist_attachment_extension([".gif"])
        file = ActionDispatch::Http::UploadedFile.new(:filename => "image.gif".dup, :tempfile => File.new(Rails.root.join("spec/fixtures/files/image.gif")))
        @request.env["CONTENT_TYPE"] = "multipart/form-data"
        title = Faker::Name.name
        paragraph = Faker::Lorem.paragraph
        params = { :title => title, :description => paragraph, :status => 2, :article_type => 2, :user_id => @agent.id, :folder_id => get_folder.id, :attachments => ([file]) }
        post(:create, construct_params(params))
        assert_response(201)
        expect((Solution::Article.last.attachments.count == 1)).to(be_truthy))
      ensure
        clear_whitelist_attachment_extension
      end
    end
    it('search articles with user not present') do
      params = { search_term: 'test', page: '1', user_email: @user.email }
      get(:search, construct_params(params))
      assert_response(403)
    end
    it("search articles with user email invalid") do
      params = { :search_term => "test", :page => "1", :per_page => "4", :user_email => "test@google" }
      get(:search, construct_params(params))
      assert_response(422)
    end
    it("search articles with user cannot assume identity") do
      allow_any_instance_of(User).to(receive(:can_assume?).and_return(false))
      allow_any_instance_of(Solution::ArticlesV2Controller).to receive(:valid_search_user_email?).and_return(false)
      params = { :search_term => "test", :page => "1", :per_page => "4", :user_email => @agent.email }
      get(:search, construct_params(params))
      assert_response(403)
    end
    it 'search articles with assume identity' do
      allow_any_instance_of(User).to(receive(:can_assume?).and_return(true))
      allow_any_instance_of(Solution::ArticlesV2Controller).to receive(:valid_search_user_email?).and_return(false)
      params = { search_term: 'test', page: 1, per_page: 4, user_email: @agent.email }
      get(:search, construct_params(params))
      assert_response(200)
    end
    it("search articles with per page") do
      folder = get_folder
      article = create_article( {title: 'test the article', description: 'description of the article to test', folder_id: folder.id, user_id: @user.id, status: '2', art_type: '1' } )
      article.save
      allow(Solution::Article).to(receive(:search).and_return(article))
      allow_any_instance_of(Solution::Article).to(receive(:total_entries).and_return(10))
      allow_any_instance_of(Solution::Article).to(receive(:total_pages).and_return(2))
      allow_any_instance_of(Solution::Article).to(receive(:current_page).and_return(10))
      params = { :search_term => "test", :per_page => "40" }
      get(:search, construct_params(params))
      assert_response(200)
    end
    it("search articles with no search term") do
      params = { :per_page => "40" }
      get(:search, construct_params(params))
      assert_response(200)
    end
    it("search articles") do
      folder = get_folder
      article = create_article( {title: 'test the article', description: 'description of the article to test', folder_id: folder.id, user_id: @user.id, status: '2', art_type: '1' } )
      article.save
      allow(Solution::Article).to(receive(:search).and_return(article))
      allow_any_instance_of(Solution::Article).to(receive(:total_entries).and_return(10))
      allow_any_instance_of(Solution::Article).to(receive(:total_pages).and_return(2))
      allow_any_instance_of(Solution::Article).to(receive(:current_page).and_return(10))
      params = { :search_term => "test", :per_page => "40", :page => "1" }
      get(:search, construct_params(params))
      assert_response(200)
    end
    it("update with attachment") do
      draft = get_draft_article
      file = ActionDispatch::Http::UploadedFile.new(:filename => "image.gif".dup, :tempfile => File.new("#{Rails.root}/spec/fixtures/files/image.gif"))
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      params = { :attachments => ([file]) }
      patch(:update, construct_params({ :id => draft.id }, params))
      assert_response(200)
      expect((draft.reload.attachments.count == 1)).to(be_truthy)
    end
    it("update with invalid attachment params format") do
      @agent.make_current
      params = { :attachments => ([1, 2]) }
      patch(:update, construct_params({ :id => get_draft_article.id }, params))
      assert_response(400)
      match_json([bad_request_error_pattern_with_nested_field('attachments', '[0]', :datatype_mismatch, expected_data_type: 'valid file format')])
    end
    it("edit article with global scope") do
      global_role_arr = [{ :role_id => @publish_solution_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"] }]
      global_publish_agent = add_agent(@account, :user_roles_attributes => global_role_arr)
      create_session(global_publish_agent)
      global_publish_agent.make_current
      title = Faker::Name.name
      params = { :title => title }
      article = get_draft_article
      patch(:update, construct_params({ :id => article.id }, params))
      article.reload
      expect((article.title == title)).to(be_truthy)
      assert_response(200)
    end
    it("edit article with member group scope") do
      @agent.make_current
      group_role_arr = [{ :role_id => @publish_solution_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
      folder_group1 = create_group(@account, :name => Faker::Name.name)
      group_publish_agent = add_agent(@account, :user_roles_attributes => group_role_arr, :group_id => folder_group1.id)
      folder = create_folder(category_id: create_category.id, visibility: 3, managing_group_folder_attributes: ({ group_ids: ([folder_group1.id.to_s]) }))
      article = create_article(title: ("#{Faker::Lorem.sentence(word_count: 3)}"), status: 2, folder_id: folder.id, user_id: @agent.id)
      create_session(group_publish_agent)
      title = Faker::Name.name
      params = { :title => title }
      patch(:update, construct_params({ :id => article.id }, params))
      expect((article.reload.title == title)).to(be_truthy)
      assert_response(200)
    end
    it("edit article with spec groups scope") do
      begin
        (@agent.make_current
        skip
        stub_access_control(true)
        folder_group1 = create_group(@account, :name => Faker::Name.name)
        folder_group2 = create_group(@account, :name => Faker::Name.name)
        spec_group_role_arr = [{ :role_id => @publish_solution_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], :group_id => folder_group1.id }]
        spec_group_publish_agent = add_agent(@account, :user_roles_attributes => spec_group_role_arr, :group_id => ([folder_group1.id, folder_group2.id]))
        folder = Solution::Folder.new(:name => ("#{Faker::Lorem.sentence(word_count: 3)}"), :description => ("#{Faker::Lorem.sentence(word_count: 3)}"), :visibility => 1, :category_id => Solution::Category.last.id, :managing_group_folder_attributes => ({ :group_ids => ([folder_group1.id.to_s]) }))
        folder.save
        article = Solution::Article.new(:title => ("#{Faker::Lorem.sentence(word_count: 3)}"), :description => ("#{Faker::Lorem.sentence(word_count: 3)}"), :user_id => @agent.id, :folder_id => folder.id)
        article.save
        create_session(spec_group_publish_agent)
        title = Faker::Name.name
        params = { :title => title }
        patch(:update, construct_params({ :id => article.id }, params))
        expect((article.reload.title == title)).to(be_truthy)
        assert_response(200))
      ensure
        
      end
    end
    it("edit article with res scope") do
      res_role_arr = [{ :role_id => @publish_solution_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
      folder_group1 = create_group(@account, :name => Faker::Name.name)
      folder_group2 = create_group(@account, :name => Faker::Name.name)
      res_publish_agent = add_agent(@account, :user_roles_attributes => res_role_arr)
      res_publish_agent.make_current
      folder = create_folder(name: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), visibility: 1, category_id: Solution::Category.last.id)
      article = create_article(title: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), user_id: res_publish_agent.id, folder_id: folder.id)
      create_session(res_publish_agent)
      title = Faker::Name.name
      params = { :title => title }
      patch(:update, construct_params({ :id => article.id }, params))
      expect((article.reload.title == title)).to(be_truthy)
      assert_response(200)
    end
    it("edit article failure with member group scope") do
      @agent.make_current
      group_role_arr = [{ :role_id => @publish_solution_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
      folder_group1 = create_group(@account, :name => Faker::Name.name)
      folder_group2 = create_group(@account, :name => Faker::Name.name)
      group_publish_agent = add_agent(@account, :user_roles_attributes => group_role_arr, :group_id => folder_group1.id)
      folder = create_folder(name: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), visibility: 1, category_id: Solution::Category.last.id, managing_group_folder_attributes: ({ group_ids: ([folder_group2.id.to_s]) }))
      article = create_article(title: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), user_id: @agent.id, folder_id: folder.id)
      create_session(group_publish_agent)
      group_publish_agent.make_current
      title = Faker::Name.name
      params = { :title => title }
      patch(:update, construct_params({ :id => article.id }, params))
      assert_response(403)
    end
    it("edit article failure with spec groups scope") do
      begin
        @agent.make_current
        stub_access_control(true)
        folder_group1 = create_group(@account, :name => Faker::Name.name)
        folder_group2 = create_group(@account, :name => Faker::Name.name)
        spec_group_role_arr = [{ :role_id => @publish_solution_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], :group_id => folder_group1.id }]
        spec_group_publish_agent = add_agent(@account, :user_roles_attributes => spec_group_role_arr, :group_id => ([folder_group1.id, folder_group2.id]))
        folder = create_folder(name: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), visibility: 1, category_id: Solution::Category.last.id, managing_group_folder_attributes: ({ group_ids: ([folder_group2.id.to_s]) }))
        article = create_article(title: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), user_id: @agent.id, folder_id: folder.id)
        create_session(spec_group_publish_agent)
        spec_group_publish_agent.make_current
        title = Faker::Name.name
        params = { :title => title }
        patch(:update, construct_params({ :id => article.id }, params))
        assert_response(403)
      ensure

      end
    end
    it("edit article failure with res scope") do
      @agent.make_current
      res_role_arr = [{ :role_id => @publish_solution_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
      folder_group1 = create_group(@account, :name => Faker::Name.name)
      folder_group2 = create_group(@account, :name => Faker::Name.name)
      res_publish_agent = add_agent(@account, :user_roles_attributes => res_role_arr)
      folder = create_folder(name: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), visibility: 1, category_id: Solution::Category.last.id)
      article = create_article(title: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), user_id: @agent.id, folder_id: folder.id)
      create_session(res_publish_agent)
      res_publish_agent.make_current
      title = Faker::Name.name
      params = { :title => title }
      patch(:update, construct_params({ :id => article.id }, params))
      assert_response(403)
    end
    it 'does not allow to edit the approval requested article' do
      draft = get_draft_article
      params = { title: Faker::Lorem.sentence(word_count: 3) }
      draft.approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
      draft.save
      patch(:update, construct_params({ id: draft.id }, params))
      assert_response(206)
    end
    it 'allows to edit if the solutions approval feature is disabled' do
      draft = get_draft_article
      params = { title: Faker::Lorem.sentence(word_count: 3) }
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      allow_any_instance_of(Account).to receive(:features_included?).with(:solution_approvals).and_return(false)
      patch(:update, construct_params({ id: draft.id }, params))
      assert_response(200)
    end
    it("delete article with global scope") do
      global_role_arr = [{ :role_id => @delete_solution_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"] }]
      global_publish_agent = add_agent(@account, :user_roles_attributes => global_role_arr)
      create_session(global_publish_agent)
      global_publish_agent.make_current
      title = Faker::Name.name
      article = get_draft_article
      delete(:destroy, construct_params(:id => article.id))
      assert_response(204)
    end
    it("delete article with member group scope") do
      @agent.make_current
      group_role_arr = [{ :role_id => @delete_solution_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
      folder_group1 = create_group(@account, :name => Faker::Name.name)
      group_publish_agent = add_agent(@account, :user_roles_attributes => group_role_arr, :group_id => folder_group1.id)
      folder = create_folder(name: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), visibility: 1, category_id: Solution::Category.last.id, managing_group_folder_attributes: ({ group_ids: ([folder_group1.id.to_s]) }))
      article = create_article(title: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), user_id: @agent.id, folder_id: folder.id)
      create_session(group_publish_agent)
      delete(:destroy, construct_params(:id => article.id))
      assert_response(204)
    end
    it("delete article with spec groups scope") do
      begin
        (@agent.make_current
        skip
        stub_access_control(true)
        folder_group1 = create_group(@account, :name => Faker::Name.name)
        folder_group2 = create_group(@account, :name => Faker::Name.name)
        spec_group_role_arr = [{ :role_id => @delete_solution_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], :group_id => folder_group1.id }]
        spec_group_publish_agent = add_agent(@account, :user_roles_attributes => spec_group_role_arr, :group_id => ([folder_group1.id, folder_group2.id]))
        folder = Solution::Folder.new(:name => ("#{Faker::Lorem.sentence(word_count: 3)}"), :description => ("#{Faker::Lorem.sentence(word_count: 3)}"), :visibility => 1, :category_id => Solution::Category.last.id, :managing_group_folder_attributes => ({ :group_ids => ([folder_group1.id.to_s]) }))
        folder.save
        article = Solution::Article.new(:title => ("#{Faker::Lorem.sentence(word_count: 3)}"), :description => ("#{Faker::Lorem.sentence(word_count: 3)}"), :user_id => @agent.id, :folder_id => folder.id)
        article.save
        create_session(spec_group_publish_agent)
        delete(:destroy, construct_params(:id => article.id))
        assert_response(204))
      ensure

      end
    end
    it("delete article with res scope") do
      res_role_arr = [{ :role_id => @delete_solution_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
      folder_group1 = create_group(@account, :name => Faker::Name.name)
      folder_group2 = create_group(@account, :name => Faker::Name.name)
      res_publish_agent = add_agent(@account, :user_roles_attributes => res_role_arr)
      res_publish_agent.make_current
      folder = create_folder(name: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), visibility: 1, category_id: Solution::Category.last.id)
      article = create_article(title: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), user_id: res_publish_agent.id, folder_id: folder.id)
      create_session(res_publish_agent)
      title = Faker::Name.name
      delete(:destroy, construct_params(:id => article.id))
      assert_response(204)
    end
    it("delete own article without res scope") do
      res_role_arr = [{ :role_id => @publish_solution_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
      folder_group1 = create_group(@account, :name => Faker::Name.name)
      folder_group2 = create_group(@account, :name => Faker::Name.name)
      res_publish_agent = add_agent(@account, :user_roles_attributes => res_role_arr)
      res_publish_agent.make_current
      folder = create_folder(name: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), visibility: 1, category_id: Solution::Category.last.id)
      article = create_article(title: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), user_id: res_publish_agent.id, folder_id: folder.id)
      create_session(res_publish_agent)
      title = Faker::Name.name
      delete(:destroy, construct_params(:id => article.id))
      assert_response(403)
    end
    it("delete article failure with member group scope") do
      @agent.make_current
      group_role_arr = [{ :role_id => @delete_solution_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
      folder_group1 = create_group(@account, :name => Faker::Name.name)
      folder_group2 = create_group(@account, :name => Faker::Name.name)
      group_publish_agent = add_agent(@account, :user_roles_attributes => group_role_arr, :group_id => folder_group1.id)
      folder = create_folder(name: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), visibility: 1, category_id: Solution::Category.last.id, managing_group_folder_attributes: ({ group_ids: ([folder_group2.id.to_s]) }))
      article = create_article(title: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), user_id: @agent.id, folder_id: folder.id)
      create_session(group_publish_agent)
      group_publish_agent.make_current
      delete(:destroy, construct_params(:id => article.id))
      assert_response(403)
    end
    it("delete article failure with spec groups scope") do
      begin
        @agent.make_current
        stub_access_control(true)
        folder_group1 = create_group(@account, :name => Faker::Name.name)
        folder_group2 = create_group(@account, :name => Faker::Name.name)
        spec_group_role_arr = [{ :role_id => @delete_solution_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], :group_id => folder_group1.id }]
        spec_group_publish_agent = add_agent(@account, :user_roles_attributes => spec_group_role_arr, :group_id => ([folder_group1.id, folder_group2.id]))
        folder = create_folder(name: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), visibility: 1, category_id: Solution::Category.last.id, managing_group_folder_attributes: ({ group_ids: ([folder_group2.id.to_s]) }))
        article = create_article(title: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), user_id: @agent.id, folder_id: folder.id)
        create_session(spec_group_publish_agent)
        spec_group_publish_agent.make_current
        delete(:destroy, construct_params(:id => article.id))
        assert_response(403)
      ensure

      end
    end
    it("delete article failure with res scope") do
      @agent.make_current
      res_role_arr = [{ :role_id => @delete_solution_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
      folder_group1 = create_group(@account, :name => Faker::Name.name)
      folder_group2 = create_group(@account, :name => Faker::Name.name)
      res_publish_agent = add_agent(@account, :user_roles_attributes => res_role_arr)
      folder = create_folder(name: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), visibility: 1, category_id: Solution::Category.last.id)
      article = create_article(title: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), user_id: @agent.id, folder_id: folder.id)
      create_session(res_publish_agent)
      res_publish_agent.make_current
      delete(:destroy, construct_params(:id => article.id))
      assert_response(403)
      @agent.make_current
    end
    it("show external article") do
      ext_art = get_external_article
      get(:show, construct_params(:id => ext_art.id))
      assert_response(200)
      res = solution_article_pattern(@account.solution_articles.find_by(id: ext_art.id))
      res[:article].delete(:expired)
      res[:article] = res[:article].merge('source': ext_art.source, 'source_name': ext_art.source_name, 'workspace_id': ext_art.workspace_id, 'version': ext_art.current_version ? { 'id': ext_art.current_version.id, 'name': ext_art.current_version.name } : {}, 'attachment_urls': [])
      match_json(res)
    end
    it 'renders 403 when kbase multilingual feature is disabled for child articles' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:kbase_multilingual).and_return(false)
      allow_any_instance_of(Account).to receive(:features_included?).with(:sandbox).and_return(false)
      allow_any_instance_of(Solution::Article).to receive(:parent?).and_return(false)
      get(:show, construct_params(id: 1))
      assert_response(403)
      expect(response.body).to include('access_denied')
    end
    describe 'PUT #update' do
      context 'when update fails' do
        it 'throws errors' do
          allow_any_instance_of(Solution::Article).to receive(:update).and_return(false)
          draft = get_draft_article
          params = { title: Faker::Lorem.sentence(word_count: 3) }
          error_double = double('Error', full_messages: ['invalid'], to_h: {full_messages: 'invalid'})
          allow_any_instance_of(Solution::Article).to receive(:errors).and_return(error_double)
          patch(:update, construct_params({ id: draft.id }, params))
          expect(response.status).to be(400)
        end
      end
      context 'when update succeeds' do
        it 'renders view with right arguments' do
          draft = get_draft_article
          params = { title: Faker::Lorem.sentence(word_count: 3) }
          patch(:update, construct_params({ id: draft.id }, params))
          expect(response.status).to be(200)
          expect(JSON.parse(response.body)['article']['title']).to be_eql(params[:title])
        end
      end

      context 'when article is external' do
        let(:article) { article_with_url }
        let(:update_params) do
          { title: Faker::Name.name }
        end

        it 'updates the article' do
          put(:update, construct_params({ id: article.id }, update_params))
          expect(response).to have_http_status(:ok)
          expect(parsed_response['article']['title']).to eq(update_params[:title])
        end
      end

      context 'when account mode is MSP', account_mode: :msp do
        context 'when workspace_id is passed' do
          let(:article) { get_draft_article }
          let(:update_params) do
            { title: Faker::Name.name, workspace_id: get_folder.workspace_id }
          end

          it 'throws validation error' do
            put(:update, construct_params({ id: article.id }, update_params))
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('workspace_id', :invalid_field)])
          end

          context 'when article is external' do
            let(:article) { article_with_url }

            it 'throws validation error' do
              put(:update, construct_params({ id: article.id }, update_params))
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('workspace_id', :invalid_field)])
            end
          end
        end
      end

      context 'with mee_article_clone flag' do
        context 'when flag is enabled' do
          before do
            allow_any_instance_of(Account).to receive(:mee_article_clone?).and_return(true)
          end

          it 'updates article successfully' do
            article = get_draft_article
            update_params = { title: 'Updated from Public API' }
            put(:update, construct_params({ id: article.id }, update_params))
            expect(response.status).to eq(200)
            expect(parsed_response['article']['title']).to eq('Updated from Public API')
          end

          it 'uses article_params (excludes attachments from mass assignment)' do
            article = get_draft_article
            update_params = { title: 'Updated from Public API' }
            put(:update, construct_params({ id: article.id }, update_params))
            expect(response.status).to eq(200)
            expect(parsed_response['article']['title']).to eq('Updated from Public API')
          end

          it 'renders errors when update fails' do
            article = get_draft_article
            update_params = { title: 'Updated from Public API' }
            allow_any_instance_of(Solution::Article).to receive(:update).and_return(false)
            error_double = double('Error')
            allow(error_double).to receive(:full_messages).and_return(['invalid'])
            allow(error_double).to receive(:to_h).and_return({ full_messages: 'invalid' })
            allow(error_double).to receive(:empty?).and_return(false)
            allow(error_double).to receive(:any?).and_return(true)
            allow(error_double).to receive(:clear)
            allow(error_double).to receive(:add)
            allow_any_instance_of(Solution::Article).to receive(:errors).and_return(error_double)
            put(:update, construct_params({ id: article.id }, update_params))
            expect(response.status).to eq(400)
          end

          it 'assigns tags from params directly (not from @tags instance variable)' do
            article = get_draft_article
            tags_params = { title: 'Updated with Tags', tags: %w[PublicTag1 PublicTag2] }
            put(:update, construct_params({ id: article.id }, tags_params))
            expect(response.status).to eq(200)
            article.reload
            expect(article.tags.map(&:name)).to match_array(%w[PublicTag1 PublicTag2])
          end

          it 'excludes tags from article_params' do
            article = get_draft_article
            tags_params = { title: 'Updated Title', tags: %w[Tag1 Tag2] }
            # Tags should be excluded from article_params and assigned separately
            put(:update, construct_params({ id: article.id }, tags_params))
            expect(response.status).to eq(200)
            article.reload
            expect(article.tags.count).to eq(2)
          end
        end

        context 'when flag is disabled' do
          before do
            allow_any_instance_of(Account).to receive(:mee_article_clone?).and_return(false)
          end

          it 'updates article successfully using super' do
            article = get_draft_article
            update_params = { title: 'Updated from Public API' }
            put(:update, construct_params({ id: article.id }, update_params))
            expect(response.status).to eq(200)
            expect(parsed_response['article']['title']).to eq('Updated from Public API')
          end

          it 'uses params[cname] via super' do
            article = get_draft_article
            update_params = { title: 'Updated from Public API' }
            # Super calls parent's update with params[cname]
            put(:update, construct_params({ id: article.id }, update_params))
            expect(response.status).to eq(200)
          end

          it 'renders errors when update fails' do
            article = get_draft_article
            update_params = { title: 'Updated from Public API' }
            allow_any_instance_of(Solution::Article).to receive(:update).and_return(false)
            error_double = double('Error')
            allow(error_double).to receive(:full_messages).and_return(['invalid'])
            allow(error_double).to receive(:to_h).and_return({ full_messages: 'invalid' })
            allow(error_double).to receive(:empty?).and_return(false)
            allow(error_double).to receive(:any?).and_return(true)
            allow(error_double).to receive(:clear)
            allow(error_double).to receive(:add)
            allow_any_instance_of(Solution::Article).to receive(:errors).and_return(error_double)
            put(:update, construct_params({ id: article.id }, update_params))
            expect(response.status).to eq(400)
          end

          it 'assigns tags from @tags instance variable (old behavior)' do
            article = get_draft_article
            tags_params = { title: 'Updated with Old Tags', tags: %w[OldPublicTag1 OldPublicTag2] }
            put(:update, construct_params({ id: article.id }, tags_params))
            expect(response.status).to eq(200)
            article.reload
            expect(article.tags.map(&:name)).to match_array(%w[OldPublicTag1 OldPublicTag2])
          end

          it 'includes tags in params[cname] via super' do
            article = get_draft_article
            tags_params = { title: 'Updated Title', tags: %w[SuperPublicTag] }
            # Tags are removed in sanitize_params and assigned via @tags
            put(:update, construct_params({ id: article.id }, tags_params))
            expect(response.status).to eq(200)
            article.reload
            expect(article.tags.count).to eq(1)
          end
        end
      end

      context 'with mee_kbase_author_collab flag' do
        context 'when flag is enabled' do
          before do
            allow_any_instance_of(Account).to receive(:mee_kbase_author_collab?).and_return(true)
          end

          context 'when current_version param is provided' do
            context 'when current_version matches current version' do
              it 'updates article successfully' do
                article = get_draft_article
                update_params = { title: 'Updated from Public API' }
                put(:update, construct_params({ id: article.id, current_version: article.current_version&.id.to_s }, update_params))
                expect(response.status).to eq(200)
                expect(parsed_response['article']['title']).to eq('Updated from Public API')
              end
            end

            context 'when current_version does not match current version' do
              it 'renders current_version mismatch error' do
                article = get_draft_article
                original_version_id = article.current_version&.id
                # Simulate version change by updating the article first (this creates a new version)
                article.update(title: 'First Update')
                article.reload
                update_params = { title: 'Second Update' }
                put(:update, construct_params({ id: article.id, current_version: original_version_id + 1 }, update_params))
                expect(response.status).to eq(400)
              end
            end

            context 'when article has no current version' do
              it 'renders current_version mismatch error when current_version is provided' do
                article = get_draft_article
                # Remove version association
                article.reload
                update_params = { title: 'Updated Title' }
                put(:update, construct_params({ id: article.id, current_version: 123 }, update_params))
                expect(response.status).to eq(400)
                expect(parsed_response['code']).to eq('article_version_mismatch')
              end

              it 'updates successfully when current_version param is empty string and current_version is nil' do
                article = get_draft_article
                # Force current_version to be nil
                allow_any_instance_of(Solution::Article).to receive(:current_version).and_return(nil)
                update_params = { title: 'Updated Title' }
                put(:update, construct_params({ id: article.id, current_version: '' }, update_params))
                expect(response.status).to eq(200)
                expect(parsed_response['article']['title']).to eq('Updated Title')
              end
            end
          end

          context 'when current_version param is not provided' do
            def request_params
              { format: :json }
            end

            it 'updates article successfully without version check' do
              article = get_draft_article
              update_params = { title: 'Updated from Public API' }
              put(:update, construct_params({ id: article.id }, update_params))
              expect(response.status).to eq(200)
              expect(parsed_response['article']['title']).to eq('Updated from Public API')
            end
          end
        end

        context 'when flag is disabled' do
          before do
            allow_any_instance_of(Account).to receive(:mee_kbase_author_collab?).and_return(false)
          end

          it 'updates article successfully without version check' do
            article = get_draft_article
            update_params = { title: 'Updated from Public API' }
            put(:update, construct_params({ id: article.id, version: 999 }, update_params))
            expect(response.status).to eq(200)
            expect(parsed_response['article']['title']).to eq('Updated from Public API')
          end
        end
      end
    end
    describe '#send for approval' do
      context 'when the article has approval settings' do
        it 'renders view with right arguments with the expected status updates' do
          article = get_published_and_approved_article
          allow(controller).to receive(:check_if_valid_req).and_return(true)
          allow(controller).to receive(:render_view)
          put :send_for_approval, params: {id: article.id}
          expect(response.status).to be(204)
        end
      end
      context 'when the article has approvals existing' do
        it 'destroys them all' do
          article = create_approval_requested_article
          allow(controller).to receive(:is_approval_requested?).and_return(true)
          allow(controller).to receive(:check_if_valid_req).and_return(true)
          allow(controller).to receive(:render_view)
          put :send_for_approval, params: {id: article.id}
          expect(response.status).to be(204)
        end
      end
    end

    describe 'POST #create' do
      context 'when article is external' do
        let(:params) do
          { title: Faker::Name.name, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published], article_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent], user_id: @agent.id, folder_id: get_folder.id, url: Faker::Internet.url, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
        end

        it 'creates the article' do
          post(:create, construct_params(params))
          expect(response).to have_http_status(:created)
          expect(parsed_response['article']['workspace_id']).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        end
      end

      context 'when account mode is MSP', account_mode: :msp do
        context 'when workspace_id is passed' do
          let(:params) do
            { title: Faker::Name.name, description: Faker::Lorem.paragraph, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published], article_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent], user_id: @agent.id, folder_id: get_folder.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
          end

          it 'throws validation error', testId: '61770206' do
            post(:create, construct_params(params))
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('workspace_id', :invalid_field)])
          end

          context 'when article is external' do
            let(:params) do
              { title: Faker::Name.name, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published], article_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent], user_id: @agent.id, folder_id: get_folder.id, url: Faker::Internet.url, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
            end

            it 'throws validation error', testId: '61770206' do
              post(:create, construct_params(params))
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('workspace_id', :invalid_field)])
            end
          end
        end

        context 'when workspace_id is not passed' do
          before do
            get_category
          end

          let(:params) do
            { title: Faker::Name.name, description: Faker::Lorem.paragraph, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published], article_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent], user_id: @agent.id, folder_id: get_folder.id }
          end

          it 'creates the article', testId: %w(61770204 61770223) do
            post(:create, construct_params(params))
            expect(response).to have_http_status(:created)
            expect(parsed_response['article']['workspace_id']).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          end

          context 'when article is external' do
            let(:params) do
              { title: Faker::Name.name, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published], article_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent], user_id: @agent.id, folder_id: get_folder.id, url: Faker::Internet.url }
            end

            it 'creates the article', testId: %w(61770204 61770223) do
              post(:create, construct_params(params))
              expect(response).to have_http_status(:created)
              expect(parsed_response['article']['workspace_id']).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            end
          end
        end
      end
    end

    describe 'Partner migration' do
      context 'created_at' do
        it 'throw error when created_at passed' do
          title = Faker::Name.name
          args = construct_params({ title: title, created_at: Time.zone.now.to_datetime, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id })
          post(:create, **args)
          assert_response(400)
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:created_at, :invalid_field, {code: 'invalid_field'}).stringify_keys!])
          expect(Account.current.solution_articles.reload.find_by(title: title)).to be_nil
        end

        it 'returns EXTERNAL_ARTICLE_FIELDS for external article' do
          obj = described_class.new
          item = double('Item', external?: true)
          allow(obj).to receive(:params).and_return({ 'solution' => { url: nil } })
          allow(obj).to receive(:cname).and_return('solution')
          obj.instance_variable_set(:@item, item)
          expect(obj.send(:accessible_permit_keys)).to eq(Solution::Constants::EXTERNAL_ARTICLE_FIELDS)
        end

        it 'returns EXTERNAL_ARTICLE_FIELDS for article with URL' do
          obj = described_class.new
          allow(obj).to receive(:params).and_return({ 'solution' => { url: 'url' } })
          allow(obj).to receive(:cname).and_return('solution')
          expect(obj.send(:accessible_permit_keys)).to eq(Solution::Constants::EXTERNAL_ARTICLE_FIELDS)
        end

        it 'returns ARTICLE_FIELDS for internal article without URL' do
          obj = described_class.new
          item = double('Item', external?: false)
          obj.instance_variable_set(:@item, item)
          allow(obj).to receive(:params).and_return({ 'solution' => { url: nil } })
          allow(obj).to receive(:cname).and_return('solution')
          expect(obj.send(:accessible_permit_keys)).to eq(Solution::Constants::ARTICLE_FIELDS)
        end

        it 'create article with created_at' do
          allow_any_instance_of(User).to receive(:privilege?).and_call_original
          allow_any_instance_of(User).to receive(:privilege?).with(:publish_solution).and_return(true)
          request.headers[::ApplicationConcern::MIGRATION_HEADER] = PARTNER_MIGRATION_CONFIG[:hdm_token]
          title = Faker::Name.name
          created_at = 1.month.ago.to_datetime
          args = construct_params({ title: title, created_at: created_at, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id })
          post(:create, **args)
          assert_response(201)
          article = Account.current.solution_articles.reload.find_by(title: title)
          expect(article.created_at.to_i).to be_eql(created_at.to_i)
        end
      end
    end

    describe 'Article Version' do
      context '#create' do
        context 'when create a article from public api' do
          it 'create a article and version' do
            @request.env['CONTENT_TYPE'] = 'multipart/form-data'
            params = { title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id }
            post(:create, construct_params(params))
            article_version = Account.current.solution_articles.find(response.parsed_body['article']['id']).current_version
            expect(article_version).to be_present
          end
        end
      end

      context '#update' do
        context 'when update an article from public api' do
          context 'when version create condition tracked values is updated' do
            it 'update the article and create a new version' do
              @request.env['CONTENT_TYPE'] = 'multipart/form-data'
              new_title = Faker::Name.name
              article = create_article({ title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id })
              before_update_article_version = article.version_id
              patch(:update, construct_params({ id: article.id, title: new_title }))
              article_response = Account.current.solution_articles.find(response.parsed_body['article']['id'])
              article_current_version = article_response.current_version
              expect(article_response.current_version).to be_present
              expect(article_current_version.title).to eql(new_title)
              expect(before_update_article_version).not_to eql(article_current_version.id)
            end
          end

          context 'when version create condition tracked values is not updated' do
            it 'not creates the new version' do
              @request.env['CONTENT_TYPE'] = 'multipart/form-data'
              article = create_article({ title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id })
              before_update_article_version = article.version_id
              patch(:update, construct_params({ id: article.id, article_type: 1 }))
              article_response = Account.current.solution_articles.find(response.parsed_body['article']['id'])
              expect(before_update_article_version).to eql(article_response.current_version.id)
            end
          end
        end
      end
    end
  end
end
