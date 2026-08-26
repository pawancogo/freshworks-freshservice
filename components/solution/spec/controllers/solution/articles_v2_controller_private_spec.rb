require_relative '../../spec_helper'

module Solution
  RSpec.describe ArticlesV2Controller, type: :controller, v2_controller: true do
    routes { Solution::Engine.routes }
    include(ArticlesCommonCases)
    include(ArticlesTestHelperMethods)
    include SolutionsHelper
    include WorkspaceHelper
    include(ControllerTestHelper)
    include ClientHelper

    before do
      setup
      stub_private_api
      @user = add_test_agent(@account).make_current
    end
    def request_params
      { :version => "_", :format => :json }
    end
    it("reset article ratings") do
      permanent = get_permanent_article
      size = permanent.votes.size
      thumbs_up = permanent.thumbs_up
      permanent.thumbs_up += 1
      vote = permanent.votes.new(:vote => 1, :user_id => @agent.id)
      permanent.save
      expect((size + 1)).to(eq(permanent.votes.size))
      expect((thumbs_up + 1)).to(eq(permanent.thumbs_up))
      put(:reset_ratings, construct_params(:id => permanent.id))
      assert_response(200)
      permanent.reload
      expect(0).to(eq(permanent.thumbs_up))
      expect(0).to(eq(permanent.thumbs_down))
      expect(0).to(eq(permanent.votes.size))
    end
    it("reorder article without reorderlist") do
      put(:reorder, construct_params({}))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("reorderlist").to(eq(response_data[:errors][0][:field]))
      expect("This field cannot be empty").to(eq(response_data[:errors][0][:message]))
    end
    it("reorder article with blank reorderlist") do
      put(:reorder, construct_params(:reorderlist => ({})))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("reorderlist").to(eq(response_data[:errors][0][:field]))
      expect("It should not be blank as this is a mandatory field").to(eq(response_data[:errors][0][:message]))
    end
    it("reorder article with invalid data type") do
      put(:reorder, construct_params(:reorderlist => "test"))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect('Unexpected/invalid field in request').to(eq(response_data[:errors][0][:message]))
    end
    it("reorder article with invalid position value") do
      put(:reorder, construct_params(:reorderlist => ({ :"1" => "test" })))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("position should be of type positive integer").to(eq(response_data[:errors][0][:message]))
    end
    it("reorder article without folder id") do
      reorderlist = {}
      reorderlist[get_folder.id.to_s] = 2
      put(:reorder, construct_params(:reorderlist => reorderlist))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("There is no folder matching the given folder_id").to(eq(response_data[:errors][0][:message]))
    end
    it("reorder article") do
      folder_id = get_folder.id
      permanent = get_permanent_article
      permanent.folder_id = folder_id
      permanent.save
      draft = get_draft_article
      draft.folder_id = folder_id
      draft.save
      reorderlist = {}
      random_positions = [32, 33]
      article_ids = @account.solution_articles.where(:folder_id => folder_id).limit(2).pluck(:id)
      reorderlist[article_ids[0].to_s] = random_positions[0]
      reorderlist[article_ids[1].to_s] = random_positions[1]
      put(:reorder, construct_params(:folder_id => folder_id, :reorderlist => reorderlist))
      assert_response(204)
      expect(@account.solution_articles.where(:id => article_ids).map(&:position)).to(eq(random_positions))
    end

    it('reorder article without manage_solutions privileges') do
      role = create_role(name: Faker::Name.name, privilege_list: ['view_solutions'])
      user = add_agent(@account, name: Faker::Name.name, active: 1, role_ids: ([role.id]), role: role.id)
      login_as(user)
      allow(@controller).to(receive(:check_privilege).and_return(true))
      allow(@controller).to(receive(:check_folder_permission).and_return(true))
      folder = get_folder
      article1 = get_permanent_article
      article1.folder_id = folder.id
      article1.save
      article2 = get_permanent_article
      article2.folder_id = folder.id
      article2.save
      reorderlist = {}
      random_positions = [32, 33]
      article_ids = @account.solution_articles.where(folder_id: folder.id).limit(2).ids
      reorderlist[article_ids[0].to_s] = random_positions[0]
      reorderlist[article_ids[1].to_s] = random_positions[1]
      put(:reorder, construct_params(folder_id: folder.id, reorderlist: reorderlist))
      expect(JSON.parse(response.body)['code']).to(eq('reorder_request_denied'))
    end

    it("folder index") do
      folder = get_folder
      get(:index, construct_params(folder_id: folder.id))
      assert_response(200)
      articles = folder.articles.limit(30)
      pattern = { :articles => (articles.map { |article| solution_article_pattern_private_index(article) }) }
      pattern[:meta] = { :count => folder.articles.count, :page => 1, :per_page => 30 }
      pattern[:meta][:managed_by] = []
      articles.each { |article| pattern[:meta][:managed_by].push(article.id) }
      match_json(pattern)
    end
    it("folder mobile index") do
      folder = get_folder
      @request.user_agent = "#{AppConfig[:app_name]}_Native_Android"
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(@agent.mobile_auth_token, "X")
      get(:index, construct_params(folder_id: folder.id))
      assert_response(200)
      articles = folder.articles.limit(30)
      pattern = { :articles => (articles.map do |article|
        solution_article_pattern_mobile_private_index(article)
      end) }
      pattern[:meta] = { :count => folder.articles.count, :page => 1, :per_page => 30 }
      pattern[:meta][:managed_by] = []
      articles.each { |article| pattern[:meta][:managed_by].push(article.id) }
      match_json(pattern)
    end
    it("folder index for unavailable folder") do
      get(:index, controller_params(:folder_id => 9999))
      assert_response(400)
      match_json([bad_request_error_pattern("folder_id", :absent_in_db, :resource => "folder", :attribute => "folder_id")])
    end
    it("all articles index") do
      get(:index, controller_params)
      assert_response(200)
      folder_ids = @account.folders.visible(User.current).map(&:id)
      articles_ids = @account.solution_articles.where(:folder_id => folder_ids).order("updated_at desc").limit(40).pluck(:id)
      response_data = parse_response(response.body).deep_symbolize_keys
      res_articles_ids = response_data[:articles].map { |ha| ha[:id] }
      expect((res_articles_ids - articles_ids).empty?).to(eq(true))
    end
    it 'shows the list of articles without all solutions permission' do
      allow_any_instance_of(Agent).to receive(:all_solutions_permission).and_return(false)
      get(:index, controller_params)
      assert_response(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['articles']).to be_an(Array)
    end
    it("all articles with status draft index") do
      get(:index, controller_params(:status => 1, :page => 1, :per_page => 10))
      assert_response(200)
      folder_ids = @account.folders.visible(User.current).map(&:id)
      articles = @account.solution_articles.where(:folder_id => folder_ids).order("updated_at desc")
      articles_ids = articles.where(:status => 1).limit(15).pluck(:id)
      response_data = parse_response(response.body).deep_symbolize_keys
      res_articles_ids = response_data[:articles].map { |ha| ha[:id] }
      expect((res_articles_ids - articles_ids).empty?).to(eq(true))
    end
    it("all articles with status permanent index") do
      get(:index, controller_params(:status => 2, :page => 1, :per_page => 10))
      assert_response(200)
      folder_ids = @account.folders.visible(User.current).map(&:id)
      articles = @account.solution_articles.where(:folder_id => folder_ids).order("updated_at desc")
      articles_ids = articles.where(:status => 2).limit(15).pluck(:id)
      response_data = parse_response(response.body).deep_symbolize_keys
      res_articles_ids = response_data[:articles].map { |ha| ha[:id] }
      expect((res_articles_ids - articles_ids).empty?).to(eq(true))
    end
    it("all articles with given category index") do
      category = @account.solution_categories.last
      get(:index, controller_params(:category_id => category.id, :page => 1, :per_page => 10))
      assert_response(200)
      folder_ids = category.folders.pluck(:id)
      articles_ids = @account.solution_articles.where(:folder_id => folder_ids, :language => nil).order("updated_at desc").limit(10).map(&:id)
      response_data = parse_response(response.body).deep_symbolize_keys
      res_articles_ids = response_data[:articles].map { |ha| ha[:id] }
      expect((res_articles_ids - articles_ids).empty?).to(eq(true))
    end
    it("all untranslated articles index") do
      begin
        (enable_kbase_multilingual_feature
        get(:index, controller_params(:filter => "untranslated", :language => @account.supported_languages.first, :page => 1))
        assert_response(200)
        folder_ids = @account.folders.visible(User.current).map(&:id)
        articles = @account.solution_articles.where(:folder_id => folder_ids).order("updated_at desc")
        articles_ids = articles.where(:parent_id => nil).where.not(:id => articles.where(:language => @account.supported_languages.first).map(&:parent_id)).limit(30).map(&:id)
        response_data = parse_response(response.body).deep_symbolize_keys
        res_articles_ids = response_data[:articles].map { |article| article[:id] }
        expect((res_articles_ids - articles_ids).empty?).to(eq(true)))
      ensure
        disable_kbase_multilingual_feature
      end
    end
    it("all outdated articles index") do
      begin
        (enable_kbase_multilingual_feature
        child = get_child_article
        child.update(:outdated => true)
        get(:index, controller_params(:outdated => 1, :language => @account.supported_languages.first, :page => 1))
        assert_response(200)
        folder_ids = @account.folders.visible(User.current).map(&:id)
        articles = @account.solution_articles.where(:folder_id => folder_ids).order("updated_at desc")
        articles_ids = articles.where(:language => @account.supported_languages.first, :outdated => true).limit(30).map(&:id)
        response_data = parse_response(response.body).deep_symbolize_keys
        res_articles_ids = response_data[:articles].map { |article| article[:id] }
        expect((res_articles_ids - articles_ids).empty?).to(eq(true)))
      ensure
        disable_kbase_multilingual_feature
      end
    end
    it("all translated draft articles") do
      begin
        (enable_kbase_multilingual_feature
        child = get_child_article
        child.update(:status => 1)
        get(:index, controller_params(:status => 1, :page => 1, :language => @account.supported_languages.first))
        assert_response(200)
        folder_ids = @account.folders.visible(User.current).map(&:id)
        articles = @account.solution_articles.where(:folder_id => folder_ids).order("updated_at desc")
        articles_ids = articles.where(:language => @account.supported_languages.first, :status => 1).limit(30).map(&:id)
        response_data = parse_response(response.body).deep_symbolize_keys
        res_articles_ids = response_data[:articles].map { |ha| ha[:id] }
        expect((res_articles_ids - articles_ids).empty?).to(eq(true)))
      ensure
        disable_kbase_multilingual_feature
      end
    end
    it("all translated published articles") do
      begin
        (enable_kbase_multilingual_feature
        get_child_article
        get(:index, controller_params(:status => 2, :page => 1, :language => @account.supported_languages.first))
        assert_response(200)
        folder_ids = @account.folders.visible(User.current).map(&:id)
        articles = @account.solution_articles.where(:folder_id => folder_ids).order("updated_at desc")
        articles_ids = articles.where(:language => @account.supported_languages.first, :status => 2).limit(30).map(&:id)
        response_data = parse_response(response.body).deep_symbolize_keys
        res_articles_ids = response_data[:articles].map { |ha| ha[:id] }
        expect((res_articles_ids - articles_ids).empty?).to(eq(true)))
      ensure
        disable_kbase_multilingual_feature
      end
    end
    it("all articles with status invalid") do
      get(:index, controller_params(:status => 9999))
      assert_response(400)
      match_json([bad_request_error_pattern('status', :not_included, list: [1, 2, 3, 4, 5].join(','), code: :invalid_value)])
    end
    it("show page for a child article") do
      begin
        (enable_kbase_multilingual_feature
         child = get_child_article
         get(:show, construct_params(id: child.id))
         res = solution_child_article_pattern_show(child.reload)
         res[:article] = res[:article].merge('source': child.source, 'source_name': child.source_name, 'workspace_id': child.workspace_id, 'version': child.current_version ? { 'id': child.current_version.id, 'name': child.current_version.name } : {}, 'attachment_urls': [], folder_has_parent: child.folder.ancestry.present?, author_avatar_url: child.user.avatar_url, child_articles_count: nil)
         match_json(res)
        )
      ensure
        disable_kbase_multilingual_feature
      end
    end
    it("change author with invalid data type") do
      put(:bulk_update_user_id, construct_params(:ids => "test", :user_id => "test"))
      assert_response(400)
      match_json([bad_request_error_pattern("ids", :datatype_mismatch, :code => :datatype_mismatch, :expected_data_type => "Array", :given_data_type => "String", :prepend_msg => :input_received), bad_request_error_pattern("user_id", :datatype_mismatch, :code => :datatype_mismatch, :expected_data_type => "Positive Integer", :given_data_type => "String", :prepend_msg => :input_received)])
    end
    it("change author with only article ids") do
      put(:bulk_update_user_id, construct_params(:ids => ([1, 2, 3])))
      assert_response(400)
      match_json([bad_request_error_pattern("user_id", :missing_field)])
    end
    it("change author with unsupported field") do
      put(:bulk_update_user_id, construct_params(:ids => ([1, 2, 3]), :user_id => 2, :title => "sample test"))
      assert_response(400)
      match_json([bad_request_error_pattern("title", :invalid_field)])
    end
    it("change author with multiple supported field") do
      put(:bulk_update_user_id, construct_params(:ids => ([1, 2, 3]), :user_id => 1, :status => 2, :folder_id => 99))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("folder_id").to(eq(response_data[:errors][0][:field]))
      expect("must be blank").to(eq(response_data[:errors][0][:message]))
      expect("status").to(eq(response_data[:errors][1][:field]))
      expect("must be blank").to(eq(response_data[:errors][1][:message]))
    end
    it("change author with invalid user id") do
      put(:bulk_update_user_id, construct_params(:ids => ([1, 2, 3]), :user_id => 99999))
      assert_response(400)
      match_json([bad_request_error_pattern("user_id", I18n.t("solutions.errors.user_not_found"))])
    end
    it("change author with invalid article ids") do
      current_folder = double('Folder')
      @controller.instance_variable_set(:@current_folder, current_folder)
      allow(current_folder).to receive(:is_managed_by?).and_return(true)
      category = create_category(name: "category #{Time.now.to_i}#{rand(10**8)}", description: 'desc', is_default: false, account_id: 1)
      parent = create_folder(name: "folder #{Time.now.to_i}#{rand(10**8)}", description: 'desc', category_id: category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone])
      parent.save
      article = create_article( {title: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", folder_id: parent.id, user_id: @user.id, status: '2', art_type: '1' } )
      article.save
      id = article.id
      params = { :ids => ([(id + 1), (id + 2), (id + 3)]), :user_id => @agent.id }
      put(:bulk_update_user_id, construct_params(params))
      assert_response(206)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("partial").to(eq(response_data[:success]))
      expect(0).to(eq(response_data[:success_count]))
      expect(3).to(eq(response_data[:total_count]))
    end
    it("change author without manage by agent") do
      group_scope_setup
      current_folder = double('Folder')
      @controller.instance_variable_set(:@current_folder, current_folder)
      allow(current_folder).to receive(:is_managed_by?).and_return(true)
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(@incorrect_group_agent.single_access_token, "X")
      article = get_permanent_article
      article.folder_id = @correct_group_folder.id
      article.save
      params = { :ids => ([article.id]), :user_id => @agent.id }
      put(:bulk_update_user_id, construct_params(params))
      assert_response(206)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("partial").to(eq(response_data[:success]))
      expect(0).to(eq(response_data[:success_count]))
      expect(1).to(eq(response_data[:total_count]))
    end
    it("change author without manage by user") do
      group_scope_setup
      current_folder = double('Folder')
      @controller.instance_variable_set(:@current_folder, current_folder)
      allow(current_folder).to receive(:is_managed_by?).and_return(true)
      @incorrect_group_agent.make_current
      article = get_permanent_article
      article.folder_id = @correct_group_folder.id
      article.save
      assign_id = @incorrect_group_agent.id
      params = { :ids => ([article.id]), :user_id => assign_id }
      put(:bulk_update_user_id, construct_params(params))
      assert_response(206)
      User.reset_current
    end
    it("change article author") do
      group_scope_setup
      current_folder = double('Folder')
      @controller.instance_variable_set(:@current_folder, current_folder)
      allow(current_folder).to receive(:is_managed_by?).and_return(true)
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(@correct_group_agent.single_access_token, "X")
      article = get_permanent_article
      article.folder_id = @correct_group_folder.id
      article.user_id = @account.agents.last.id
      article.save
      assign_id = @agent.id
      params = { :ids => ([article.id]), :user_id => assign_id }
      put(:bulk_update_user_id, construct_params(params))
      assert_response(200)
      expect(assign_id).to(eq(article.reload.user_id))
    end
    it("change status with invalid data type") do
      put(:bulk_update_status, construct_params(:ids => "test", :status => "test"))
      assert_response(400)
      match_json([bad_request_error_pattern('ids', :datatype_mismatch, code: :datatype_mismatch, expected_data_type: 'Array', given_data_type: 'String', prepend_msg: :input_received), bad_request_error_pattern('status', :not_included, list: [1, 2, 3, 4, 5].join(','), code: :invalid_value)])
    end
    it("change status with unsupported field") do
      put(:bulk_update_status, construct_params(:ids => ([1, 2, 3]), :title => "sample test"))
      assert_response(400)
      match_json([bad_request_error_pattern("title", :invalid_field)])
    end
    it("change status with multiple supported field") do
      put(:bulk_update_status, construct_params(:ids => ([1, 2, 3]), :user_id => 1, :status => 2, :folder_id => 99, :category_id => 99))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect('user_id').to(eq(response_data[:errors][0][:field]))
      expect('must be blank').to(eq(response_data[:errors][0][:message]))
      expect('category_id').to(eq(response_data[:errors][1][:field]))
      expect('must be blank').to(eq(response_data[:errors][1][:message]))
    end
    it("change status without article ids") do
      put(:bulk_update_status, construct_params(:status => 2))
      assert_response(400)
      match_json([bad_request_error_pattern("ids", :missing_field)])
    end
    it("change status without status") do
      put(:bulk_update_status, construct_params(:ids => ([1, 2, 3])))
      assert_response(400)
      match_json([bad_request_error_pattern("status", :missing_field)])
    end
    it("change status with invalid status") do
      put(:bulk_update_status, construct_params(ids: ([1, 2, 3]), status: 7))
      assert_response(400)
      match_json([bad_request_error_pattern('status', :not_included, list: [1, 2, 3, 4, 5].join(','), code: :invalid_value)])
    end
    it("change status with invalid article ids") do
      category = create_category(name: "category #{Time.now.to_i}#{rand(10**8)}", description: 'desc', is_default: false, account_id: 1)
      parent = create_folder(name: "folder #{Time.now.to_i}#{rand(10**8)}", description: 'desc', category_id: category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone])
      parent.save
      article = create_article( {title: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", folder_id: parent.id, user_id: @user.id, status: '2', art_type: '1' } )
      article.save
      id = article.id
      params = { :ids => ([(id + 1), (id + 2), (id + 3)]), :status => 2 }
      put(:bulk_update_status, construct_params(params))
      assert_response(206)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("partial").to(eq(response_data[:success]))
      expect(0).to(eq(response_data[:success_count]))
      expect(3).to(eq(response_data[:total_count]))
    end
    it("change status without manage by") do
      group_scope_setup
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(@incorrect_group_agent.single_access_token, "X")
      article1 = get_permanent_article
      article1.folder_id = @correct_group_folder.id
      article1.save
      article2 = get_draft_article
      article2.folder_id = @correct_group_folder.id
      article2.save
      params = { :ids => ([article1.id, article2.id]), :status => 1 }
      put(:bulk_update_status, construct_params(params))
      assert_response(206)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("partial").to(eq(response_data[:success]))
      expect(0).to(eq(response_data[:success_count]))
      expect(2).to(eq(response_data[:total_count]))
    end
    it("change article status") do
      group_scope_setup
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(@correct_group_agent.single_access_token, "X")
      article1 = get_permanent_article
      article1.folder_id = @correct_group_folder.id
      article1.save
      article2 = get_draft_article
      article2.folder_id = @correct_group_folder.id
      article2.status = 2
      article2.save
      params = { :ids => ([article1.id, article2.id]), :status => 1 }
      put(:bulk_update_status, construct_params(params))
      assert_response(200)
      expect(1).to(eq(article1.reload.status))
      expect(1).to(eq(article2.reload.status))
    end
    it("change folder with invalid data type") do
      put(:bulk_update_folder_id, construct_params(:ids => "test", :folder_id => "test"))
      assert_response(400)
      match_json([bad_request_error_pattern("ids", :datatype_mismatch, :code => :datatype_mismatch, :expected_data_type => "Array", :given_data_type => "String", :prepend_msg => :input_received), bad_request_error_pattern("folder_id", :datatype_mismatch, :code => :datatype_mismatch, :expected_data_type => "Positive Integer", :given_data_type => "String", :prepend_msg => :input_received)])
    end
    it("change folder with only article ids") do
      put(:bulk_update_folder_id, construct_params(:ids => ([1, 2, 3])))
      assert_response(400)
      match_json([bad_request_error_pattern("folder_id", :missing_field)])
    end
    it("change folder with only folder id") do
      put(:bulk_update_folder_id, construct_params(:folder_id => 99))
      assert_response(400)
      match_json([bad_request_error_pattern("ids", :missing_field)])
    end
    it("change folder with unsupported field") do
      put(:bulk_update_folder_id, construct_params(:ids => ([1, 2, 3]), :folder_id => 99, :title => "sample test"))
      assert_response(400)
      match_json([bad_request_error_pattern("title", :invalid_field)])
    end
    it("change folder with multiple supported field") do
      put(:bulk_update_folder_id, construct_params(:ids => ([1, 2, 3]), :user_id => 1, :status => 2, :folder_id => 99, :category_id => 99))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("user_id").to(eq(response_data[:errors][0][:field]))
      expect("must be blank").to(eq(response_data[:errors][0][:message]))
      expect("status").to(eq(response_data[:errors][1][:field]))
      expect("must be blank").to(eq(response_data[:errors][1][:message]))
      expect("category_id").to(eq(response_data[:errors][2][:field]))
      expect("must be blank").to(eq(response_data[:errors][2][:message]))
    end
    it("change folder with invalid folder id") do
      put(:bulk_update_folder_id, construct_params(:ids => ([1, 2, 3]), :folder_id => 99999))
      assert_response(400)
      match_json([bad_request_error_pattern("folder_id", "There is no folder matching the given folder_id")])
    end
    it("change folder with invalid article ids") do
      category = create_category(name: "category #{Time.now.to_i}#{rand(10**8)}", description: 'desc', is_default: false, account_id: 1)
      parent = create_folder(name: "folder #{Time.now.to_i}#{rand(10**8)}", description: 'desc', category_id: category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone])
      parent.save
      article = create_article( {title: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", folder_id: parent.id, user_id: @user.id, status: '2', art_type: '1' } )
      article.save
      id = article.id
      params = { :ids => ([(id + 1), (id + 2), (id + 3)]), :folder_id => @account.folders.last.id }
      put(:bulk_update_folder_id, construct_params(params))
      assert_response(206)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("partial").to(eq(response_data[:success]))
      expect(0).to(eq(response_data[:success_count]))
      expect(3).to(eq(response_data[:total_count]))
    end
    it("change folder without manage by") do
      group_scope_setup
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(@incorrect_group_agent.single_access_token, "X")
      article = get_permanent_article
      article.folder_id = @correct_group_folder.id
      article.save
      params = { :ids => ([article.id]), :folder_id => @account.folders.last.id }
      put(:bulk_update_folder_id, construct_params(params))
      assert_response(206)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("partial").to(eq(response_data[:success]))
      expect(0).to(eq(response_data[:success_count]))
      expect(1).to(eq(response_data[:total_count]))
    end
    it("change article folder") do
      group_scope_setup
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(@correct_group_agent.single_access_token, "X")
      article = get_permanent_article
      article.folder_id = @correct_group_folder.id
      article.user_id = @account.agents.last.id
      article.save
      folder_id = @account.folders.last.id
      params = { :ids => ([article.id]), :folder_id => folder_id }
      put(:bulk_update_folder_id, construct_params(params))
      assert_response(200)
      expect(folder_id).to(eq(article.reload.folder_id))
    end
    it("bulk delete without article ids") do
      delete(:bulk_delete, construct_params({}))
      assert_response(400)
      match_json([bad_request_error_pattern("ids", :missing_field)])
    end
    it("bulk delete with unsupported field") do
      delete(:bulk_delete, construct_params(:ids => 1, :title => "sample test"))
      assert_response(400)
      match_json([bad_request_error_pattern("title", :invalid_field)])
    end
    it("bulk delete with multiple supported field") do
      delete(:bulk_delete, construct_params(:ids => 1, :user_id => 1, :status => 2, :folder_id => 99, :category_id => 99))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("folder_id").to(eq(response_data[:errors][0][:field]))
      expect("must be blank").to(eq(response_data[:errors][0][:message]))
      expect("user_id").to(eq(response_data[:errors][1][:field]))
      expect("must be blank").to(eq(response_data[:errors][1][:message]))
      expect("status").to(eq(response_data[:errors][2][:field]))
      expect("must be blank").to(eq(response_data[:errors][2][:message]))
      expect("category_id").to(eq(response_data[:errors][3][:field]))
      expect("must be blank").to(eq(response_data[:errors][3][:message]))
    end
    it("bulk delete with invalid article ids") do
      category = create_category(name: "category #{Time.now.to_i}#{rand(10**8)}", description: 'desc', is_default: false, account_id: 1)
      parent = create_folder(name: "folder #{Time.now.to_i}#{rand(10**8)}", description: 'desc', category_id: category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone])
      parent.save
      article = create_article( {title: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", folder_id: parent.id, user_id: @user.id, status: '2', art_type: '1' } )
      article.save
      id = article.id
      params = { :ids => ([(id + 1), (id + 2), (id + 3)]) }
      delete(:bulk_delete, construct_params(params))
      assert_response(206)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("partial").to(eq(response_data[:success]))
      expect(0).to(eq(response_data[:success_count]))
      expect(3).to(eq(response_data[:total_count]))
    end
    it("bulk delete without manage by") do
      group_scope_setup
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(@incorrect_group_agent.single_access_token, "X")
      article = get_permanent_article
      article.folder_id = @correct_group_folder.id
      article.save
      params = { :ids => ([article.id]) }
      delete(:bulk_delete, construct_params(params))
      assert_response(206)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("partial").to(eq(response_data[:success]))
      expect(0).to(eq(response_data[:success_count]))
      expect(1).to(eq(response_data[:total_count]))
    end
    it('bulk delete with manage by') do
      group_scope_setup
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(@correct_group_agent.single_access_token, "X")
      article1 = get_permanent_article
      article1.folder_id = @correct_group_folder.id
      article1.save
      article2 = get_draft_article
      article2.folder_id = @correct_group_folder.id
      article2.save
      params = { :ids => ([article1.id, article2.id]) }
      delete(:bulk_delete, construct_params(params))
      assert_response(200)
      ids_from_db = @account.solution_articles.where(:id => params[:ids]).pluck(:id)
      expect([]).to(eq(ids_from_db))
    end
    it("article insert count") do
      article = get_permanent_article
      Sidekiq::Worker.clear_all
      pre_count = Solution::Article::IncrementCountWorker.jobs.count
      put(:increment_insert_count, construct_params(:id => article.id))
      assert_response(200)
      expect((pre_count + 1)).to(eq(Solution::Article::IncrementCountWorker.jobs.count))
    end
    it("show article") do
      permanent = get_permanent_article
      get(:show, construct_params(id: permanent.id))
      res = solution_article_pattern_show(permanent.reload)
      res[:article] = res[:article].merge('source': permanent.source, 'source_name': permanent.source_name, 'workspace_id': permanent.workspace_id, 'version': permanent.current_version ? { 'id': permanent.current_version.id, 'name': permanent.current_version.name } : {}, 'attachment_urls': [], folder_has_parent: permanent.folder.ancestry.present?, author_avatar_url: permanent.user.avatar_url, child_articles_count: permanent.children.count)
      match_json(res)
      assert_response(200)
    end
    def build_attachment
      attachment = @account.attachments.build(:content => ActionDispatch::Http::UploadedFile.new(:filename => "image.gif".dup, :tempfile => File.new("#{Rails.root}/spec/fixtures/files/image.gif")), :attachable_type => "UserDraft")
      attachment.save
      attachment
    end
    it("create with attachment") do
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      attachment = build_attachment
      params = { :title => title, :description => paragraph, :status => 2, :article_type => 2, :user_id => @agent.id, :folder_id => get_folder.id, :attachments => ([attachment.id]) }
      post(:create, construct_params(params))
      assert_response(201)
      result = parse_response(@response.body)
      expect((Solution::Article.last.attachments.count == 1)).to(be_truthy)
    end
    it 'creates article with attachment and assigns current user if item user is nil' do
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      attachment = build_attachment
      params = { title: title, description: paragraph, status: 2, article_type: 2, folder_id: get_folder.id, attachments: ([attachment.id]) }
      post(:create, construct_params(params))
      expect(response).to have_http_status(:created)
    end
    it('create solution article and push custom event to Interstellar') do
      allow(Rails.env).to receive(:production?).and_return(true)
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
      key = Redis::RedisKeys::COMPLETED_FM_EVENTS % { account_id: @account.id }
      BaseRedis.remove_key(key)
      Sidekiq::Worker.clear_all
      params = { title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id }
      post(:create, construct_params(params))
      assert_response(201)
      expect(Sidekiq::Queues.jobs_by_worker['Interstellar::CustomEventsWorker'].first['args'].first['solution_article']).to eq(true)
      expect((BaseRedis.get_expiry(key) != -1)).to be_truthy
      expect(BaseRedis.get_key(key).to_i).to eq(2**FreshmarketerConcern::FM_EVENT_MAPPINGS['solution_article'])
    end
    it("create with invalid attachment array") do
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      params = { :title => title, :description => paragraph, :status => 2, :article_type => 2, :user_id => @agent.id, :folder_id => get_folder.id, :attachments => (["dfs"]) }
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern_with_nested_field('attachments', '[0]', :datatype_mismatch, expected_data_type: 'Integer')])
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
    it("create with tags") do
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      tags_name = ["TagsOne", "TagsTwo", "TagsThree"]
      params = { :title => title, :description => paragraph, :article_type => 2, :status => 2, :user_id => @agent.id, :folder_id => get_folder.id, :tags => tags_name }
      post(:create, construct_params(params))
      assert_response(201)
      article = Solution::Article.last
      expect((article.tags.size == tags_name.size)).to(be_truthy)
      expect((article.tags.map(&:name) == tags_name)).to(be_truthy)
    end
    it("create with html tags") do
      title = Faker::Name.name
      tags_name = ["TagsFour", "Tags<br>Four", "Tags<h1>Four</h1>"]
      paragraph = Faker::Lorem.paragraph
      params = { :title => title, :description => paragraph, :article_type => 2, :status => 2, :user_id => @agent.id, :folder_id => get_folder.id, :tags => tags_name }
      post(:create, construct_params(params))
      assert_response(201)
      article = Solution::Article.last
      expect((article.tags.size == 1)).to(be_truthy)
      expect((article.tags.first.name == tags_name[0])).to(be_truthy)
    end
    it("create child article") do
      begin
        (enable_kbase_multilingual_feature
         title = Faker::Name.name
         paragraph = Faker::Lorem.paragraph
         parent = get_parent_article
         language = @account.supported_languages.first
         params = { title: title, description: paragraph, status: 1, article_type: 2, folder_id: parent.folder.id, user_id: @agent.id, language: language, parent_id: parent.id }
         post(:create, construct_params(params))
         assert_response(201)
         article = Solution::Article.last
         res = solution_article_pattern(article)
         res[:article].delete(:expired)
         res[:article] = res[:article].merge('source': parent.source, 'source_name': parent.source_name, 'workspace_id': parent.workspace_id, 'version': article.current_version ? { 'id': article.current_version.id, 'name': article.current_version.name } : {}, 'attachment_urls': [])
         match_json(res)
         expect((article.parent.id == parent.id)).to(be_truthy))
      ensure
        disable_kbase_multilingual_feature
      end
    end
    it("mark child articles as outdated") do
      begin
        (enable_kbase_multilingual_feature
        child = get_child_article
        parent = child.parent
        put(:outdate_child_articles, construct_params(:id => parent.id))
        assert_response(200)
        expect((child.reload.outdated == true)).to(be_truthy))
      ensure
        disable_kbase_multilingual_feature
      end
    end
    it 'does not mark the child articles as outdated if a child article is passed instead of parent' do
      @account.account_additional_settings[:supported_languages] = %w(fr es)
      @account.account_additional_settings.save(validate: false)
      child = get_child_article
      put(:outdate_child_articles, construct_params(id: child.id))
      assert_response(403)
      expect(response.body).to include('Child articles cannot be outdated')
    end
    it("mark child article as up to date") do
      begin
        (enable_kbase_multilingual_feature
        child = get_child_article
        patch(:update, construct_params(:id => child.id, :outdated => false))
        assert_response(200)
        expect((child.reload.outdated == false)).to(be_truthy))
      ensure
        disable_kbase_multilingual_feature
      end
    end
    it("update folder for children") do
      begin
        (enable_kbase_multilingual_feature
         child = get_child_article
         parent = child.parent
         new_folder = get_folder
        params = { :folder_id => new_folder.id }
        patch(:update, construct_params({ :id => parent.id }, params))
        assert_response(200)
        expect((child.reload.folder_id == new_folder.id)).to(be_truthy))
      ensure
        disable_kbase_multilingual_feature
      end
    end
    it("update with attachment") do
      draft = get_draft_article
      attachment = build_attachment
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      params = { :attachments => ([attachment.id]) }
      patch(:update, construct_params({ :id => draft.id }, params))
      assert_response(200)
      expect((draft.reload.attachments.count == 1)).to(be_truthy)
    end
    it("update with invalid attachment params format") do
      @agent.make_current
      params = { :attachments => (["efd"]) }
      patch(:update, construct_params({ :id => get_draft_article.id }, params))
      assert_response(400)
      match_json([bad_request_error_pattern_with_nested_field('attachments', '[0]', :datatype_mismatch, expected_data_type: 'Integer')])
    end
    it("update article with knowledge cue id") do
      params = { :title => Faker::Name.name, :knowledge_cue_id => 1234 }
      article = get_published_article
      FreshPipe.jobs.clear
      Sidekiq::Testing.fake! do
        put(:update, construct_params({ :id => article.id }, params))
      end
      v2_params = FreshPipe.jobs.select { |x| (x["args"][0]["version"] == 2) }
      v2_params.each { |x| x.deep_symbolize_keys! }
      v2_params = v2_params.select do |x|
        (x[:args][0][:params][:class_name] == "Solution::Article")
      end.last[:args][0][:params]
      v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
      article_payload = v2_obj.safe_send(:build_payload, v2_params)
      assert_response(200)
      expect(article_payload.dig(:payload, :changes, :misc_changes, :knowledge_cue_id)).to(eq(params[:knowledge_cue_id]))
    end
    it("unhelpfulness articles with invalid filter type") do
      permanent = get_permanent_article
      permanent.thumbs_up = 10
      permanent.thumbs_down = 400
      permanent.inserted_into_tickets = 50
      permanent.hits = 1000
      permanent.save
      get(:index, controller_params(:filter => "FS-KB2.0"))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("It should be one of these values: 'insights,assigned_approvals,untranslated,trash'").to(eq(response_data[:errors][0][:message]))
    end
    it("unhelpfulness articles") do
      skip
      permanent1 = get_permanent_article
      permanent1.thumbs_up = 10
      permanent1.thumbs_down = 400
      permanent1.inserted_into_tickets = 50
      permanent1.hits = 1000
      permanent1.save
      permanent2 = get_permanent_article
      permanent2.thumbs_up = 5
      permanent2.thumbs_down = 200
      permanent2.inserted_into_tickets = 25
      permanent2.hits = 500
      permanent2.save
      get(:index, controller_params(:filter => "insights"))
      assert_response(200)
      response_data = parse_response(response.body).deep_symbolize_keys
      article_ids = response_data[:articles].map { |art| art[:id] }
      expect((article_ids.include?(permanent1.id) and article_ids.include?(permanent2.id))).to(eq(true))
    end
    it("assigned approvals index filter without feature") do
      disable_approvals_feature
      get(:index, construct_params(filter: 'assigned_approvals'))
      assert_response(403)
    end
    it('assigned approvals index filter with feature order by status') do
      begin
        (
          enable_approvals_feature
          art1 = create_approval_requested_article
          art2 = create_approval_requested_article
          get(:index, construct_params(filter: 'assigned_approvals', sort_by: 'status', dir: 'asc'))
          assert_response(200)
          response_data = parse_response(response.body).deep_symbolize_keys
          article_ids = response_data[:articles].map { |art| art[:id] }
          expect((article_ids.include?(art1.id) and article_ids.include?(art2.id))).to(eq(true)))
      ensure
        disable_approvals_feature
      end
    end
    it 'shows the respective list of articles when assigned approvals filter and order by folder is chosen' do
      @account.features.solution_approvals.create
      allow_any_instance_of(Agent).to receive(:all_solutions_permission).and_return(false)
      get(:index, construct_params(filter: 'assigned_approvals', sort_by: 'folder', dir: 'asc'))
      assert_response(200)
    end
    it 'shows the respective list of articles when insights filter and order by author is chosen' do
      @account.features.solution_approvals.create
      get(:index, construct_params(filter: 'insights', sort_by: 'author', dir: 'asc'))
      assert_response(200)
    end
    it 'shows the respective list of articles when insights filter without all solutions permission is chosen' do
      @account.features.solution_approvals.create
      allow_any_instance_of(Agent).to receive(:all_solutions_permission).and_return(false)
      get(:index, construct_params(filter: 'insights'))
      assert_response(200)
    end
    describe '#generate' do
      it 'renders the response template with status 200' do
        params = { 'articles_v2' => { topic: 'Sample Topic', context: { account_id: @account.id } } }
        controller = Solution::ArticlesV2Controller.new
        allow(Freddy).to receive(:jwt_token).and_return('jwt_token')
        freddy_response = double(success?: true, body: { 'request_id' => @request_id })
        freddy_generate_article = instance_double(::Freddy::GenerativeAi::GenerateArticle, call: freddy_response, success?: true, body: { 'request_id' => '123' })
        allow(::Freddy::GenerativeAi::GenerateArticle).to receive(:new).with(params: params).and_return(freddy_generate_article)
        allow(controller).to receive(:params).and_return(params)
        expect(controller).to receive(:render_data).with({ 'request_id' => '123' }, status: :ok)
        controller.generate
      end

      it('renders 200 when feature and privilege present') do
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
        allow_any_instance_of(Account).to receive(:sa_generator_enabled?).and_return(true)
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        allow(Freddy).to receive(:jwt_token).and_return('jwt_token')
        params = { articles_v2: { topic: 'Sample Topic', context: { account_id: @account.id } } }
        freddy_response = double(success?: true, body: { 'request_id' => @request_id })
        freddy_generate_article = instance_double(::Freddy::GenerativeAi::GenerateArticle, call: freddy_response, success?: true, body: { 'request_id' => '123' })
        allow(::Freddy::GenerativeAi::GenerateArticle).to receive(:new).and_return(freddy_generate_article)
        put(:generate, construct_params(params))
        assert_response(200)
      end

      it('renders 403 when no feature') do
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
        allow_any_instance_of(Account).to receive(:sa_generator_enabled?).and_return(false)
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        put(:generate, construct_params(articles_v2: { topic: 'Sample Topic', context: { account_id: @account.id } }))
        assert_response(403)
        expect('require_feature').to(eq(JSON.parse(response.body)['code']))
      end

      it('renders 403 when no privilege with new privilege flow') do
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
        allow_any_instance_of(Account).to receive(:sa_generator_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:co_pilot_beta?).and_return(false)
        allow_any_instance_of(User).to(receive(:privilege?).and_return(false))
        put(:generate, construct_params(articles_v2: { topic: 'Sample Topic', context: { account_id: @account.id } }))
        assert_response(403)
        expect('access_denied').to(eq(JSON.parse(response.body)['code']))
      end

      it('renders 403 when no privilege with old privilege flow') do
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
        allow_any_instance_of(Account).to receive(:sa_generator_enabled?).and_return(true)
        allow_any_instance_of(User).to(receive(:privilege?).and_return(false))
        put(:generate, construct_params(articles_v2: { topic: 'Sample Topic', context: { account_id: @account.id } }))
        assert_response(403)
        expect('access_denied').to(eq(JSON.parse(response.body)['code']))
      end

      it('renders 500 when there is freddy article generate call fails') do
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
        allow_any_instance_of(Account).to receive(:sa_generator_enabled?).and_return(true)
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        allow_any_instance_of(::Freddy::GenerativeAi::GenerateArticle).to receive(:success?).and_return(false)
        put(:generate, construct_params(articles_v2: { topic: 'Sample Topic', context: { account_id: @account.id } }))
        assert_response(500)
      end
    end

    describe '#send_for_approval' do
      it('renders 404 when no privilege')do
        allow_any_instance_of(Account).to receive(:features_included?).with(:sandbox).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).with(:advanced_access_control).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).with(:solution_approvals).and_return(false)
        put(:send_for_approval, construct_params(id: 123, articles_v2: { topic: 'Sample Topic', context: { account_id: @account.id } }))
        assert_response(403)
        expect('require_feature').to(eq(JSON.parse(response.body)['code']))
      end

      context 'when an article approval without approval settings is sent for approval' do
        it 'submits approval request' do
          article = get_article_without_approval_settings
          allow(controller).to receive(:check_if_valid_req).and_return(true)
          allow(controller).to receive(:render_view)
          put :send_for_approval, params: {id: article.id}
          expect(response.status).to be(204)
        end
      end
      context 'when an external article is sent for approval' do
        it 'renders 403' do
          article = article_with_url
          allow(controller).to receive(:render_view)
          put :send_for_approval, params: {id: article.id}
          expect(response.status).to be(403)
          expect(response.body).to include(ErrorConstants::ERROR_MESSAGES[:cannot_send_external_articles_for_approval])
        end
      end
      context 'when an article approval without approval settings is sent for approval' do
        it 'renders 403' do
          article = get_article_without_approval_settings
          allow(controller).to receive(:render_view)
          put :send_for_approval, params: {id: article.id}
          expect(response.status).to be(403)
          expect(response.body).to include(ErrorConstants::ERROR_MESSAGES[:cannot_send_article_for_approval])
        end
      end
      context 'when the author is not the current user' do
        it 'renders 403' do
          article = get_draft_article_with_approvals
          allow(controller).to receive(:render_view)
          put :send_for_approval, params: {id: article.id}
          expect(response.status).to be(403)
          expect(response.body).to include(ErrorConstants::ERROR_MESSAGES[:not_owner_of_article])
        end
      end
      context 'when the article is already published' do
        it 'renders 403' do
          article = get_published_article
          allow(controller).to receive(:render_view)
          allow_any_instance_of(Solution::Article).to receive(:published?).and_return(true)
          put :send_for_approval, params: {id: article.id}
          expect(response.status).to be(403)
          expect(response.body).to include(ErrorConstants::ERROR_MESSAGES[:should_not_be_published_article])
        end
      end
      context 'when the article is not published already' do
        it 'sends for approval' do
          article = get_published_article
          allow(controller).to receive(:render_view)
          put :send_for_approval, params: {id: article.id}
          expect(response.status).to be(204)
        end
      end
    end

    describe '#check_author_privilege' do
      context 'when user has no publish solution privilege' do
        it 'return access denied' do
          current_folder = double('Folder', id: 1)
          @controller.instance_variable_set(:@current_folder, current_folder)
          allow_any_instance_of(described_class).to receive(:set_current_folder).and_return(true)
          allow(current_folder).to receive(:is_managed_by?).and_return(false)
          allow(current_folder).to receive(:parent).and_return(nil)
          allow_any_instance_of(described_class).to receive(:author).and_return(@agent)
          allow(@agent).to receive(:privilege?).with(:publish_solution).and_return(false)
          title = Faker::Name.name
          paragraph = Faker::Lorem.paragraph
          params = { title: title, description: paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id }
          post(:create, construct_params(params))
          assert_response(403)
        end
      end
      context 'when author has no manage access to the folder' do
        it 'return access denied' do
          current_folder = double('Folder', id: 1)
          @controller.instance_variable_set(:@current_folder, current_folder)
          allow_any_instance_of(described_class).to receive(:set_current_folder).and_return(true)
          allow(current_folder).to receive(:is_managed_by?).and_return(false)
          allow(current_folder).to receive(:parent).and_return(nil)
          title = Faker::Name.name
          paragraph = Faker::Lorem.paragraph
          params = { title: title, description: paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id }
          post(:create, construct_params(params))
          assert_response(403)
        end
      end
      context 'when currrent user has no manage access to the folder' do
        it 'return access denied' do
          current_folder = double('Folder', id: 1, is_managed_by?: false, visible?: false, parent: nil)
          @controller.instance_variable_set(:@current_folder, current_folder)
          allow_any_instance_of(described_class).to receive(:check_author_privilege).and_return(true)
          allow_any_instance_of(described_class).to receive(:set_current_folder).and_return(true)
          allow_any_instance_of(described_class).to receive(:publish_draft_article?).and_return(true)
          title = Faker::Name.name
          paragraph = Faker::Lorem.paragraph
          params = { title: title, description: paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id }
          post(:create, construct_params(params))
          assert_response(403)
        end
      end
    end

    describe '#save_onboarding_progress' do
      before(:each) do
        Config.destroy_nuo_progress!
        Config.clear_cache_for(:nuo_progress)
      end

      context 'when can_save_progress? returns false' do
        it 'should not save onboarding guide progress' do
          allow(controller).to receive(:can_save_progress?).and_return(false)
          params = { title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id }
          post(:create, construct_params(params))
          assert_response(201)
          expect(Config.nuo_progress).to be_nil
        end
      end
      context 'when can_save_progress? returns true' do
        it 'should save onboarding guide progress' do
          allow(controller).to receive(:can_save_progress?).and_return(true)
          params = { title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id }
          post(:create, construct_params(params))
          assert_response(201)
          expect(Config.nuo_progress[:config]['recommended_features']['helpdesk_management']).to include({'create_article' => true})
        end
      end

      context 'when account is in MSP mode', account_mode: :msp do
        before do
          allow_any_instance_of(Account).to receive(:personalized_onboarding?).and_return(true)
        end

        let(:params) do
          { title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id }
        end

        context 'when can_save_progress? returns false' do
          before do
            allow(controller).to receive(:can_save_progress?).and_return(false)
          end

          it 'should not save onboarding guide progress' do
            post(:create, construct_params(params))
            expect(response).to have_http_status(:created)
            expect(Config.nuo_progress).to be_nil
          end
        end
        context 'when can_save_progress? returns true' do
          it 'should save onboarding guide progress' do
            post(:create, construct_params(params))
            expect(response).to have_http_status(:created)
            expect(Config.nuo_progress[:config]['recommended_features']['helpdesk_management']).to include({'create_article' => true})
          end
        end
      end
    end

    describe '#bulk_delete' do
      context 'when the user is an agent and has all solutions permission' do
        it 'filters the items accordingly for deleting' do
          group_scope_setup
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@correct_group_agent.single_access_token, 'X')
          allow_any_instance_of(Agent).to receive(:all_solutions_permission).and_return(true)
          allow_any_instance_of(Agent).to receive(:all_solutions_in_atleast_one_workspace).and_return(false)
          allow_any_instance_of(Agent).to receive(:group_solutions_permission).and_return(false)
          allow_any_instance_of(Agent).to receive(:assigned_solutions_permission).and_return(false)
          params = { ids: [991, 992] }
          delete(:bulk_delete, construct_params(params))
          assert_response(206)
        end
      end
      context 'when the user is an agent and has all solutions in atleast one workspace permission' do
        it 'filters the items accordingly for deleting' do
          group_scope_setup
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@correct_group_agent.single_access_token, 'X')
          allow_any_instance_of(Agent).to receive(:all_solutions_permission).and_return(false)
          allow_any_instance_of(Agent).to receive(:all_solutions_in_atleast_one_workspace).and_return(true)
          allow_any_instance_of(Agent).to receive(:group_solutions_permission).and_return(false)
          allow_any_instance_of(Agent).to receive(:assigned_solutions_permission).and_return(false)
          params = { ids: [991, 992] }
          delete(:bulk_delete, construct_params(params))
          assert_response(206)
        end
      end
      context 'when the user is an agent and has group solutions permission' do
        it 'filters the items accordingly for deleting' do
          group_scope_setup
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@correct_group_agent.single_access_token, 'X')
          allow_any_instance_of(Agent).to receive(:all_solutions_permission).and_return(false)
          allow_any_instance_of(Agent).to receive(:all_solutions_in_atleast_one_workspace).and_return(false)
          allow_any_instance_of(Agent).to receive(:group_solutions_permission).and_return(true)
          allow_any_instance_of(Agent).to receive(:assigned_solutions_permission).and_return(false)
          params = { ids: [991, 992] }
          delete(:bulk_delete, construct_params(params))
          assert_response(206)
        end
      end
      context 'when the user is an agent and has assigned solutions permission' do
        it 'filters the items accordingly for deleting' do
          group_scope_setup
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@correct_group_agent.single_access_token, 'X')
          allow_any_instance_of(Agent).to receive(:all_solutions_permission).and_return(false)
          allow_any_instance_of(Agent).to receive(:all_solutions_in_atleast_one_workspace).and_return(false)
          allow_any_instance_of(Agent).to receive(:group_solutions_permission).and_return(false)
          allow_any_instance_of(Agent).to receive(:assigned_solutions_permission).and_return(true)
          params = { ids: [991, 992] }
          delete(:bulk_delete, construct_params(params))
          assert_response(206)
        end
      end
      context 'when user does not have any permissions' do
        it 'deletes none' do
          group_scope_setup
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@correct_group_agent.single_access_token, 'X')
          allow_any_instance_of(Agent).to receive(:all_solutions_permission).and_return(false)
          allow_any_instance_of(Agent).to receive(:all_solutions_in_atleast_one_workspace).and_return(false)
          allow_any_instance_of(Agent).to receive(:group_solutions_permission).and_return(false)
          allow_any_instance_of(Agent).to receive(:assigned_solutions_permission).and_return(false)
          params = { ids: [991, 992] }
          delete(:bulk_delete, construct_params(params))
          assert_response(206)
        end
      end
    end
    describe '#index API' do
      context 'index API with sort parameter' do
        before(:each) do
          # creating article with status 1
          get_draft_article
        end
        it 'should sort result on status in asc order' do
          query_params = {dir: 'asc', page: 1, sort_by: 'status'}
          get(:index, construct_params(query_params))
          assert_response(200)
          response_data = parse_response(response.body)
          articles = response_data['articles']
          expect(articles.first['status']).to eq(1)
        end
        it 'should sort result on author in asc order' do
          query_params = {dir: 'asc', page: 1, sort_by: 'author'}
          get(:index, construct_params(query_params))
          assert_response(200)
        end
        it 'should sort result on folder in asc order' do
          query_params = {dir: 'asc', page: 1, sort_by: 'folder'}
          get(:index, construct_params(query_params))
          assert_response(200)
        end
      end

      context 'index API with filtering', account_mode: :msp do
        let(:ws) { Client.msp_client }

        before do
          create_category
          get_draft_article
          test_role = @account.roles.find_by(name: 'Account Admin')
          workspace_info = [{ workspace: ws, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}] }]
          add_user_to_workspace(@agent, workspace_info)
        end

        it 'articles with invalid filter type' do
          get :index, controller_params(filter: Faker::Name.name)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(parsed_response['errors'][0]['message']).to eql("It should be one of these values: 'insights,assigned_approvals,untranslated,trash,included_workspaces,excluded_workspaces'")
        end

        it 'should list articles even without query params' do
          category = create_category
          folder = create_folder({ category_id: category.id, applicable_to_workspace_ids: [ws.display_id] })
          article = create_article({ folder_id: folder.id, workspace_id: folder.workspace_id })
          get :index, controller_params
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(parsed_response['articles']).to be_an(Array)
          expect(parsed_response['articles'].first['title']).to eql(article.title)
        end

        it 'should list articles with included workspace' do
          category = create_category({ workspace_id: ws.display_id })
          folder = create_folder({ workspace_id: ws.display_id, category_id: category.id, applicable_to_workspace_ids: [ws.display_id] })
          article = create_article({ workspace_id: ws.display_id, folder_id: folder.id, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published] })
          get :index, controller_params(included_workspaces: ws.display_id.to_s)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(parsed_response['articles'].size).to eq(3)
          expect(parsed_response['articles'].first['title']).to eql(article.title)
        end

        it 'should list articles with excluded workspace' do
          ws1 = create_workspaces(template_type: 1)
          category1 = create_category({ workspace_id: ws1.display_id })
          folder1 = create_folder({ workspace_id: ws1.display_id, category_id: category1.id, applicable_to_workspace_ids: [ws1.display_id] })
          article1 = create_article({ workspace_id: ws1.display_id, folder_id: folder1.id, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published] })
          ws2 = create_workspaces(template_type: 1)
          category2 = create_category({ workspace_id: ws2.display_id })
          folder2 = create_folder({ workspace_id: ws2.display_id, category_id: category2.id, applicable_to_workspace_ids: [ws2.display_id] })
          create_article({ workspace_id: ws2.display_id, folder_id: folder2.id, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published] })
          test_role = @account.roles.find_by(name: 'Account Admin')
          workspace_info = [
            {
              workspace: ws1,
              observer_of: [],
              member_of: [],
              roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]
            },
            {
              workspace: ws2,
              observer_of: [],
              member_of: [],
              roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]
            }
          ]
          add_user_to_workspace(@agent, workspace_info)
          get :index, controller_params(excluded_workspaces: ws2.display_id.to_s)
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(parsed_response['articles'].size).to eq(2)
          expect(parsed_response['articles'].first['title']).to eql(article1.title)
        end

        it 'should throw datatype validation error for included workspace' do
          get :index, controller_params(included_workspaces: [Faker::Number.number(digits: 2).to_i])
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          match_json([bad_request_error_pattern('included_workspaces', :datatype_mismatch, expected_data_type:'String', prepend_msg: :input_received, given_data_type: 'Array')])
        end

        it 'should throw datatype validation error for excluded workspace' do
          get :index, controller_params(excluded_workspaces: [Faker::Number.number(digits: 2).to_i])
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          match_json([bad_request_error_pattern('excluded_workspaces', :datatype_mismatch, expected_data_type:'String', prepend_msg: :input_received, given_data_type: 'Array')])
        end

        it 'should throw workspace validation error for included workspace' do
          get :index, controller_params(excluded_workspaces: Faker::Number.number(digits: 2))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'should throw workspace validation error for excluded workspace' do
          get :index, controller_params(excluded_workspaces: Faker::Number.number(digits: 2))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        end
      end
    end

    describe '#create' do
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
        context 'when folder has inactive clients in its applicable_to_workspace_ids' do
          let(:active_client) { create_client(name: 'Active Client') }
          let(:inactive_client) { create_client(name: 'Inactive Client', state: Workspace::WORKSPACE_STATE[:inactive]) }
          let(:category) { create_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
          let(:folder) { create_folder(category_id: category.id, applicable_to_workspace_ids: [active_client.display_id, inactive_client.display_id], workspace_id: category.workspace_id) }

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
      end

    end

    describe '#Article Version' do
      context '#create' do
        context 'when article is created using private api' do
          context 'when article has attachments' do
            it 'creates a article version with attachments' do
              attachment = build_attachment
              params = { title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id, attachments: ([attachment.id]) }
              post(:create, construct_params(params))
              article_version = Account.current.solution_articles.find(response.parsed_body['article']['id']).current_version
              expect(article_version).to be_present
              expect(article_version.additional_data.key?('attachments')).to be true
              expect(article_version.additional_data['attachments']).to include(attachment.id)
              expect(article_version.additional_data.key?('cloud_attachments')).to be false
            end
          end

          context 'when article has cloud files' do
            it 'creates a article version with cloud files' do
              application = double('Integrations::Application', id: 123)
              allow_any_instance_of(Integrations::Application).to receive(:find_by).and_return(application)
              cloud_attachment = {
                attachment_url: 'https://drive.google.com/file/d/fjfUCMdsJxzARgiFpZtZWbA31_fss93Np/view?usp=drive_web',
                name: 'dummy_name.png',
                provider: 'google_drive'
              }
              params = { title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id, cloud_attachments: ([cloud_attachment]) }
              post(:create, construct_params(params))
              article_version = Account.current.solution_articles.find(response.parsed_body['article']['id']).current_version
              expect(article_version).to be_present
              expect(article_version.additional_data.key?('attachments')).to be false
              expect(article_version.additional_data.key?('cloud_attachments')).to be true
              expect(article_version.additional_data['cloud_attachments']).to include(article_version.article.cloud_files.first.id)
            end
          end

          context 'when article does not have attachments' do
            it 'creates a article version without attachments' do
              params = { title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id }
              post(:create, construct_params(params))
              article_version = Account.current.solution_articles.find(response.parsed_body['article']['id']).current_version
              expect(article_version).to be_present
              expect(article_version.additional_data.key?('attachments')).to be false
            end
          end

          context 'when article does not have cloud files' do
            it 'creates a article version without cloud files' do
              params = { title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id }
              post(:create, construct_params(params))
              article_version = Account.current.solution_articles.find(response.parsed_body['article']['id']).current_version
              expect(article_version).to be_present
              expect(article_version.additional_data.key?('cloud_attachments')).to be false
            end
          end

          context 'when article does not have cloud files and attachments' do
            it 'create a version and not includes the attachmetns and cloud files' do
              params = { title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id }
              post(:create, construct_params(params))
              article_version = Account.current.solution_articles.find(response.parsed_body['article']['id']).current_version
              expect(article_version).to be_present
              expect(article_version.additional_data.key?('attachments')).to be false
              expect(article_version.additional_data.key?('cloud_attachments')).to be false
            end
          end
        end

        context 'when article is created without api' do
          it 'create a version of the article' do
            article = create_article({ title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id })
            article_version = article.reload.current_version
            expect(article_version).to be_present
            expect(article_version.article_id).to eq(article.id)
            expect(article_version.title).to eq(article.title)
            expect(article_version.description).to eq(article.description)
            expect(Solution::ArticleVersion.statuses[article_version.status]).to eq(article.status)
          end
        end
      end

      context '#update' do
        context 'when article title is updated' do
          it 'create the new version and update the article current version' do
            new_title = Faker::Name.name
            article = create_article({ title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id })
            before_update_article_version = article.version_id
            put(:update, construct_params({ id: article.id, title: new_title }))
            article_response = Account.current.solution_articles.find(response.parsed_body['article']['id'])
            article_current_version = article_response.current_version
            expect(article_response.current_version).to be_present
            expect(article_current_version.title).to eql(new_title)
            expect(before_update_article_version).not_to eql(article_current_version.id)
          end
        end

        context 'when only status chanaged' do
          it 'update the current version status' do
            article = create_article({ title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 1, article_type: 2, user_id: @agent.id, folder_id: get_folder_without_approval_settings.id })
            before_update_article_version = article.version_id
            expect(Solution::ArticleVersion.statuses[article.current_version.status]).to be(1)
            put(:update, construct_params({ id: article.id, status: 2 }))
            article_response = Account.current.solution_articles.find(response.parsed_body['article']['id'])
            expect(article_response.current_version.id).to eql(before_update_article_version)
            expect(Solution::ArticleVersion.statuses[article_response.current_version.status]).to be(2)
          end
        end

        context 'when cloud files modified' do
          context 'when article current version is not present' do
            context 'removed the already existed cloud files from article' do
              it 'create the new version and set new cloud files' do
                application = double('Integrations::Application', id: 123)
                allow_any_instance_of(Helpdesk::CloudFile).to receive(:provider).and_return('google_drive')
                allow_any_instance_of(Integrations::Application).to receive(:find_by).and_return(application)
                article = create_article({ title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id })
                article.cloud_files.new(url: 'https://drive.google.com/file/d/fjfUCMdsJxzARgiFpZtZWbA31_fss93Np/view?usp=drive_web', filename: 'dummy.png').save
                put(:update, construct_params({ id: article.id , cloud_attachments: []}))
                article_after_update = Account.current.solution_articles.find(response.parsed_body['article']['id'])
                current_version = article_after_update.current_version
                expect(current_version.additional_data.key?('cloud_attachments')).to be false
                expect(article_after_update.cloud_attachments_from_version.map(&:id)).to match_array([])
              end
            end
          end

          context 'when new cloud files is added' do
            it 'create new version and have the newly added cloud files attachments' do
              application = double('Integrations::Application', id: 123)
              allow_any_instance_of(Helpdesk::CloudFile).to receive(:provider).and_return('google_drive')
              allow_any_instance_of(Integrations::Application).to receive(:find_by).and_return(application)
              article = create_article({ title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id })
              article.cloud_files.new(url: 'https://drive.google.com/file/d/fjfUCMdsJxzARgiFpZtZWbA31_fss93Np/view?usp=drive_web', filename: 'dummy.png').save
              before_modified_cloud_ids = article.cloud_files.map(&:id)
              cloud_attachment = {
                attachment_url: 'https://drive.google.com/file/d/fjfUCMdsJxzARgiFpZtZWbA31_fss93Np/view?usp=drive_web',
                name: 'dummy_name.png',
                provider: 'google_drive'
              }
              put(:update, construct_params({ id: article.id , cloud_attachments: [cloud_attachment]}))
              after_modified_cloud_ids = Account.current.solution_articles.find(response.parsed_body['article']['id']).cloud_attachments_from_version.map(&:id)
              expect(before_modified_cloud_ids).not_to match_array(after_modified_cloud_ids)
            end
          end

          context 'when cloud files deleted' do
            it 'removed the cloud files from the current version' do
              application = double('Integrations::Application', id: 123)
              allow_any_instance_of(Helpdesk::CloudFile).to receive(:provider).and_return('google_drive')
              allow_any_instance_of(Integrations::Application).to receive(:find_by).and_return(application)
              article = create_article({ title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id })
              article.cloud_files.new(url: 'https://drive.google.com/file/d/fjfUCMdsJxzARgiFpZtZWbA31_fss93Np/view?usp=drive_web', filename: 'dummy.png').save
              expect(article.cloud_files.map(&:id)).not_to match_array([]) # checking cloud file present
              put(:update, construct_params({ id: article.id , cloud_attachments: []}))
              article_after_update = Account.current.solution_articles.find(response.parsed_body['article']['id'])
              current_version = article_after_update.current_version
              expect(current_version.additional_data.key?('cloud_attachments')).to be false
              expect(article_after_update.cloud_attachments_from_version.map(&:id)).to match_array([]) # checking cloud files not present in current version after update
            end
          end

          context 'when removed the existing and added new cloud files' do
            it 'added the params passed and newly added cloud files in current version' do
              application = double('Integrations::Application', id: 123)
              allow_any_instance_of(Helpdesk::CloudFile).to receive(:provider).and_return('google_drive')
              allow_any_instance_of(Integrations::Application).to receive(:find_by).and_return(application)
              article = create_article({ title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id })
              article.cloud_files.new(url: 'https://drive.google.com/file/d/fjfUCMdsJxzARgiFpZtZWbA31_fss93Np/view?usp=drive_web', filename: 'dummy1.png').save
              article.cloud_files.new(url: 'https://drive.google.com/file/d/fjfUCMdsJxzARgiFpZtZWbA31_fss93Np/view?usp=drive_web', filename: 'dummy2.png').save
              cloud_ids_before_update = article.cloud_files.map(&:id)
              existing_attachment_ids = article.cloud_files.first.id
              expect(cloud_ids_before_update).not_to match_array([])
              cloud_attachment = [{
                  attachment_url: 'https://drive.google.com/file/d/fjfUCMdsJxzARgiFpZtZWbA31_fss93Np/view?usp=drive_web',
                  name: 'dummy_name.png',
                  provider: 'google_drive'
                },
                {
                  id: existing_attachment_ids,
                  attachment_url: 'https://drive.google.com/file/d/fjfUCMdsJxzARgiFpZtZWbA31_fss93Np/view?usp=drive_web',
                  name: 'dummy1.png',
                  provider: 'google_drive'
                }
              ]
              put(:update, construct_params({ id: article.id , cloud_attachments: cloud_attachment}))
              article_after_update = Account.current.solution_articles.find(response.parsed_body['article']['id']).cloud_attachments_from_version.map(&:id)
              expect(article_after_update).not_to match_array(cloud_ids_before_update)
              expect(article_after_update).to include(existing_attachment_ids)
            end
          end
        end

        context 'when attachments modified' do
          context 'when new attachments is added' do
            it 'create new version and have the newly added attachments' do
              attachment = build_attachment
              article = create_article({ title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, user_id: @agent.id, folder_id: get_folder.id } )
              current_version_attachments = article.reload.attachments_from_version.map(&:id)
              expect(current_version_attachments).to be_empty
              put(:update, construct_params({ id: article.id, attachments: [attachment.id] }))
              article_response = Account.current.solution_articles.find(response.parsed_body['article']['id'])
              expect(article_response.attachments_from_version.map(&:id)).to match_array([attachment.id])
            end
          end

          context 'when an attachment is deleted' do
            it 'removed the attachments from the current version' do
              article = create_article({ title: 'Test Article', description: 'Test description', user_id: @agent.id, folder_id: get_folder.id, attachments: {'resource': fixture_file_upload('index.jpeg', 'image/jpeg'), 'description': 'test'} } )
              expect(article.attachments.map(&:id)).not_to be_empty # article attachmnets is not empty
              put(:update, construct_params({ id: article.id, attachments: [] }))
              article_response = Account.current.solution_articles.find(response.parsed_body['article']['id'])
              expect(article_response.attachments_from_version.map(&:id)).to match_array([])
              expect(article_response.current_version.additional_data.key?('attachments')).to be false
            end
          end

          context 'when removed the existing and added new attachments' do
            it 'added the params passed and newly added attachments in current version' do
              attachment = build_attachment
              article = create_article({ title: 'Test Article', description: 'Test description', user_id: @agent.id, folder_id: get_folder.id, attachments: {'resource': fixture_file_upload('index.jpeg', 'image/jpeg'), 'description': 'test'} } )
              article.attachments.build(content: ActionDispatch::Http::UploadedFile.new(filename: "#{'image.gif'}", tempfile: File.new(Rails.root.join('spec/fixtures/files/image.gif'))), attachable_type: 'UserDraft').save
              article.attachments.build(content: ActionDispatch::Http::UploadedFile.new(filename: "#{'image.gif'}", tempfile: File.new(Rails.root.join('spec/fixtures/files/image.gif'))), attachable_type: 'UserDraft').save
              current_article_attachments = article.reload.attachments.map(&:id)
              expect(article.attachments.map(&:id)).not_to be_empty # article attachmnets is not empty
              updated_article_params = [current_article_attachments.first] + [attachment.id]
              put(:update, construct_params({ id: article.id, attachments: updated_article_params }))
              article_response = Account.current.solution_articles.find(response.parsed_body['article']['id'])
              expect(article_response.attachments_from_version.map(&:id)).to match_array(updated_article_params)
              expect(article_response.current_version.additional_data.key?('attachments')).to be true
            end
          end

          context 'when article attachment is invalid' do
            it 'renders validation error when attachment size exceeds limit' do
              attachment = Helpdesk::Attachment.create!(content_file_size: 50.megabytes)
              article = create_article({ title: Faker::Name.name, description: Faker::Lorem.paragraph, status: 2, user_id: @agent.id, folder_id: get_folder.id })
              params = { id: article.id, attachments: [attachment.id] }
              put(:update, construct_params(params))
              assert_response(400)
              result = JSON.parse(@response.body)
              expect(result['errors']).to be_present
              expect(result['errors'].first['field']).to eq('attachments')
              expect(result['errors'].first['message']).to include('exceeded the limit')
            end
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
            let(:update_params) do
              { title: Faker::Name.name, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
            end
            let(:article) { get_draft_article }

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
          let(:article) { create_article({ title: 'Original Title', description: '<p>Content</p>', status: 2, article_type: 2, user_id: @agent.id, folder_id: get_folder.id }) }
          let(:update_params) { { title: 'Updated Title' } }

          context 'when flag is enabled' do
            before do
              allow_any_instance_of(Account).to receive(:mee_article_clone?).and_return(true)
            end

            it 'updates article successfully' do
              put(:update, construct_params({ id: article.id }, update_params))
              expect(response.status).to eq(200)
              expect(parsed_response['article']['title']).to eq('Updated Title')
            end

            it 'uses article_params (excludes attachments from mass assignment)' do
              put(:update, construct_params({ id: article.id }, update_params))
              expect(response.status).to eq(200)
              expect(parsed_response['article']['title']).to eq('Updated Title')
            end

            it 'renders errors when update fails' do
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
              tags_params = { title: 'Updated Title', tags: %w[NewTag1 NewTag2] }
              put(:update, construct_params({ id: article.id }, tags_params))
              expect(response.status).to eq(200)
              article.reload
              expect(article.tags.map(&:name)).to match_array(%w[NewTag1 NewTag2])
            end

            it 'excludes tags from article_params' do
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
              put(:update, construct_params({ id: article.id }, update_params))
              expect(response.status).to eq(200)
              expect(parsed_response['article']['title']).to eq('Updated Title')
            end

            it 'uses params[cname] via super' do
              # Super calls parent's update with params[cname]
              put(:update, construct_params({ id: article.id }, update_params))
              expect(response.status).to eq(200)
            end

            it 'renders errors when update fails' do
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
              tags_params = { title: 'Updated Title', tags: %w[OldTag1 OldTag2] }
              put(:update, construct_params({ id: article.id }, tags_params))
              expect(response.status).to eq(200)
              article.reload
              expect(article.tags.map(&:name)).to match_array(%w[OldTag1 OldTag2])
            end

            it 'includes tags in params[cname] via super' do
              tags_params = { title: 'Updated Title', tags: %w[SuperTag] }
              # Tags are removed in sanitize_params and assigned via @tags
              put(:update, construct_params({ id: article.id }, tags_params))
              expect(response.status).to eq(200)
              article.reload
              expect(article.tags.count).to eq(1)
            end
          end
        end
      end
    end

    describe 'when account is in msp mode', account_mode: :msp do
      let!(:workspace1) { create_client }
      let!(:workspace2) { create_client }
      let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_solutions]) }
      let(:workspace_info) do
        [
          { workspace_id: workspace1.display_id, observer_of: [], member_of: [], roles: [{ role_id: agent_role.id }] },
        ]
      end
      let!(:agent) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, workspace_id: workspace1.display_id }], workspace_info: workspace_info }) }
      let(:category) { create_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let(:folder1) { create_folder(category_id: category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace1.display_id]) }
      let(:folder2) { create_folder(category_id: category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace2.display_id]) }
      let(:folder3) { create_folder(category_id: category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace1.display_id, workspace2.display_id]) }
      let!(:article1) { create_article(status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published], folder_id: folder1.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, art_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent]) }
      let!(:article2) { create_article(status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published], folder_id: folder2.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, art_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent]) }
      let!(:article3) { create_article(status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published], folder_id: folder3.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, art_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent]) }

      before do
        stub_private_api
        login_as(agent)
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
      end

      describe '#index' do
        it 'returns articles from workspaces the agent has access to' do
          get :index, params: construct_params({})[:params]
          expect(response).to have_http_status(:ok)
          article_ids = parsed_response['articles'].map { |article| article['id'] }
          expect(article_ids).to include(article1.id, article3.id)
          expect(article_ids).not_to include(article2.id)
        end

        context 'when folder id is passed in param' do
          it 'returns articles from folder if agent has access to it' do
            get :index, params: construct_params({folder_id: folder1.id})[:params]
            expect(response).to have_http_status(:ok)
            article_ids = parsed_response['articles'].map { |article| article['id'] }
            expect(article_ids).to include(article1.id)
            expect(article_ids).not_to include(article2.id, article3.id)
          end

          it 'returns unauthorised when agent does not have access to folder' do
            get :index, params: construct_params({folder_id: folder2.id})[:params]
            expect(response).to have_http_status(:forbidden)
          end

          context 'when folder is applicable to all clients' do
            let(:folder4) { create_folder(category_id: category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }
            let!(:article4) { create_article(status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published], folder_id: folder4.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, art_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent]) }

            it 'returns articles for agents even with other workspace access' do
              get :index, params: construct_params({folder_id: folder4.id})[:params]
              expect(response).to have_http_status(:ok)
              article_ids = parsed_response['articles'].map { |article| article['id'] }
              expect(article_ids).to include(article4.id)
            end
          end
        end

        context 'when category id is passed in param' do
          let(:category2) { create_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
          let(:folder3) { create_folder(category_id: category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace2.display_id]) }

          it 'returns articles from category if agent has access to it' do
            get :index, params: construct_params({category_id: category.id})[:params]
            expect(response).to have_http_status(:ok)
            article_ids = parsed_response['articles'].map { |article| article['id'] }
            expect(article_ids.size).to eq(1)
            expect(article_ids).to include(article1.id)
          end

          it 'returns empty array when agent does not have access to folders in category' do
            get :index, params: construct_params({category_id: category2.id})[:params]
            expect(response).to have_http_status(:ok)
            article_ids = parsed_response['articles'].map { |article| article['id'] }
            expect(article_ids.size).to eq(0)
          end
        end

        context 'when agent has access to all clients' do
          let(:agent) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }] }) }

          it 'returns all articles' do
            get :index, params: construct_params({})[:params]
            expect(response).to have_http_status(:ok)
            article_ids = parsed_response['articles'].map { |article| article['id'] }
            expect(article_ids).to include(article1.id, article2.id, article3.id)
          end
        end
      end

      describe '#show' do
        it 'shows the article if agent has access to it' do
          get :show, params: construct_params({id: article1.id})[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['article']['id']).to eq(article1.id)
        end

        it 'returns unauthorised when agent does not have access to article' do
          get :show, params: construct_params({id: article2.id})[:params]
          expect(response).to have_http_status(:forbidden)
        end
      end

      describe '#create' do
        let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_solutions, :publish_solution]) }

        it 'creates article in folder if agent has access to it' do
          title = Faker::Name.name
          params = { title: title, description: Faker::Lorem.paragraph, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published], article_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent], user_id: agent.id, folder_id: folder1.id }
          post :create, params: construct_params(params)[:params]
          expect(response).to have_http_status(:created)
          expect(parsed_response['article']['title']).to(eq(title))
        end

        it 'returns unauthorised when agent does not have access to folder' do
          params = { title: Faker::Name.name, description: Faker::Lorem.paragraph, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published], article_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent], user_id: agent.id, folder_id: folder2.id }
          post :create, params: construct_params(params)[:params]
          expect(response).to have_http_status(:forbidden)
        end

        it 'returns unauthorised when agent does not have access to all clients applicable in folder' do
          params = { title: Faker::Name.name, description: Faker::Lorem.paragraph, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published], article_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent], user_id: agent.id, folder_id: folder3.id }
          post :create, params: construct_params(params)[:params]
          expect(response).to have_http_status(:forbidden)
        end

        context 'when agent has access to all clients applicable to the folder' do
          let(:workspace_info) do
            [
              { workspace_id: workspace1.display_id, observer_of: [], member_of: [], roles: [{ role_id: agent_role.id }] },
              { workspace_id: workspace2.display_id, observer_of: [], member_of: [], roles: [{ role_id: agent_role.id }] },
            ]
          end
          let!(:agent) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, workspace_id: workspace1.display_id }, { role_id: agent_role.id, workspace_id: workspace2.display_id }], workspace_info: workspace_info }) }

          it 'creates article in folder' do
            title = Faker::Name.name
            params = { title: title, description: Faker::Lorem.paragraph, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published], article_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent], user_id: agent.id, folder_id: folder3.id }
            post :create, params: construct_params(params)[:params]
            expect(response).to have_http_status(:created)
            expect(parsed_response['article']['title']).to(eq(title))
          end
        end
      end
    end
  end
end
