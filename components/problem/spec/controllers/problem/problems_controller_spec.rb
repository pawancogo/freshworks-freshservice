# frozen_string_literal: true

require("#{Rails.root}/components/problem/app/controllers/problem/problems_controller.rb")
require(Rails.root.join("spec/support/itil/admin_helper.rb"))
require Rails.root.join('components/problem/spec/helpers/problem/business_rule_test_helper.rb')
module Problem
  RSpec.describe ProblemsController, type: :controller, v2_controller: true do
    routes { Problem::Engine.routes }

    include ::JsonPattern
    include ::ProblemTestHelper
    include ::PCRNoteTestHelper
    include ::Ticket::TicketsTestHelper
    include ::SearchStubHelper
    include ::AttachmentHelper
    include ::Itil::AdminHelper
    include ::Itil::ItilModuleHelper
    include ::Cmdb::CmdbTestHelper
    include ::TicketHelper
    include ::Itil::ChangeHelper
    include GroupHelper
    include ConfigHelper
    include SolutionsHelper
    include ::Itil::ProblemHelper
    include Itil::ModulesAssociationHelper
    include ::WorkspacesHelper
    include ::WorkspaceHelper
    include ::Problem::BusinessRuleTestHelper
    include ActiveSupport::Testing::TimeHelpers

    PAGE = 1
    PER_PAGE = 2
    before do
      setup
      Sidekiq::Worker.clear_all
      requester
      problem
    end
    def wrap_cname(params)
      { :problem => params }
    end
    def requester
      @user ||= add_new_user(@account)
    end
    def set_agent_locale_to_english
      @agent.language = "en"
      @agent.save
    end
    def set_agent_locale_to_french
      @agent.language = "fr"
      @agent.save
    end
    def problem_params
      @create_group ||= create_group_with_agents(@account, :agent_list => ([@agent.id]))
      params_hash = { :requester_id => @user.id, :subject => ("New Problem #{(Time.zone.now.to_f * 1000).to_i}"), :status => 1, :priority => 1, :impact => 1, :due_by => (DateTime.now + 1.day).utc.iso8601, :agent_id => @agent.id, :group_id => @create_group.id, :description => "<p>Testing</p>", :known_error => false }
      params_hash
    end

    def create_entity
      create_problem
    end

    def build_fixture_attachment(filename = 'image33kb.jpg', filetype = 'image/jpg')
      file = fixture_file_upload(filename, filetype)
      attachment = @account.safe_send(:attachments).build({ content: file, attachable_type: 'UserDraft' })
      attachment.content_file_size = file.size
      attachment.skip_virus_detection = true
      attachment.save
      attachment
    end

    it("index problem") do
      problem = create_problem
      get(:index, controller_params(:type => "PROBLEM"))
      result = parse_response(@response.body)
      expect(result["problems"].map { |x| x["id"] }.include?(problem.display_id)).to(eq(true))
      assert_response(200)
    end
    it("show problem") do
      get(:show, controller_params(:id => problem.display_id, :type => "PROBLEM"))
      expect((parse_response(@response.body)["problem"]["id"] == problem.display_id)).to(be_truthy)
      assert_response(200)
    end
    it("show object not present problem") do
      get(:show, controller_params(:id => 999999, :type => "PROBLEM"))
      assert_response(404)
    end
    it("create json match problem") do
      params = problem_params
      post(:create, construct_params({ :type => "PROBLEM" }, params))
      result = JSON.parse(response.body)
      problem = Itil::Problem.find_by(:display_id => result["problem"]["id"])
      expect(result).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, :view => :public_api_show, :root => :problem))
      assert_response(201)
    end
    it("create with owner id not in group") do
      group = create_group(@account)
      params = problem_params.merge!(:group_id => group.id)
      post(:create, construct_params({ :type => "PROBLEM" }, params))
      match_json([bad_request_error_pattern("agent_id", "Assigned agent isn't a member of the group.")])
      assert_response(400)
    end
    def assert_for_email_format(problem, options = {})
      if options[:first_name] then
        assert_equal(problem.requester.first_name, options[:first_name])
      end
      if options[:last_name] then
        assert_equal(problem.requester.last_name, options[:last_name])
      end
      assert_equal(problem.requester.email, options[:email])
    end
    it("create for private api with firstname email format") do
      begin
        (stub_private_api
        first_name = "Testname"
        email = "#{Time.now.to_i}test@test.com"
        email_format = "#{first_name} <#{email}>"
        params = problem_params.merge!(:email => email_format)
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        assert_response(201)
        result = JSON.parse(response.body)
        problem = @account.reload.problems.find_by(:display_id => result["problem"]["id"])
        assert_for_email_format(problem, :first_name => first_name, :email => email))
      ensure
        (stub_public_api
        problem&.requester&.destroy
        problem&.destroy)
      end
    end
    it("create for private api with firstname lastname email format") do
      begin
        (stub_private_api
        first_name = "Testfirstname"
        last_name = "Testlastname"
        email = "#{Time.now.to_i}test@test.com"
        email_format = "#{first_name} #{last_name} <#{email}>"
        params = problem_params.merge!(:email => email_format)
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        assert_response(201)
        result = JSON.parse(response.body)
        problem = @account.reload.problems.find_by(:display_id => result["problem"]["id"])
        assert_for_email_format(problem, :first_name => first_name, :email => email, :last_name => last_name))
      ensure
        (stub_public_api
        problem&.requester&.destroy
        problem&.destroy)
      end
    end

    def enable_move_ws_checks
      @accessible_workspace = create_workspaces({template_type: 1})
      @agent.user_roles.each do |user_role|
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: @accessible_workspace.display_id}).call
      end
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems manage_problems create_problems move_problems])
      RoleAssignmentService::Create.new({role_hash: {role_id: test_role.id, workspace_id: @accessible_workspace.display_id}, user_obj: @agent}).call
      RoleAssignmentService::Create.new({role_hash: {role_id: test_role.id, workspace_id: Workspace.primary_workspace_display_id}, user_obj: @agent}).call
      @agent.workspace_privileges.create(workspace_id: @accessible_workspace.display_id)
      log_in(@agent)
    end

    def disable_move_ws_checks
      @agent.user_roles.each do |user_role|
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: Workspace.primary_workspace_display_id}).call
      end
      @agent.workspace_privileges.find_by(workspace_id: Workspace.primary_workspace_display_id).try(:destroy)
    end

    def move_ws_values
      pw_id = Workspace.primary_workspace.display_id
      @group = create_group(@account, workspace_id: pw_id)
      @agent_group = @agent.agent_groups.create(group_id: @group.id, observer: false, workspace_id: pw_id)
      @move_problem = create_problem(workspace_id: pw_id)
      @move_params = { workspace_id: pw_id, group_id: @group.id, owner_id: @agent_group.user_id }
    end
    def destroy_move_ws_values
      @group&.destroy
      @agent_group&.destroy
      @move_problem&.destroy
    end
    it("move workspace") do
      begin
        (enable_move_ws_checks
        move_ws_values
        put(:move_workspace, construct_params({ :type => "PROBLEM", :id => @move_problem.display_id }.merge(@move_params), @move_params))
        assert_response(200))
      ensure
        (disable_move_ws_checks
        destroy_move_ws_values)
      end
    end
    it("move ws update fails") do
      begin
        enable_move_ws_checks
        move_ws_values
        allow_any_instance_of(::Itil::Problem).to receive(:save).and_return(false)
        allow_any_instance_of(::Itil::Problem).to receive(:errors).and_return(:error => "Not valid")
        put(:move_workspace, construct_params({ :type => "PROBLEM", :id => @move_problem.display_id }.merge(@move_params), @move_params))
        assert_response(400)
      ensure
        disable_move_ws_checks
        destroy_move_ws_values
      end
    end
    it("move workspace invalid values") do
      begin
        (enable_move_ws_checks
        group = create_group(@account, :workspace_id => Workspace.primary_workspace.display_id)
        problem = create_problem(:workspace_id => Workspace.primary_workspace_display_id)
        invalid_params = { :workspace_id => (Workspace::GLOBAL_WORKSPACE_DISPLAY_ID), :group_id => group.id, :owner_id => @agent.id }
        allow_any_instance_of(Problem::ProblemsController).to receive(:validatable_workspace_id).and_return(nil)
        put(:move_workspace, construct_params({ :type => "PROBLEM", :id => problem.display_id }.merge(invalid_params), invalid_params))
        assert_response(400))
      ensure
        (disable_move_ws_checks
        group&.destroy
        problem&.destroy)
      end
    end
    it("move ws sanities") do
      begin
        (enable_move_ws_checks
        group = create_group(@account, :workspace_id => Workspace.primary_workspace.display_id)
        problem = create_problem(:workspace_id => Workspace.primary_workspace_display_id)
        move_workspace = @account.workspaces.create(:name => "Test move workspace", :account_id => @account.id, :state => Workspace::WORKSPACE_STATE[:active], :template_type => Workspace::TEMPLATE_TYPE[:facilities], :primary => 0)
        params = { :workspace_id => move_workspace.display_id, :group_id => group.id, :owner_id => @agent.id }
        allow_any_instance_of(Problem::ProblemsController).to receive(:validatable_workspace_id).and_return(nil)
        put(:move_workspace, construct_params({ :type => "PROBLEM", :id => problem.display_id }.merge(params), params))
        assert_response(400))
      ensure
        (disable_move_ws_checks
        move_workspace&.destroy
        group&.destroy
        problem&.destroy)
      end
    end
    it("move ws validations") do
      begin
        (enable_move_ws_checks
        group = create_group(@account, :workspace_id => Workspace.primary_workspace.display_id)
        problem = create_problem(:workspace_id => Workspace.primary_workspace_display_id)
        params = { :workspace_id => "\#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}", :group_id => "\#{group.id}", :owner_id => "\#{@agent.id}" }
        allow_any_instance_of(Problem::ProblemsController).to receive(:validatable_workspace_id).and_return(nil)
        put(:move_workspace, construct_params({ :type => "PROBLEM", :id => problem.display_id }.merge(params), params))
        assert_response(400))
      ensure
        (disable_move_ws_checks
        group&.destroy
        problem&.destroy)
      end
    end
    it("create for private api with email format") do
      begin
        (stub_private_api
        email = "#{Time.now.to_i}test@test.com"
        params = problem_params.merge!(:email => ("<#{email}>"))
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        assert_response(201)
        result = JSON.parse(response.body)
        problem = @account.reload.problems.find_by(:display_id => result["problem"]["id"])
        assert_for_email_format(problem, :email => email))
      ensure
        (stub_public_api
        problem&.requester&.destroy
        problem&.destroy)
      end
    end
    it("create for private api with plain email format") do
      begin
        (stub_private_api
        email = "#{Time.now.to_i}test@test.com"
        params = problem_params.merge!(:email => email)
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        assert_response(201)
        result = JSON.parse(response.body)
        problem = @account.reload.problems.find_by(:display_id => result["problem"]["id"])
        assert_for_email_format(problem, :email => email))
      ensure
        (stub_public_api
        problem&.requester&.destroy
        problem&.destroy)
      end
    end
    it("create for public api with firstname email format") do
      first_name = "Testname"
      email = "#{Time.now.to_i}test@test.com"
      email_format = "#{first_name} <#{email}>"
      params = problem_params.merge!(:email => email_format)
      post(:create, construct_params({ :type => "PROBLEM" }, params))
      assert_response(400)
    end
    it("create for public api with firstname lastname email format") do
      first_name = "Testfirstname"
      last_name = "Testlastname"
      email = "#{Time.now.to_i}test@test.com"
      email_format = "#{first_name} #{last_name} <#{email}>"
      params = problem_params.merge!(:email => email_format)
      post(:create, construct_params({ :type => "PROBLEM" }, params))
      assert_response(400)
    end
    it("create for public api with email format") do
      email = "#{Time.now.to_i}test@test.com"
      params = problem_params.merge!(:email => ("<#{email}>"))
      post(:create, construct_params({ :type => "PROBLEM" }, params))
      assert_response(400)
    end
    it("create for public api with plain email format") do
      begin
        (email = "#{Time.now.to_i}test@test.com"
        params = problem_params.merge!(:email => email)
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        assert_response(201)
        result = JSON.parse(response.body)
        problem = @account.reload.problems.find_by(:display_id => result["problem"]["id"])
        assert_for_email_format(problem, :email => email))
      ensure
        (problem&.requester&.destroy
        problem&.destroy)
      end
    end
    it 'create for public api without description should set description to empty string' do
      make_problem_field_required('default_description', false)
      params_hash = { email: Faker::Internet.email, subject: ("New Problem #{(Time.zone.now.to_f * 1000).to_i}"), status: 1, priority: 1, impact: 1, due_by: (DateTime.now + 1.day).utc.iso8601, known_error: false }
      post(:create, construct_params({ type: 'PROBLEM' }, params_hash))
      response_hash = JSON.parse(response.body)
      expect(response_hash['problem']['description']).to eq('')
      expect(response_hash['problem']['description_text']).to eq('')
    end
    it 'create for private api without description should set description to empty string'  do
      stub_private_api
      make_problem_field_required('default_description', false)
      params_hash = { email: Faker::Internet.email, subject: ("New Problem #{(Time.zone.now.to_f * 1000).to_i}"), status: 1, priority: 1, impact: 1, due_by: (DateTime.now + 1.day).utc.iso8601, known_error: false }
      post(:create, construct_params({ type: 'PROBLEM' }, params_hash))
      response_hash = JSON.parse(response.body)
      expect(response_hash['problem']['description']).to eq('')
      expect(response_hash['problem']['description_text']).to eq('')
    ensure
      stub_public_api
    end
    it("index with my open problem") do
      params_hash = problem_params
      params_hash[:agent_id] = @agent.id
      problem = create_problem(params_hash)
      get(:index, controller_params(:filter_name => "my_open", :type => "PROBLEM"))
      response = parse_response(@response.body)
      expect(response["problems"].map { |x| x["id"] }.include?(problem.display_id)).to(eq(true))
      assert_response(200)
    end
    it("index with change requested problem") do
      params_hash = problem_params
      params_hash[:status] = 2
      problem = create_problem(params_hash)
      get(:index, controller_params(:filter_name => "change_requested", :type => "PROBLEM"))
      response = parse_response(@response.body)
      expect(response["problems"].map { |x| x["id"] }.include?(problem.display_id)).to(eq(true))
      assert_response(200)
    end
    it("index with unassigned problem") do
      params_hash = problem_params
      params_hash.delete(:agent_id)
      problem = create_problem(params_hash)
      get(:index, controller_params(:filter_name => "unassigned", :type => "PROBLEM"))
      response = parse_response(@response.body)
      expect(response["problems"].map { |x| x["id"] }.include?(problem.display_id)).to(eq(true))
      assert_response(200)
    end
    it("index with known error problem") do
      params_hash = problem_params
      params_hash = params_hash.merge!(:known_error => true, :owner_id => @agent.id)
      problem = create_problem(params_hash)
      get(:index, controller_params(:filter_name => "known_error", :type => "PROBLEM"))
      response = parse_response(@response.body)
      expect(response["problems"].map { |x| x["id"] }.include?(problem.display_id)).to(eq(true))
      assert_response(200)
    end
    it("index with closed problem") do
      params_hash = problem_params
      params_hash[:status] = Itil::ProblemConstants::CLOSED
      problem = create_problem(params_hash)
      get(:index, controller_params(:filter_name => "closed", :type => "PROBLEM"))
      response = parse_response(@response.body)
      expect(response["problems"].map { |x| x["id"] }.include?(problem.display_id)).to(eq(true))
      assert_response(200)
    end
    it("index with deleted problem") do
      problem = create_problem
      problem.update(:deleted => true)
      get(:index, controller_params(:filter_name => "deleted", :type => "PROBLEM"))
      response = parse_response(@response.body)
      expect(response["problems"].map { |x| x["id"] }.include?(problem.display_id)).to(eq(true))
      assert_response(200)
    end
    it("index with default filter order type problem") do
      Itil::Problem.update_all(:deleted => true)
      problem = create_problem
      problem.update(:created_at => 1.months.ago)
      get(:index, controller_params(:order_type => "asc", :type => "PROBLEM"))
      response = parse_response(@response.body)
      expect(response["problems"].map { |x| x["id"] }.include?(problem.display_id)).to(eq(true))
      assert_response(200)
    end
    it("index with dates problem") do
      problem = create_problem
      get(:index, controller_params(updated_since: 1.second.ago.iso8601, type: 'PROBLEM'))
      response = parse_response(@response.body)
      expect(response["problems"].map { |x| x["id"] }.include?(problem.display_id)).to(eq(true))
      assert_response(200)
      time_sting = 1.days.from_now.iso8601
      problem.update_columns(:updated_at => time_sting.to_date)
      get(:index, controller_params(:updated_since => time_sting.to_date, :type => "PROBLEM"))
      response = parse_response(@response.body)
      expect(response["problems"].map { |x| x["id"] }.include?(problem.display_id)).to(eq(true))
      assert_response(200)
      time_sting = 1.months.from_now.iso8601
      problem.update_columns(:updated_at => time_sting.to_date)
      get(:index, controller_params(:updated_since => time_sting.to_date, :type => "PROBLEM"))
      response = parse_response(@response.body)
      expect(response["problems"].map { |x| x["id"] }.include?(problem.display_id)).to(eq(true))
      assert_response(200)
    end
    it("destroy invalid id problem") do
      delete(:destroy, construct_params(:id => "78798", :type => "PROBLEM"))
      assert_response(:missing)
    end
    it("destroy problem") do
      problem = create_problem(problem_params)
      problem.reload
      delete(:destroy, construct_params(:id => problem.display_id, :type => "PROBLEM"))
      assert_response(204)
    end
    it("restore problem") do
      problem = create_problem(problem_params)
      problem.update(:deleted => true)
      put(:restore, construct_params(:id => problem.display_id, :type => "PROBLEM"))
      assert_response(204)
    end
    it("update empty params problem") do
      params_hash = {}
      put(:update, construct_params({ id: problem.display_id, type: 'PROBLEM' }, params_hash))
      assert_response(400)
    end
    it("update extra params invalid problem") do
      params_hash = update_problem_params_hash.merge(:junk => "test", :description_html => "test")
      put(:update, construct_params({ id: problem.display_id, type: 'PROBLEM' }, params_hash))
      assert_response(400)
    end
    it("update email format invalid problem") do
      params_hash = update_problem_params_hash.merge(:email => "test@", :requester_id => nil)
      put(:update, construct_params({ id: problem.display_id, type: 'PROBLEM' }, params_hash))
      assert_response(400)
    end
    it("update presence requester id invalid problem") do
      params_hash = update_problem_params_hash.except(:email).merge(:requester_id => nil)
      put(:update, construct_params({ id: problem.display_id, type: 'PROBLEM' }, params_hash))
      assert_response(400)
    end
    it("update numericality invalid problem") do
      params_hash = update_problem_params_hash.merge(:requester_id => "yu", :agent_id => "io", :group_id => "g")
      put(:update, construct_params({ id: problem.display_id, type: 'PROBLEM' }, params_hash))
      assert_response(400)
    end
    it("update problem") do
      problem = create_problem(problem_params)
      params_hash = update_problem_params_hash.merge(:category => "Hardware", :sub_category => "Computer", :item_category => "Mac")
      params_hash = params_hash.merge!(:id => problem.display_id, :type => "PROBLEM")
      put(:update, construct_params(params_hash))
      result = JSON.parse(response.body)
      problem = Itil::Problem.find_by(:display_id => problem.display_id)
      expect(result).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, :view => :public_api_show, :root => :problem))
      assert_response(200)
    end
    it("create problem with attachment") do
      param_hash = problem_params
      file = fixture_file_upload("attachment.txt", "plain/text", :binary)
      file2 = fixture_file_upload("image33kb.jpg", "image/jpg")
      param_hash = param_hash.merge!(:attachments => ([file, file2]))
      allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      post(:create, construct_params({ :type => "PROBLEM" }, param_hash))

      response = parse_response(@response.body)
      assert_response(201)
    end

    it 'create problem with invalid attachment size' do
      stub_public_api
      allow_any_instance_of(ActionDispatch::Http::UploadedFile).to(receive(:size).and_return(60_000_000))
      param_hash = problem_params
      file = fixture_file_upload('attachment.txt', 'plain/text', :binary)
      param_hash[:attachments] = [file]
      @request.env['CONTENT_TYPE'] = 'multipart/form-data'
      post(:create, construct_params({ type: 'PROBLEM' }, param_hash))
      assert_response(400)
      match_json([bad_request_error_pattern('attachments', nil, append_msg: "Total attachment(s) size is #{(60_000_000 / (1024 * 1024).to_f).round(1)} MB, it should not exceed #{AccountConstants.max_attachment_size_limit} MB", code: :invalid_size)])
    end
    it("create problem with asset") do
      item_type = @account.ci_types.first
      config_item = item_type.config_items.build(:name => Faker::Name.name)
      config_item.save!
      params = problem_params.merge(:assets => ([{ :display_id => config_item.display_id }]))
      post(:create, construct_params({ :type => "PROBLEM" }, params))
      assert_response(201)
    end
    it("update problem with asset") do
      item_type = @account.ci_types.first
      config_item = item_type.config_items.build(:name => Faker::Name.name)
      config_item.save!
      params_hash = problem_params.merge(:assets => ([{ :display_id => config_item.display_id }]))
      problem = create_problem
      put(:update, construct_params({ :type => "PROBLEM", :id => problem.display_id }, params_hash))
      assert_response(200)
    end
    it("create analysis details problem") do
      param_hash = problem_params
      param_hash = param_hash.merge!(:analysis_fields => ({ :problem_cause => ({ :description => "<div>test problem cause</div>" }), :problem_symptom => ({ :description => "<div>test problem symptoms</div>" }), :problem_impact => ({ :description => "<b>test problem impact</b>" }) }))
      post(:create, construct_params({ :type => "PROBLEM" }, param_hash))
      assert_response(201)
    end
    it("private api problem form fields for content and displayed to agents") do
      begin
        (stub_private_api
        get(:api_form_fields, controller_params(:type => "problem"))
        result = JSON.parse(response.body)["problem_fields"]
        assert_response(200)
        result.each do |item|
          expect(item["content"]).to(be_nil)
          expect(true).to(eq(item["displayed_to_agents"]))
        end)
      ensure
        stub_public_api
      end
    end
    it("public api problem form fields should not have content and displayed to agents") do
      get(:api_form_fields, controller_params(:type => "problem"))
      result = JSON.parse(response.body)["problem_fields"]
      assert_response(200)
      result.each do |item|
        expect(item.keys.exclude?("content")).to(eq(true))
        expect(item.keys.exclude?("displayed_to_agents")).to(eq(true))
      end
    end
    it("create with problems without planned start date and end date") { nil }
    it("create analysis details with attachment problem") do
      param_hash = problem_params
      file = fixture_file_upload("attachment.txt", "plain/text", :binary)
      file2 = fixture_file_upload("image33kb.jpg", "image/jpg")
      param_hash = param_hash.merge!(:analysis_fields => ({ :problem_cause => ({ :description => "<div>test problem cause</div>", :attachments => ([file, file2]) }) }))
      allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      post(:create, construct_params({ :type => "PROBLEM" }, param_hash))

      response = parse_response(@response.body)
      assert_response(201)
      expect(2).to(eq(Itil::Problem.find_by(:display_id => response["problem"]["id"]).problem_cause.attachments.count))
    end
    it("update analysis details problem") do
      params_hash = problem_params
      params_hash = params_hash.merge!(:analysis_fields => ({ :problem_cause => ({ :description => "<div>test problem cause</div>" }) }))
      problem = create_problem(params_hash)
      update_params_hash = {}
      update_desc = "<div>Updated test problem cause</div>"
      update_params_hash = update_params_hash.merge!(:id => problem.display_id, :type => "PROBLEM", :analysis_fields => ({ :problem_cause => ({ :description => update_desc }) }))
      put(:update, construct_params(update_params_hash))
      response = parse_response(@response.body)
      expect(update_desc).to(eq(Itil::Problem.find_by(:display_id => response["problem"]["id"]).problem_cause.description_html))
      assert_response(200)
    end
    it("create with invalid due by problem") do
      travel_to(Time.zone.local(2024, 6, 15, 14, 30, 0)) do
        params = problem_params.merge(due_by: (Time.zone.now - 2.days).iso8601)
        post(:create, construct_params({ type: 'PROBLEM' }, params))
        assert_response(400)
      end
    end
    it("create invalid user id problem") do
      params = update_problem_params_hash.except(:requester_id).merge(:requester_id => 898999, :type => "PROBLEM")
      post(:create, construct_params(params))
      assert_response(400)
    end
    it("update with invalid attachment params format problem") do
      params = update_problem_params_hash
      params = params.merge("attachments" => ([1, 2]), :agent_id => @agent.id)
      put(:update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params))
      assert_response(400)
      match_json([bad_request_error_pattern_with_nested_field('attachments', '[0]', 'It should be of type valid file format', code: :array_datatype_mismatch)])
    end
    it("update with invalid field problem") do
      params = { test123: 'test', id: problem.display_id, type: 'PROBLEM' }
      put(:update, construct_params(params))
      assert_response(400)
    end
    it("filtered index") do
      post(:filtered_index, controller_params("list_headers" => true, "version" => "private", "type" => "PROBLEM"))
      assert_response(200)
    end
    it("fetch priority dropdown values") do
      begin
        (priority_field = @account.problem_fields.find_by(:field_type => "default_priority")
        priority_field.field_options = {}
        options = [{ "value" => "Low", "enabled" => true, "option_id" => 1 }]
        priority_field.field_options = { "choices" => options }
        priority_field.save
        get(:fetch_drop_down_values, controller_params(:assign => "priority", :type => "PROBLEM"))
        response_data = JSON.parse(response.body)
        expect(response_data.detect { |i| (i["id"] == 1) }["name"]).to(eq(options.detect { |i| (i["option_id"] == 1) }["value"])))
      ensure
        priority_field.update_column(:field_options, nil)
      end
    end
    it('export case for msp') do
      stub_private_api
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
      allow(Portal).to receive(:current).and_return(Portal.first)
      allow_any_instance_of(Portal).to receive(:portal_url).and_return(Portal.first.account.full_domain)
      allow_any_instance_of(Portal).to receive(:main_portal).and_return(false)
      allow_any_instance_of(ProblemsController).to(receive(:validate_export_params).and_return(true))
      allow_any_instance_of(ProblemsController).to(receive(:sanitize_export_params).and_return(true))
      allow_any_instance_of(ProblemsController).to(receive(:main_portal?).and_return(false))
      params = get_export_params('PROBLEM', 'problem/problems')
      allow_any_instance_of(ProblemsController).to receive(:params).and_return(params)
      post(:export, controller_params(version: 'private', type:'PROBLEM', 'problem': params))
      expect(::Export::Base.jobs.first['args'].first['portal_url']).to eq(Portal.current.portal_url)
    end
    it('export case for non msp') do
      stub_private_api
      allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
      allow_any_instance_of(ProblemsController).to(receive(:validate_export_params).and_return(true))
      allow_any_instance_of(ProblemsController).to(receive(:sanitize_export_params).and_return(true))
      allow_any_instance_of(ProblemsController).to(receive(:main_portal?).and_return(true))
      params = get_export_params('PROBLEM', 'problem/problems')
      allow_any_instance_of(ProblemsController).to receive(:params).and_return(params)
      post(:export, controller_params(version: 'private', type:'PROBLEM', 'problem': params))
      expect(::Export::Base.jobs.first['args'].first['portal_url']).to eq(Account.current.full_domain)
    end
    it("update with priority low problem") do
      params_hash = update_problem_params_hash
      params_hash = params_hash.merge(priority: 1, id: problem.display_id, type: 'PROBLEM')
      put(:update, construct_params(params_hash))
      expect((problem.reload.priority == 1)).to(be_truthy)
      assert_response(200)
    end
    it("update with priority medium problem") do
      params_hash = update_problem_params_hash
      params_hash = params_hash.merge(priority: 2, id: problem.display_id, type: 'PROBLEM')
      put(:update, construct_params(params_hash))
      expect((problem.reload.priority == 2)).to(be_truthy)
      assert_response(200)
    end
    it("update with invalid priority problem") do
      params_hash = update_problem_params_hash
      params_hash = params_hash.merge(priority: 5, id: problem.display_id, type: 'PROBLEM')
      put(:update, construct_params(params_hash))
      assert_response(400)
    end
    it("update with known error problem") do
      params_hash = update_problem_params_hash
      params_hash = params_hash.merge(known_error: true, id: problem.display_id, type: 'PROBLEM')
      put(:update, construct_params(params_hash))
      assert_response(200)
      expect((problem.reload.known_error == true)).to(be_truthy)
    end
    it("update with invalid known error problem") do
      params_hash = { :known_error => Faker::Lorem.words(number: 2).join(" ") }
      put(:update, construct_params({ type: 'PROBLEM', id: problem.display_id }, params_hash))
      assert_response(400)
    end
    it("update with invalid status problem") do
      params_hash = { status: 'false', id: problem.display_id, type: 'PROBLEM' }
      put(:update, construct_params(params_hash))
      assert_response(400)
    end
    it("update with invalid agent problem") do
      params_hash = { agent_id: 11118, id: problem.display_id, type: 'PROBLEM' }
      put(:update, construct_params(params_hash))
      assert_response(400)
    end
    it("update with agent id not in group") do
      group = create_group(@account)
      params_hash = update_problem_params_hash
      params_hash = params_hash.merge(agent_id: @agent.id, group_id: group.id, id: problem.display_id, type: 'PROBLEM')
      put(:update, construct_params(params_hash))
      match_json([bad_request_error_pattern("agent_id", "Assigned agent isn't a member of the group.")])
      assert_response(400)
    end
    it("restore load object not present problem") do
      put(:restore, construct_params(:id => 1999, :type => "PROBLEM"))
      assert_response(:missing)
      expect(@response.body).to(eq(""))
    end
    it("get problem fields") do
      get(:api_form_fields, controller_params(:type => "problem"))
      assert_response(200)
    end
    it("quick update of group for problem success") do
      begin
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems manage_problems create_problems])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        test_problem = create_problem
        group = create_group_with_agents(@account, agent_list: [agent.id])
        params = { id: test_problem.display_id, value: group.id, assign: 'agent_group' }
        put(:quick_assign, construct_params(params.merge(:type => "PROBLEM", :problem => params)))
        response_data = JSON.parse(response.body)
        test_problem.reload
        expect(true).to(eq(response_data["success"]))
        expect(group.id).to(eq(test_problem.group_id))
        expect(test_problem.owner_id).to(be_nil)
      ensure
        test_problem.destroy
      end
    end
    it("quick update of group for problem failure") do
      begin
        (test_problem = create_problem
        params = { :id => test_problem.display_id, :value => Faker::Number.number(digits: 21), :assign => "agent_group" }
        put(:quick_assign, construct_params(params.merge(:type => "PROBLEM", :problem => params)))
        response_data = JSON.parse(response.body)
        expect(false).to(eq(response_data["success"]))
        expect(I18n.t("cmdb.contract.invalid_group_id")).to(eq(response_data["failed_flash"][0])))
      ensure
        test_problem.destroy
      end
    end
    it("quick update of agent for problem success") do
      begin
        (test_problem = create_problem
        user_id = User.first.id
        params = { :id => test_problem.display_id, :value => 0, :sub_value => user_id, :assign => "agent_group" }
        put(:quick_assign, construct_params(params.merge(:type => "PROBLEM", :problem => params)))
        response_data = JSON.parse(response.body)
        test_problem.reload
        expect(true).to(eq(response_data["success"]))
        expect(user_id).to(eq(test_problem.owner_id))
        expect(test_problem.group_id).to(be_nil))
      ensure
        test_problem.destroy
      end
    end
    it("quick update of agent for problem failure") do
      begin
        (test_problem = create_problem
        params = { :id => test_problem.display_id, :value => 0, :sub_value => Faker::Number.number(digits: 21), :assign => "agent_group" }
        put(:quick_assign, construct_params(params.merge(:type => "PROBLEM", :problem => params)))
        response_data = JSON.parse(response.body)
        expect(false).to(eq(response_data["success"]))
        expect(I18n.t("itil.change.tasks.invalid_agent")).to(eq(response_data["failed_flash"][0])))
      ensure
        test_problem.destroy
      end
    end
    it("quick update of group agent for problem with no agent and group success") do
      begin
        (test_problem = create_problem
        params = { :id => test_problem.display_id, :value => 0, :sub_value => 0, :assign => "agent_group" }
        put(:quick_assign, construct_params(params.merge(:type => "PROBLEM", :problem => params)))
        response_data = JSON.parse(response.body)
        test_problem.reload
        expect(true).to(eq(response_data["success"]))
        expect(test_problem.owner_id).to(be_nil)
        expect(test_problem.group_id).to(be_nil))
      ensure
        test_problem.destroy
      end
    end
    it("quick update of group agent for problem failure") do
      begin
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems manage_problems create_problems])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        test_problem = create_problem
        group = create_group_with_agents(@account, agent_list: [agent.id])
        user_id = User.first.id
        params = { id: test_problem.display_id, value: group.id, sub_value: user_id, assign: 'agent_group' }
        put(:quick_assign, construct_params(params.merge(:type => "PROBLEM", :problem => params)))
        response_data = JSON.parse(response.body)
        expect(false).to(eq(response_data["success"]))
        expect(I18n.t('cmdb.import.errors.agent_group_mismatch')).to(eq(response_data['failed_flash'][0]))
      ensure
        test_problem.destroy
      end
    end
    it("quick update of group agent for problem with valid agent from group success") do
      begin
        test_problem = create_problem
        group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: Account.current.agents.ids)
        agent_id = group.agents.last.id
        params = { :id => test_problem.display_id, :value => group.id, :sub_value => agent_id, :assign => "agent_group" }
        put(:quick_assign, construct_params(params.merge(:type => "PROBLEM", :problem => params)))
        response_data = JSON.parse(response.body)
        test_problem.reload
        expect(true).to(eq(response_data["success"]))
        expect(agent_id).to(eq(test_problem.owner_id))
        expect(group.id).to(eq(test_problem.group_id))
      ensure
        (test_problem.destroy
        group.delete)
      end
    end
    it("quick update of group agent for problem with valid agent as observer from group failure") do
      begin
        test_problem = create_problem
        group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: Account.current.agents.ids)
        agent_id = group.agents.last.id
        agentgroup = AgentGroup.find_by(:user_id => agent_id, :group_id => group.id)
        agentgroup.observer = true
        agentgroup.save!
        params = { :id => test_problem.display_id, :value => group.id, :sub_value => agent_id, :assign => "agent_group" }
        put(:quick_assign, construct_params(params.merge(:type => "PROBLEM", :problem => params)))
        response_data = JSON.parse(response.body)
        expect(false).to(eq(response_data["success"]))
        expect(I18n.t('cmdb.import.errors.agent_group_mismatch')).to(eq(response_data['failed_flash'][0]))
      ensure
        (test_problem.destroy
        group.delete
        agentgroup.delete)
      end
    end
    it("quick update of group agent for problem with mandatory group agent failure") do
      begin
        (make_problem_field("default_group", true)
        make_problem_field("default_agent", true)
        test_problem = create_problem
        params = { :id => test_problem.display_id, :value => 0, :sub_value => 0, :assign => "agent_group" }
        put(:quick_assign, construct_params(params.merge(:type => "PROBLEM", :problem => params)))
        response_data = JSON.parse(response.body)
        expect(false).to(eq(response_data["success"]))
        expect(I18n.t("js_translations.ticket_table_ui.mandatory_group_error")).to(eq(response_data["failed_flash"][0]))
        expect(I18n.t("js_translations.ticket_table_ui.mandatory_agent_error")).to(eq(response_data["failed_flash"][1])))
      ensure
        (test_problem.destroy
        make_problem_field("default_group", false)
        make_problem_field("default_agent", false))
      end
    end
    it("quick update of group agent for problem with mandatory agent group success") do
      begin
        test_problem = create_problem
        make_problem_field("default_group", true)
        group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: Account.current.agents.ids)
        agent_id = group.agents.last.id
        params = { :id => test_problem.display_id, :value => group.id, :sub_value => agent_id, :assign => "agent_group" }
        put(:quick_assign, construct_params(params.merge(:type => "PROBLEM", :problem => params)))
        response_data = JSON.parse(response.body)
        test_problem.reload
        expect(true).to(eq(response_data["success"]))
        expect(agent_id).to(eq(test_problem.owner_id))
        expect(group.id).to(eq(test_problem.group_id))
      ensure
        (test_problem.destroy
        make_problem_field("default_group", false)
        group.delete)
      end
    end
    def make_problem_field(field_type, required)
      @account.problem_fields.find_by(:field_type => field_type).update(:required => required)
    end
    it("private api search") do
      begin
        (subject = (Faker::Lorem.word + Time.zone.now.to_s)
        problem = create_problem(:subject => subject)
        stub_search_service_request([problem.id], "problem")
        get(:itil_search, controller_params(:type => "PROBLEM", :q => subject))
        assert_response(200)
        response_problem = JSON.parse(response.body)["problems"]
        expect(1).to(eq(response_problem.length))
        expect(problem.display_id).to(eq(response_problem.first["id"])))
      ensure
        problem.destroy
      end
    end
    it("private index problem with pagination") do
      begin
        (stub_private_api
        get(:index, controller_params(:type => "PROBLEM", :page => (PAGE), :per_page => (PER_PAGE)))
        meta = JSON.parse(response.body)["meta"]
        problems = JSON.parse(response.body)["problems"]
        assert_response(200)
        assert_for_list_pagination(meta, problems))
      ensure
        stub_public_api
      end
    end
    def assert_for_list_pagination(meta, problems)
      assert(meta["total_items"].present?)
      assert(meta["total_pages"].present?)
      assert(meta["current_page"].present?)
      assert((problems.length <= PER_PAGE))
      if (meta["total_items"] > (PAGE * PER_PAGE)) then
        assert(response.headers["Link"].present?)
      end
    end
    it("problem before nullifcation of email config destroy") do
      email_config = create_email_config
      problem = create_problem
      problem.email_config_id = email_config.id
      problem.save
      email_config.destroy
      get(:show, controller_params(:id => problem.display_id, :type => "PROBLEM"))
      expect((parse_response(@response.body)["problem"]["id"] == problem.display_id)).to(be_truthy)
      assert_response(200)
      expect(email_config.id).to(eq(problem.reload.email_config_id))
    end
    def ensure_block_for_translation_cases
      set_agent_locale_to_english
      I18n.locale = "en"
      stub_public_api
    end
    it("private api problem form fields translations") do
      begin
        (stub_private_api
        set_agent_locale_to_french
        request.headers['Accept-Language'] = 'fr'
        get(:api_form_fields, controller_params(:type => "problem"))
        form_fields = @account.problem_fields_from_cache
        result = JSON.parse(response.body)["problem_fields"]
        assert_response(200)
        expect(:fr).to(eq(I18n.locale))
        result.each do |item|
          field = form_fields.find { |field| (field.id == item["id"]) }
          expect(field&.translated_label).to(eq(item["label"]))
        end)
      ensure
        ensure_block_for_translation_cases
      end
    end
    it("private index problem with translations") do
      begin
        (stub_private_api
        set_agent_locale_to_french
        request.headers['Accept-Language'] = 'fr'
        get(:index, controller_params(:type => "PROBLEM"))
        problems = @account.problems
        result = JSON.parse(response.body)["problems"]
        assert_response(200)
        expect(:fr).to(eq(I18n.locale))
        result.each do |item|
          selected_problem = problems.find { |problem| (problem.display_id == item["id"]) }
          expect(selected_problem&.status_name).to(eq(item["status_name"]))
          expect(selected_problem&.priority_name).to(eq(item["priority_name"]))
        end)
      ensure
        ensure_block_for_translation_cases
      end
    end
    it("private index with include") do
      begin
        (stub_private_api
        get(:index, controller_params(:type => "PROBLEM", :include => "requester"))
        result = JSON.parse(response.body)["problems"]
        assert_response(200)
        result.each { |prob| expect(prob.key?("requester")).to(eq(true)) })
      ensure
        stub_public_api
      end
    end
    it("private index with wrong format include") do
      begin
        (stub_private_api
        get(:index, controller_params(:type => "PROBLEM", :include => 123))
        assert_response(400))
      ensure
        stub_public_api
      end
    end
    it("private index with empty include") do
      begin
        (stub_private_api
        get(:index, controller_params(:type => "PROBLEM", :include => ""))
        assert_response(200))
      ensure
        stub_public_api
      end
    end
    it("private index with invalid include") do
      begin
        (stub_private_api
        get(:index, controller_params(:type => "PROBLEM", :include => "agent"))
        assert_response(400))
      ensure
        stub_public_api
      end
    end
    def assert_for_status_priority_name(response_problem, problem)
      assert_equal(response_problem["status_name"], problem.status_name)
      assert_equal(response_problem["priority_name"], problem.priority_name)
    end
    def assert_for_api_search_with_translations(response_problems, problem)
      assert_response(200)
      assert_equal(I18n.locale, :fr)
      response_problems.each do |item|
        assert_for_status_priority_name(item, problem)
      end
    end
    it("private api search with translations") do
      begin
        (stub_private_api
        set_agent_locale_to_french
        subject = (Faker::Lorem.word + Time.zone.now.to_s)
        problem = create_problem(:subject => subject)
        stub_search_service_request([problem.id], "problem")
        get(:itil_search, controller_params(:type => "PROBLEM", :q => subject))
        response_problems = JSON.parse(response.body)["problems"]
        assert_for_api_search_with_translations(response_problems, problem))
      ensure
        (ensure_block_for_translation_cases
        problem.destroy)
      end
    end
    it("private show with translations") do
      begin
        (stub_private_api
        set_agent_locale_to_french
        problem = create_problem
        get(:show, controller_params(:type => "PROBLEM", :id => problem.display_id))
        assert_response(200)
        expect(:fr).to(eq(I18n.locale))
        response_problem = JSON.parse(response.body)["problem"]
        expect(problem.status_name).to(eq(response_problem["status_name"]))
        expect(problem.priority_name).to(eq(response_problem["priority_name"])))
      ensure
        (ensure_block_for_translation_cases
        problem.destroy)
      end
    end
    it("private api create problem with translation") do
      begin
        (stub_private_api
        set_agent_locale_to_french
        params = problem_params.merge!(:type => "PROBLEM")
        post(:create, construct_params(params))
        result = parse_response(@response.body)
        problem = @account.problems.find_by(:display_id => result["problem"]["id"])
        assert_response(201)
        expect(:fr).to(eq(I18n.locale))
        assert_for_status_priority_name(result["problem"], problem))
      ensure
        (ensure_block_for_translation_cases
        problem.destroy)
      end
    end
    def assert_for_create_problem_and_associate_with_ticket(ticket, result, problem)
      assert_response(201)
      assert_equal(ticket.reload.problems_attribute_for_getter, problem.id)
      assert_equal(result['problem']['human_display_id'], problem.human_display_id)
      assert_for_status_priority_name(result['problem'], problem)
    end
    it("private api create problem and associate with ticket") do
      begin
        (stub_private_api
        ticket = create_ticket
        params = problem_params.merge!(:type => "PROBLEM")
        post(:create, construct_params(params.merge!(:ticket_id => ticket.display_id)))
        result = parse_response(@response.body)
        problem = @account.problems.find_by(:display_id => result["problem"]["id"])
        assert_for_create_problem_and_associate_with_ticket(ticket, result, problem))
      ensure
        (stub_public_api
        ticket.destroy
        problem.destroy)
      end
    end
    it("private api create problem and associate with alert ticket") do
      begin
        (stub_private_api
        ticket = create_ticket(:ticket_type => "Alert")
        ticket.save!(:validate => false)
        params = problem_params.merge!(:type => "PROBLEM")
        post(:create, construct_params(params.merge!(:ticket_id => ticket.display_id)))
        result = parse_response(@response.body)
        problem = @account.problems.find_by(:display_id => result["problem"]["id"])
        assert_for_create_problem_and_associate_with_ticket(ticket, result, problem))
      ensure
        (stub_public_api
        ticket&.destroy
        problem&.destroy)
      end
    end
    it("public api create problem and must not associate with ticket") do
      begin
        (ticket = create_ticket
        params = problem_params.merge!(:type => "PROBLEM")
        post(:create, construct_params(params.merge!(:ticket_id => ticket.display_id)))
        result = parse_response(@response.body)
        problem = @account.problems.find_by(:display_id => result["problem"]["id"])
        assert_response(201)
        expect(ticket.reload.itil_ticket.problem_id).to(be_nil))
      ensure
        (ticket.destroy
        problem.destroy)
      end
    end
    it("private api create problem with invalid ticket id") do
      begin
        (stub_private_api
        params = problem_params.merge!(:type => "PROBLEM")
        post(:create, construct_params(params.merge!(:ticket_id => Faker::Number.number(digits: 21))))
        assert_response(400)
        match_json([bad_request_error_pattern("ticket_id", "Ticket does not exist or user not have permission for provided display_id")]))
      ensure
        stub_public_api
      end
    end
    it("private api create problem with service request") do
      begin
        (stub_private_api
        service_ticket = create_ticket(:ticket_type => "Service Request")
        params = problem_params.merge!(:type => "PROBLEM")
        post(:create, construct_params(params.merge!(:ticket_id => service_ticket.display_id)))
        assert_response(400)
        match_json([bad_request_error_pattern("ticket_id", "Only incident ticket and Alert can be associated with problem")]))
      ensure
        (stub_public_api
        service_ticket.destroy)
      end
    end
    it("private api create problem when already associated with ticket") do
      begin
        stub_private_api
        ticket = create_ticket
        map_itil_records(ticket, @account.problems.first.id, :problem, :link)
        params = problem_params.merge!(:type => "PROBLEM")
        post(:create, construct_params(params.merge!(:ticket_id => ticket.display_id)))
        assert_response(400)
        match_json([bad_request_error_pattern('ticket_id', 'Some other problem is associated with this ticket')])
      ensure
        (stub_public_api
        ticket.destroy)
      end
    end
    it("private api create problem with attachments") do
      begin
        (stub_private_api
        params = problem_params
        attachment = build_attachment
        params[:attachments] = [attachment&.id]
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        assert_response(201)
        result = parse_response(@response.body)
        problem = @account.problems.find_by(:display_id => result["problem"]["id"])
        expect(attachment&.reload.attachable_id).to(eq(problem.id))
        expect("Itil::Problem").to(eq(attachment&.attachable_type)))
      ensure
        (stub_public_api
        problem&.destroy
        attachment&.destroy)
      end
    end
    it("private api create problem with invalid attachments") do
      begin
        (stub_private_api
        params = problem_params
        params[:attachments] = [invalid_attachment_id]
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        assert_response(400)
        match_json([bad_request_error_pattern("attachments", nil, :append_msg => "invalid_attachments", :code => :invalid_value)]))
      ensure
        stub_public_api
      end
    end
    it('private api create problem and associate with multiple tickets') do
      begin
        stub_private_api
        ticket_one = create_ticket
        ticket_two = create_ticket
        params = problem_params.merge!(type: 'PROBLEM')
        post(:create, construct_params(params.merge!(ticket_ids: [ ticket_one.display_id, ticket_two.display_id ])))
        result = parse_response(@response.body)
        problem = @account.problems.find_by(display_id: result['problem']['id'])
        assert_for_create_problem_and_associate_with_ticket(ticket_one, result, problem)
        assert_for_create_problem_and_associate_with_ticket(ticket_two, result, problem)
      ensure
        stub_public_api
        ticket.destroy
        problem.destroy
      end
    end
    it('private api create problem and associate multiple tickets with invalid ticket id') do
      begin
        stub_private_api
        ticket = create_ticket
        params = problem_params.merge!({ type: 'PROBLEM', ticket_ids: [ ticket.display_id, Faker::Number.number(digits: 21) ]})
        post(:create, construct_params(params))
        assert_response(400)
        match_json([bad_request_error_pattern('ticket_id', 'Ticket does not exist or user not have permission for provided display_id')])
      ensure
        stub_public_api
      end
    end
    it('private api create problem and associate multiple tickets when a ticket is already associated with a problem') do
      begin
        stub_private_api
        ticket = create_ticket
        map_itil_records(@account.problems.first, ticket.id, :ticket, :link)
        params = problem_params.merge!({ type: 'PROBLEM', ticket_ids: [ticket.display_id] })
        post(:create, construct_params(params))
        assert_response(400)
        match_json([bad_request_error_pattern('already_associated', 'Some other problem(s) is associated with the ticket(s)')])
      ensure
        stub_public_api
        ticket.destroy
      end
    end
    it('private api create problem and associate multiple tickets with invalid ticket type') do
      begin
        stub_private_api
        service_request = create_ticket(ticket_type: 'Service Request')
        params = problem_params.merge!({ type: 'PROBLEM', ticket_ids: [service_request.display_id]})
        post(:create, construct_params(params))
        assert_response(400)
        match_json([bad_request_error_pattern('ticket_ids', 'Only incident tickets can be associated with problem')])
      ensure
        stub_public_api
      end
    end
    it("private api create problem with invalid attachments data type") do
      begin
        (stub_private_api
        params = problem_params
        attachment = build_attachment
        params[:attachments] = attachment&.id
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        assert_response(400)
        match_json([bad_request_error_pattern("attachments", :datatype_mismatch, :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => (Integer))]))
      ensure
        (stub_public_api
        attachment&.destroy)
      end
    end
    it("private api create problem with invalid attachments size") do
      begin
        (stub_private_api
        params = problem_params
        attachment1 = build_attachment
        update_attachment_size(attachment1)
        attachment2 = build_attachment
        update_attachment_size(attachment2, ((30 * 1024) * 1024))
        params[:attachments] = [attachment1&.id, attachment2&.id]
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        assert_response(400)
        match_json([bad_request_error_pattern("attachments", nil, :append_msg => ("Total attachment(s) size is #{(attachment1&.content_file_size + attachment2&.content_file_size)}, it should not exceed #{AccountConstants.max_attachment_size_bytes}"), :code => :invalid_size)]))
      ensure
        (stub_public_api
        attachment1&.destroy
        attachment2&.destroy)
      end
    end
    it("private api create problem with cloud attachments") do
      begin
        (stub_private_api
        params = problem_params
        cloud_hash = { :name => "test1.jpg", :attachment_url => "https://drive.google.com/file/d/test1.jpg", :provider => "google_drive" }
        params[:cloud_attachments] = [cloud_hash]
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        assert_response(201)
        result = parse_response(@response.body)
        problem = @account.problems.find_by(:display_id => result["problem"]["id"])
        cloud_file_problem_ids = Helpdesk::CloudFile.where(:droppable_id => problem.id, :droppable_type => "Itil::Problem").map(&:droppable_id)
        expect(cloud_file_problem_ids.include?(problem.id)).to(eq(true)))
      ensure
        (stub_public_api
        problem&.destroy)
      end
    end
    it("private api update problem with attachments") do
      begin
        (
          stub_private_api
          problem = create_problem(problem_params)
          params = problem_params
          filename = 'image33kb.jpg'
          filetype = 'image/jpg'
          attachment = build_fixture_attachment(filename, filetype)
          params = params.merge!(attachments: [attachment&.id])
          allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
          put(:update, construct_params({ id: problem.display_id, type: 'PROBLEM' }, params))
          attachments_name = problem.reload.attachments.map(&:content_file_name)
          assert_response(200)
          expect(attachments_name.include?(filename)).to(eq(true))
        )
      ensure
        stub_public_api
        problem&.destroy
      end
    end
    it("create problem with custom number datatype as string") do
      begin
        (custom_num_field = create_custom_field("problem", :field_type => "custom_number")
        params = problem_params
        params["custom_fields"] = { :"#{custom_num_field.field_display_name}" => "12345" }
        @account.clear_problem_fields_from_cache
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        assert_response(400)
        response_data = parse_response(response.body)["errors"]
        error_hash = response_data.detect do |h|
          (h["field"] == custom_num_field.field_display_name)
        end
        expect(error_hash["message"]).to(eq("The value provided is of type String.It should be of type Integer")))
      ensure
        custom_num_field.destroy
      end
    end
    it("update problem with custom number datatype as string for public api") do
      begin
        (stub_public_api
        custom_num_field = create_custom_field("problem", :field_type => "custom_number")
        params = problem_params
        problem = create_problem(params)
        params["custom_fields"] = { :"#{custom_num_field.field_display_name}" => "9223372036854775807" }
        @account.clear_problem_fields_from_cache
        put(:update, construct_params({ :id => problem.reload.display_id, :type => "PROBLEM" }, params))
        assert_response(400)
        response_data = parse_response(response.body)["errors"]
        error_hash = response_data.detect do |h|
          (h["field"] == custom_num_field.field_display_name)
        end
        expect(error_hash["message"]).to(eq("The value provided is of type String.It should be of type Integer")))
      ensure
        custom_num_field&.destroy
      end
    end
    it("update problem with custom number datatype as string for private api") do
      begin
        (stub_private_api
        custom_num_field = create_custom_field("problem", :field_type => "custom_number")
        params = problem_params
        problem = create_problem(params)
        params["custom_fields"] = { :"#{custom_num_field.field_display_name}" => "9223372036854775807" }
        @account.clear_problem_fields_from_cache
        put(:update, construct_params({ :id => problem.reload.display_id, :type => "PROBLEM" }, params))
        assert_response(400)
        response_data = parse_response(response.body)["errors"]
        error_hash = response_data.detect do |h|
          (h["field"] == custom_num_field.field_display_name)
        end
        expect(error_hash["message"]).to(eq("The value provided is of type String.It should be of type Integer")))
      ensure
        (stub_public_api
        custom_num_field&.destroy)
      end
    end
    it("update problem with custom number datatype as string for private ember api") do
      begin
        (stub_private_api
        set_authorization_nil
        largest_value = "9223372036854775807"
        custom_num_field = create_custom_field("problem", :field_type => "custom_number")
        params = problem_params
        problem = create_problem(params)
        params["custom_fields"] = { :"#{custom_num_field.field_display_name}" => largest_value }
        @account.clear_problem_fields_from_cache
        put(:update, construct_params({ :id => problem.reload.display_id, :type => "PROBLEM" }, params))
        assert_response(200)
        result = parse_response(@response.body)
        expect(largest_value).to(eq(result["problem"]["custom_fields"]["#{custom_num_field.field_display_name}"])))
      ensure
        (stub_public_api
        custom_num_field&.destroy)
      end
    end
    it("create problem with custom number datatype as string for public api") do
      begin
        (stub_public_api
        custom_num_field = create_custom_field("problem", :field_type => "custom_number")
        params = problem_params
        params["custom_fields"] = { :"#{custom_num_field.field_display_name}" => "9223372036854775807" }
        @account.clear_problem_fields_from_cache
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        assert_response(400)
        response_data = parse_response(response.body)["errors"]
        error_hash = response_data.detect do |h|
          (h["field"] == custom_num_field.field_display_name)
        end
        expect(error_hash["message"]).to(eq("The value provided is of type String.It should be of type Integer")))
      ensure
        custom_num_field&.destroy
      end
    end
    it("create problem with custom number datatype as string for private api") do
      begin
        (stub_private_api
        custom_num_field = create_custom_field("problem", :field_type => "custom_number")
        params = problem_params
        params["custom_fields"] = { :"#{custom_num_field.field_display_name}" => "9223372036854775807" }
        @account.clear_problem_fields_from_cache
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        assert_response(400)
        response_data = parse_response(response.body)["errors"]
        error_hash = response_data.detect do |h|
          (h["field"] == custom_num_field.field_display_name)
        end
        expect(error_hash["message"]).to(eq("The value provided is of type String.It should be of type Integer")))
      ensure
        (stub_public_api
        custom_num_field&.destroy)
      end
    end
    it("create problem with custom number datatype as string for private ember api") do
      begin
        (stub_private_api
        set_authorization_nil
        largest_value = "9223372036854775807"
        custom_num_field = create_custom_field("problem", :field_type => "custom_number")
        params = problem_params
        params["custom_fields"] = { :"#{custom_num_field.field_display_name}" => largest_value }
        @account.clear_problem_fields_from_cache
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        assert_response(201)
        result = parse_response(@response.body)
        expect(largest_value).to(eq(result["problem"]["custom_fields"]["#{custom_num_field.field_display_name}"])))
      ensure
        (stub_public_api
        custom_num_field&.destroy)
      end
    end
    it("show with custom number datatype for public api") do
      begin
        (stub_public_api
        largest_value = 9223372036854775807
        custom_num_field = create_custom_field("problem", :field_type => "custom_number")
        new_problem = problem
        new_problem.custom_field.update(:"#{custom_num_field.column_name}" => largest_value)
        get(:show, controller_params(:id => new_problem.display_id, :type => "PROBLEM"))
        assert_response(200)
        expect(largest_value).to(eq(parse_response(@response.body)["problem"]["custom_fields"]["#{custom_num_field.field_display_name}"])))
      ensure
        custom_num_field&.destroy
      end
    end
    it("show with custom number datatype for private api") do
      begin
        (stub_private_api
        largest_value = 9223372036854775807
        custom_num_field = create_custom_field("problem", :field_type => "custom_number")
        new_problem = problem
        new_problem.custom_field.update(:"#{custom_num_field.column_name}" => largest_value)
        get(:show, controller_params(:id => new_problem.display_id, :type => "PROBLEM"))
        assert_response(200)
        expect(largest_value).to(eq(parse_response(@response.body)["problem"]["custom_fields"]["#{custom_num_field.field_display_name}"])))
      ensure
        (stub_public_api
        custom_num_field&.destroy)
      end
    end
    it("show with custom number datatype as string for private ember api") do
      begin
        (stub_private_api
        set_authorization_nil
        largest_value = 9223372036854775807
        custom_num_field = create_custom_field("problem", :field_type => "custom_number")
        new_problem = problem
        new_problem.custom_field.update(:"#{custom_num_field.column_name}" => largest_value)
        get(:show, controller_params(:id => new_problem.display_id, :type => "PROBLEM"))
        assert_response(200)
        expect("#{largest_value}").to(eq(parse_response(@response.body)["problem"]["custom_fields"]["#{custom_num_field.field_display_name}"])))
      ensure
        (stub_public_api
        custom_num_field&.destroy)
      end
    end
    it("create problem with invalid attachment extension") do
      begin
        (whitelist_attachment_extension([".pdf"])
        param_hash = problem_params
        file = fixture_file_upload("attachment.txt", "plain/text", :binary)
        param_hash = param_hash.merge!(:attachments => ([file]))
        puts("params - #{param_hash}")
        allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
        @request.env["CONTENT_TYPE"] = "multipart/form-data"
        post(:create, construct_params({ :type => "PROBLEM" }, param_hash))
        puts("response - #{response.body}")
        assert_response(400)
        match_json([bad_request_error_pattern("attachments", "is invalid", :code => :invalid_value)]))
      ensure

        clear_whitelist_attachment_extension
      end
    end

    let_it_be(:problem) { create_problem }

    let_it_be(:change) { create_change }

    let_it_be(:ticket) { create_ticket }

    let_it_be(:user) { add_test_agent(@account) }

    let_it_be(:department) { create_itil_department }

    def requester
      @user ||= add_new_user(@account)
    end

    context '# API verification' do

      # private API testcase starts.
      describe '#private API' do

        before(:each) do
          stub_private_api
          Config.where(config_type: ::Config::TYPES[:closure_rules_problem]).destroy_all
        end

        after(:each) do
          stub_public_api
        end

        context '#update' do
          it 'should Accept-Language in headers and translate the response' do
            @controller.request.headers['Accept-Language'] = 'de'
            params_hash = { status: Itil::ProblemConstants::CLOSED }
            params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
            put :update, construct_params(params_hash)
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            response_hash = JSON.parse(response.body)['problem']
            expect(response_hash['summary_status']['name']).to be_eql(I18n.t('itil.problem.status.closed'))
            expect(response_hash['status_name']).to be_eql(I18n.t('itil.problem.status.closed'))
          end

          it 'should update subject alone if description is set as mandatory' do
            make_problem_field_required('default_description', true)
            params_hash = { subject: 'updated problem subject' }
            params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
            put :update, construct_params(params_hash)
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            response_hash = JSON.parse(response.body)
            problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
            expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :private_api_show, root: :problem}))
          ensure
            make_problem_field_required('default_description', false)
          end

          it 'should update all custom fields with required when submitting the form' do
            custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
            custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
            custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required(field_type, true) }
            params_hash = update_problem_params_hash
            params_hash['custom_fields'] = {
                                              "#{custom_text_field.field_display_name}": Faker::Lorem.words(number: 10).join(' '),
                                              "#{custom_para_field.field_display_name}": Faker::Lorem.words(number: 50).join(' '),
                                              "#{custom_checkbox_field.field_display_name}": true
                                           }
            params_hash = params_hash.merge!(id: problem.display_id, requester_id: params_hash[:agent_id], type: 'PROBLEM')
            put :update, construct_params(params_hash)
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            response_hash = JSON.parse(response.body)
            problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
            expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :private_api_show, root: :problem}))
          ensure
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required(field_type, false) }
            custom_text_field.destroy
            custom_para_field.destroy
            custom_checkbox_field.destroy
          end

          it 'should update all custom fields with required when closing' do
            custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
            custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
            custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required_for_closure(field_type, true) }
            params_hash = update_problem_params_hash
            params_hash['custom_fields'] = {
                                              "#{custom_text_field.field_display_name}": Faker::Lorem.words(number: 10).join(' '),
                                              "#{custom_para_field.field_display_name}": Faker::Lorem.words(number: 50).join(' '),
                                              "#{custom_checkbox_field.field_display_name}": true
                                           }
            params_hash = params_hash.merge!(id: problem.display_id, requester_id: params_hash[:agent_id], status: Itil::ProblemConstants::CLOSED, type: 'PROBLEM')
            put :update, construct_params(params_hash)
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            response_hash = JSON.parse(response.body)
            problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
            expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :private_api_show, root: :problem}))
          ensure
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required_for_closure(field_type, false) }
            custom_text_field.destroy
            custom_para_field.destroy
            custom_checkbox_field.destroy
          end

          it 'should not update known error if custom fields with required when submitting the form are empty' do
            custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
            custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
            custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required(field_type, true) }
            params_hash = update_problem_params_hash
            params_hash = params_hash.merge!(id: problem.display_id, requester_id: params_hash[:agent_id], known_error: true, type: 'PROBLEM')
            put :update, construct_params(params_hash)
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          ensure
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required(field_type, false) }
            custom_text_field.destroy
            custom_para_field.destroy
            custom_checkbox_field.destroy
          end

          it 'should not update known error if custom fields with required when closing are empty' do
            custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
            custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
            custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required_for_closure(field_type, true) }
            params_hash = update_problem_params_hash
            params_hash = params_hash.merge!(id: problem.display_id, requester_id: params_hash[:agent_id], status: Itil::ProblemConstants::CLOSED, known_error: true, type: 'PROBLEM')
            put :update, construct_params(params_hash)
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          ensure
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required_for_closure(field_type, false) }
            custom_text_field.destroy
            custom_para_field.destroy
            custom_checkbox_field.destroy
          end

          it 'should update custom nested fields with required when submitting the form' do
            custom_nested_field = create_custom_field('problem', { field_type: 'nested_field' })
            make_problem_field_required(custom_nested_field.field_type, true)
            # key = MemcacheKeys.key(:problem_nested_fields, @account.id)
            # MemcacheKeys.delete_from_cache(key)
            params_hash = update_problem_params_hash
            params_hash['custom_fields'] = {
                                              "#{custom_nested_field.field_display_name}": custom_nested_field.reload.choices.first[0]
                                            }.tap do |result|
                                              custom_nested_field.nested_levels.each do |field|
                                                result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].keys[0] if field[:level] == 2
                                                result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].values[0][0] if field[:level] == 3
                                              end
                                            end
            params_hash = params_hash.merge!(id: problem.display_id, requester_id: params_hash[:agent_id], type: 'PROBLEM')
            put :update, construct_params(params_hash)
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            response_hash = JSON.parse(response.body)
            problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
            expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :private_api_show, root: :problem}))
          ensure
            make_problem_field_required(custom_nested_field.field_type, false)
            custom_nested_field.destroy
          end

          it 'should update custom nested fields with required when closing' do
            custom_nested_field = create_custom_field('problem', { field_type: 'nested_field' })
            make_problem_field_required_for_closure(custom_nested_field.field_type, true)
            # key = MemcacheKeys.key(:problem_nested_fields, @account.id)
            # MemcacheKeys.delete_from_cache(key)
            params_hash = update_problem_params_hash
            params_hash['custom_fields'] = {
                                              "#{custom_nested_field.field_display_name}": custom_nested_field.reload.choices.first[0]
                                            }.tap do |result|
                                                  custom_nested_field.nested_levels.each do |field|
                                                    result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].keys[0] if field[:level] == 2
                                                    result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].values[0][0] if field[:level] == 3
                                                  end
                                                end
            params_hash = params_hash.merge!(id: problem.display_id, requester_id: params_hash[:agent_id], status: Itil::ProblemConstants::CLOSED, type: 'PROBLEM')
            put :update, construct_params(params_hash)
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            response_hash = JSON.parse(response.body)
            problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
            expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :private_api_show, root: :problem}))
          ensure
            make_problem_field_required_for_closure(custom_nested_field.field_type, false)
            custom_nested_field.destroy
          end
        end
      end
      # private API testcase ends.

      # public API testcase starts.
      describe '#public API' do

        before(:each) do
          stub_public_api
          Config.where(config_type: ::Config::TYPES[:closure_rules_problem]).destroy_all
        end

        context '#update' do
          it 'should update subject alone if description is set as mandatory' do
            make_problem_field_required('default_description', true)
            params_hash = { subject: 'updated problem subject' }
            params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
            put :update, construct_params(params_hash)
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            response_hash = JSON.parse(response.body)
            problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
            expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :public_api_show, root: :problem}))
          ensure
            make_problem_field_required('default_description', false)
          end

          it 'should update all custom fields with required when submitting the form' do
            custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
            custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
            custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required(field_type, true) }
            params_hash = update_problem_params_hash
            params_hash['custom_fields'] = {
                                              "#{custom_text_field.field_display_name}": Faker::Lorem.words(number: 10).join(' '),
                                              "#{custom_para_field.field_display_name}": Faker::Lorem.words(number: 50).join(' '),
                                              "#{custom_checkbox_field.field_display_name}": true
                                           }
            params_hash = params_hash.merge!(id: problem.display_id, requester_id: params_hash[:agent_id], type: 'PROBLEM')
            put :update, construct_params(params_hash)
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            response_hash = JSON.parse(response.body)
            problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
            expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :public_api_show, root: :problem}))
          ensure
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required(field_type, false) }
            custom_text_field.destroy
            custom_para_field.destroy
            custom_checkbox_field.destroy
          end

          it 'should update all custom fields with required when closing' do
            custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
            custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
            custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required_for_closure(field_type, true) }
            params_hash = update_problem_params_hash
            params_hash['custom_fields'] = {
                                              "#{custom_text_field.field_display_name}": Faker::Lorem.words(number: 10).join(' '),
                                              "#{custom_para_field.field_display_name}": Faker::Lorem.words(number: 50).join(' '),
                                              "#{custom_checkbox_field.field_display_name}": true
                                           }
            params_hash = params_hash.merge!(id: problem.display_id, requester_id: params_hash[:agent_id], status: Itil::ProblemConstants::CLOSED, type: 'PROBLEM')
            put :update, construct_params(params_hash)
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            response_hash = JSON.parse(response.body)
            problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
            expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :public_api_show, root: :problem}))
          ensure
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required_for_closure(field_type, false) }
            custom_text_field.destroy
            custom_para_field.destroy
            custom_checkbox_field.destroy
          end

          it 'should not update known error if custom fields with required when submitting the form are empty' do
            custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
            custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
            custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required(field_type, true) }
            params_hash = update_problem_params_hash
            params_hash = params_hash.merge!(id: problem.display_id, requester_id: params_hash[:agent_id], known_error: true, type: 'PROBLEM')
            put :update, construct_params(params_hash)
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          ensure
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required(field_type, false) }
            custom_text_field.destroy
            custom_para_field.destroy
            custom_checkbox_field.destroy
          end

          it 'should not update known error if custom fields with required when closing are empty' do
            custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
            custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
            custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required_for_closure(field_type, true) }
            params_hash = update_problem_params_hash
            params_hash = params_hash.merge!(id: problem.display_id, requester_id: params_hash[:agent_id], status: Itil::ProblemConstants::CLOSED, known_error: true, type: 'PROBLEM')
            put :update, construct_params(params_hash)
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          ensure
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required_for_closure(field_type, false) }
            custom_text_field.destroy
            custom_para_field.destroy
            custom_checkbox_field.destroy
          end

          it 'should update custom nested fields with required when submitting the form' do
            custom_nested_field = create_custom_field('problem', { field_type: 'nested_field' })
            make_problem_field_required(custom_nested_field.field_type, true)
            # key = MemcacheKeys.key(:problem_nested_fields, @account.id)
            # MemcacheKeys.delete_from_cache(key)
            params_hash = update_problem_params_hash
            params_hash['custom_fields'] = {
                                              "#{custom_nested_field.field_display_name}": custom_nested_field.reload.choices.first[0]
                                            }.tap do |result|
                                                  custom_nested_field.nested_levels.each do |field|
                                                    result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].keys[0] if field[:level] == 2
                                                    result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].values[0][0] if field[:level] == 3
                                                  end
                                                end
            params_hash = params_hash.merge!(id: problem.display_id, requester_id: params_hash[:agent_id], type: 'PROBLEM')
            put :update, construct_params(params_hash)
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            response_hash = JSON.parse(response.body)
            problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
            expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :public_api_show, root: :problem}))
          ensure
            make_problem_field_required(custom_nested_field.field_type, false)
            custom_nested_field.destroy
          end

          it 'should update custom nested fields with required when closing' do
            custom_nested_field = create_custom_field('problem', { field_type: 'nested_field' })
            make_problem_field_required_for_closure(custom_nested_field.field_type, true)
            # key = MemcacheKeys.key(:problem_nested_fields, @account.id)
            # MemcacheKeys.delete_from_cache(key)
            params_hash = update_problem_params_hash
            params_hash['custom_fields'] = {
                                              "#{custom_nested_field.field_display_name}": custom_nested_field.reload.choices.first[0]
                                            }.tap do |result|
                                                  custom_nested_field.nested_levels.each do |field|
                                                    result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].keys[0] if field[:level] == 2
                                                    result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].values[0][0] if field[:level] == 3
                                                  end
                                                end
            params_hash = params_hash.merge!(id: problem.display_id, requester_id: params_hash[:agent_id], status: Itil::ProblemConstants::CLOSED, type: 'PROBLEM')
            put :update, construct_params(params_hash)
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            response_hash = JSON.parse(response.body)
            problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
            expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :public_api_show, root: :problem}))
          ensure
            make_problem_field_required_for_closure(custom_nested_field.field_type, false)
            custom_nested_field.destroy
          end
        end

        context '#create' do
          it 'with all default fields' do
            group = create_group_with_agents(@account, agent_list: [user.id])
            params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                          email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601, agent_id: user.id, group_id: group.id, category: 'Hardware', sub_category: 'Computer', item_category: 'Mac'}
            post :create, construct_params({ type: 'PROBLEM' }, params_hash)
            response_hash = JSON.parse(response.body)
            problem = Itil::Problem.find_by(display_id: response_hash['problem']['id'])
            expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :public_api_show, root: :problem, include: ['requester']}))
          end

          it 'when description is set as mandatory' do
            make_problem_field_required('default_description', true)
            params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                          email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601, agent_id: user.id, category: 'Hardware', sub_category: 'Computer', item_category: 'Mac'}
            post :create, construct_params({ type: 'PROBLEM' }, params_hash)
            response_hash = JSON.parse(response.body)
            problem = Itil::Problem.find_by(display_id: response_hash['problem']['id'])
            expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :public_api_show, root: :problem, include: ['requester']}))
          ensure
            make_problem_field_required('default_description', false)
          end

          it 'should create with all custom fields with required when submitting the form' do
            group = create_group_with_agents(@account, agent_list: [user.id])
            custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
            custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
            custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
            create_pcr_field_mapping(@account.id, {workspace_id: Workspace.primary_workspace_display_id, type: Itil::ProblemField})
            Workspace.current.problem_fields.reload
            Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ProblemField', workspace_id: Workspace.primary_workspace_display_id)
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required(field_type, true) }
            params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1, workspace_id: Workspace.primary_workspace_display_id,
                          email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601, agent_id: user.id, group_id: group.id, category: 'Hardware', sub_category: 'Computer', item_category: 'Mac',
                          custom_fields:{ "#{custom_text_field.field_display_name}": Faker::Lorem.words(number: 10).join(' '),
                                          "#{custom_para_field.field_display_name}": Faker::Lorem.words(number: 50).join(' '),
                                          "#{custom_checkbox_field.field_display_name}": true }}
            post :create, construct_params({ type: 'PROBLEM' }, params_hash)
            response_hash = JSON.parse(response.body)
            problem = Itil::Problem.find_by(display_id: response_hash['problem']['id'])
            expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :public_api_show, root: :problem, include: ['requester']}))
          ensure
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required(field_type, false) }
            custom_text_field.destroy
            custom_para_field.destroy
            custom_checkbox_field.destroy
          end

          it 'should create with all custom fields with required when closing' do
            custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
            custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
            custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
            create_pcr_field_mapping(@account.id, {workspace_id: Workspace.primary_workspace_display_id, type: Itil::ProblemField})
            Workspace.current.problem_fields.reload
            Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ProblemField', workspace_id: Workspace.primary_workspace_display_id)
            ['default_status', 'default_priority', 'default_impact', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required_for_closure(field_type, true) }
            params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                          email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601, agent_id: user.id, category: 'Hardware', sub_category: 'Computer', item_category: 'Mac',
                          custom_fields:{ "#{custom_text_field.field_display_name}": Faker::Lorem.words(number: 10).join(' '),
                                          "#{custom_para_field.field_display_name}": Faker::Lorem.words(number: 50).join(' '),
                                          "#{custom_checkbox_field.field_display_name}": true } }
            post :create, construct_params({ type: 'PROBLEM' }, params_hash)
            expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
            response_hash = JSON.parse(response.body)
            problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
            expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :public_api_show, root: :problem}))
          ensure
            ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type].each { |field_type| make_problem_field_required_for_closure(field_type, false) }
            custom_text_field.destroy
            custom_para_field.destroy
            custom_checkbox_field.destroy
          end

          it 'should create with custom nested fields with required when submitting the form' do
            custom_nested_field = create_custom_field('problem', { field_type: 'nested_field' })
            make_problem_field_required(custom_nested_field.field_type, true)
            # key = MemcacheKeys.key(:problem_nested_fields, @account.id)
            # MemcacheKeys.delete_from_cache(key)
            params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                          email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601, agent_id: user.id, category: 'Hardware', sub_category: 'Computer', item_category: 'Mac',
                           }
            params_hash['custom_fields'] = {
                                              "#{custom_nested_field.field_display_name}": custom_nested_field.reload.choices.first[0]
                                            }.tap do |result|
                                                  custom_nested_field.nested_levels.each do |field|
                                                    result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].keys[0] if field[:level] == 2
                                                    result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].values[0][0] if field[:level] == 3
                                                  end
                                                end
            post :create, construct_params({ type: 'PROBLEM' }, params_hash)
            expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
            response_hash = JSON.parse(response.body)
            problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
            expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :public_api_show, root: :problem}))
          ensure
            make_problem_field_required(custom_nested_field.field_type, false)
            custom_nested_field.destroy
          end

          it 'should create with custom nested fields with required when closing' do
            custom_nested_field = create_custom_field('problem', { field_type: 'nested_field' })
            make_problem_field_required_for_closure(custom_nested_field.field_type, true)
            # key = MemcacheKeys.key(:problem_nested_fields, @account.id)
            # MemcacheKeys.delete_from_cache(key)
            params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                          email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601, agent_id: user.id, category: 'Hardware', sub_category: 'Computer', item_category: 'Mac',
                           }
            params_hash['custom_fields'] = {
                                              "#{custom_nested_field.field_display_name}": custom_nested_field.reload.choices.first[0]
                                            }.tap do |result|
                                                  custom_nested_field.nested_levels.each do |field|
                                                    result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].keys[0] if field[:level] == 2
                                                    result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].values[0][0] if field[:level] == 3
                                                  end
                                                end
            post :create, construct_params({ type: 'PROBLEM' }, params_hash)
            expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
            response_hash = JSON.parse(response.body)
            problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
            expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :public_api_show, root: :problem}))
          ensure
            make_problem_field_required(custom_nested_field.field_type, false)
            custom_nested_field.destroy
          end
        end
      end
      # public APIy testcase ends.

      # Quick Actions test cases starts
      it_behaves_like 'api_quick_actions', module_name: :problem

      describe '#quick_action' do
        context 'should' do

          before(:each) do
            stub_private_api
          end

          after(:each) do
            stub_public_api
          end

          before do
            @account.reload
          end

          context 'able to update' do
            it 'Status' do
              prob = create_problem
              put :quick_action, params: construct_params( {id: prob.display_id, type: 'PROBLEM'}, {assign: 'status', value: Itil::ProblemConstants::CHANGE_REQUESTED})[:params]
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body).deep_symbolize_keys[:problem]
              expect(response_hash[:status]).to be_eql(Itil::ProblemConstants::CHANGE_REQUESTED)
            end

            it 'agent as nil if agent is removed from the group and problem is reopened' do
              prob = problem
              agent = user
              group = create_group_with_agents(@account, agent_list: [agent.id])
              prob.owner_id = agent.id
              prob.group_id = group.id
              prob.status = Itil::ProblemConstants::CLOSED
              prob.save
              group.agents.destroy_all
              put :quick_action, construct_params( {id: prob.display_id, type: 'PROBLEM'}, {assign: 'status', value: Itil::ProblemConstants::OPEN})
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(prob.reload.group_id).to be_eql(group.id)
              expect(prob.reload.owner_id).to(be_nil)
            end
          end

          context 'closure rules cases' do
            it 'fails closing problem if closures rules are not satisfied' do
              Config.where(config_type: ::Config::TYPES[:closure_rules_problem]).destroy_all
              create_problem_config({config: {problem: {closed: ['check_analysis_completed']}}})
              prob = create_problem
              put :quick_action, construct_params( {id: prob.display_id, type: 'PROBLEM'}, {assign: 'status', value: Itil::ProblemConstants::CLOSED})
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              response_data = JSON.parse(response.body)
              expect(response_data['success']).to be_falsey
              expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
              expect(response_data['errors'][0]['description']['check_analysis_completed']).to be_eql(I18n.t('closure_rules.problem_errors.check_analysis_completed'))
            ensure
              Config.where(config_type: ::Config::TYPES[:closure_rules_problem]).destroy_all
            end

            it 'passes closing problem if closures rules are satisfied' do
              Config.where(config_type: ::Config::TYPES[:closure_rules_problem]).destroy_all
              create_problem_config({config: {problem: {closed: ['check_analysis_completed']}}})
              prob = create_problem
              generate_problem_cause(prob)
              generate_problem_impact(prob)
              generate_problem_symptoms(prob)
              prob.save
              put :quick_action, construct_params( {id: prob.display_id, type: 'PROBLEM'}, {assign: 'status', value: Itil::ProblemConstants::CLOSED})
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(prob.reload.status).to be_eql(Itil::ProblemConstants::CLOSED)
            ensure
              Config.where(config_type: ::Config::TYPES[:closure_rules_problem]).destroy_all
            end
          end

          context '#mandatory fields while closing problem' do

            before_all do
              Config.where(config_type: ::Config::TYPES[:closure_rules_problem]).destroy_all
            end

            context '#with default fields as mandatory' do
              it 'should throw error when fields not filled' do
                @account.problem_fields.find_by(field_type: 'default_department').update(required_for_closure: true)
                prob = create_problem
                prob.update(department_id: nil)
                put :quick_action, params: construct_params({ id: prob.display_id, type: 'PROBLEM'}, { assign: 'status', value: Itil::ProblemConstants::CLOSED })[:params]
                prob.reload
                expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
                response_data = JSON.parse(response.body)
                expect(response_data['success']).to be_falsey
                expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
                expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
              ensure
                @account.problem_fields.find_by(field_type: 'default_department').update(required_for_closure: false)
              end

              it 'should succeed when fields are filled' do
                primary_workspace = Workspace.primary_workspace
                test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems manage_problems create_problems])
                ws_info = {
                  workspace_info: [
                    { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
                  ]
                }
                agent = add_test_esm_agent(@account, ws_info)
                log_in(agent)
                @account.problem_fields.find_by(field_type: 'default_group').update(required_for_closure: true)
                prob = create_problem
                @account.clear_problem_fields_from_cache
                group = create_group(@account, workspace_id: primary_workspace.display_id)
                @agent.agent_groups.create(group_id: group.id, observer: false, workspace_id: primary_workspace.display_id)
                prob.update(group_id: group.id)
                put :quick_action, params: construct_params({ id: prob.display_id, type: 'PROBLEM'}, { assign: 'status', value: Itil::ProblemConstants::CLOSED })[:params]
                prob.reload
                expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
                expect(prob.status).to be_eql(Itil::ProblemConstants::CLOSED)
              ensure
                @account.problem_fields.find_by(field_type: 'default_group').update(required_for_closure: false)
              end

              it 'should throw error when mandatory category fields are not filled' do
                @account.problem_fields.find_by(field_type: 'default_category').update(required_for_closure: true)
                prob = create_problem
                put :quick_action, params: construct_params({ id: prob.display_id, type: 'PROBLEM'}, { assign: 'status', value: Itil::ProblemConstants::CLOSED })[:params]
                prob.reload
                expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
                response_data = JSON.parse(response.body)
                expect(response_data['success']).to be_falsey
                expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
                expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
              ensure
                @account.problem_fields.find_by(field_type: 'default_category').update(required_for_closure: false)
              end

              it 'should throw error when mandatory sub-category fields are not filled' do
                # Note: same behavior for sub_category & item_category.
                @account.problem_fields.find_by(field_type: 'default_category').update(required_for_closure: true)
                prob = create_problem
                put :quick_action, params: construct_params({ id: prob.display_id, type: 'PROBLEM'}, { assign: 'status', value: Itil::ProblemConstants::CLOSED })[:params]
                prob.reload
                expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
                response_data = JSON.parse(response.body)
                expect(response_data['success']).to be_falsey
                expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
                expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
              ensure
                @account.problem_fields.find_by(field_type: 'default_category').update(required_for_closure: false)
              end

              it 'should succeed when mandatory category fields are filled' do
                @account.problem_fields.find_by(field_type: 'default_category').update(required_for_closure: true)
                prob = create_problem
                prob.update(category: 'Hardware', sub_category: 'Computer', item_category: 'Mac')
                put :quick_action, params: construct_params({ id: prob.display_id, type: 'PROBLEM'}, { assign: 'status', value: Itil::ProblemConstants::CLOSED })[:params]
                prob.reload
                expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
                expect(prob.status).to be_eql(Itil::ProblemConstants::CLOSED)
              ensure
                @account.problem_fields.find_by(field_type: 'default_category').update(required_for_closure: false)
              end
            end

            context '#custom fields as mandatory' do

              before_all do
                Config.where(config_type: ::Config::TYPES[:closure_rules_problem]).destroy_all
              end

              # Note: same behaviour for all kind of custom fields. Taken number and dependent fields as example.
              it 'should throw error when custom mandatory (number) field are not filled' do
                custom_field = create_custom_field('problem', { field_type: 'custom_number' })
                custom_field.required_for_closure = 1
                custom_field.save
                prob = create_problem
                put :quick_action, params: construct_params({ id: prob.display_id, type: 'PROBLEM'}, { assign: 'status', value: Itil::ProblemConstants::CLOSED })[:params]
                prob.reload
                expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
                response_data = JSON.parse(response.body)
                expect(response_data['success']).to be_falsey
                expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
                expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
              ensure
                custom_field&.destroy
              end

              it 'should succeed when custom mandatory (number) field are filled' do
                custom_field = create_custom_field('problem', { field_type: 'custom_number' })
                custom_field.required_for_closure = 1
                custom_field.save
                prob = create_problem
                prob.send("#{custom_field.name}=", Faker::Number.number(digits: 4))
                prob.save
                put :quick_action, params: construct_params({ id: prob.display_id, type: 'PROBLEM'}, { assign: 'status', value: Itil::ProblemConstants::CLOSED })[:params]
                prob.reload
                prob.reload
                expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
                expect(prob.status).to be_eql(Itil::ProblemConstants::CLOSED)
              ensure
                custom_field&.destroy
              end

              it 'should throw error when custom mandatory (dependent) fields are not filled' do
                custom_field = create_custom_field('problem', field_type: 'nested_field')
                custom_field.required_for_closure = 1
                custom_field.save
                prob = create_problem
                put :quick_action, params: construct_params({ id: prob.display_id, type: 'PROBLEM'}, { assign: 'status', value: Itil::ProblemConstants::CLOSED })[:params]
                prob.reload
                expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
                response_data = JSON.parse(response.body)
                expect(response_data['success']).to be_falsey
                expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
                expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
              ensure
                custom_field&.destroy
              end

              it 'should throw error when custom mandatory (dependent) fields in all levels are not filled' do
                custom_field = create_custom_field('problem', field_type: 'nested_field')
                custom_field.required_for_closure = 1
                custom_field.save
                custom_field.reload
                prob = create_problem
                prob.send("#{custom_field.name}=", custom_field.picklist_values.first.value)
                custom_nested_fields = custom_field.nested_fields.pluck(:name)
                prob.send("#{custom_nested_fields[0]}=", custom_field.picklist_values.first.sub_picklist_values.first.value)
                prob.save
                put :quick_action, params: construct_params({ id: prob.display_id, type: 'PROBLEM'}, { assign: 'status', value: Itil::ProblemConstants::CLOSED })[:params]
                prob.reload
                expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
                response_data = JSON.parse(response.body)
                expect(response_data['success']).to be_falsey
                expect(response_data['errors'][0]['code']).to be_eql('violated_closure_rules')
                expect(response_data['errors'][0]['description']['mandatory_fields']).to be_eql('Required fields are incomplete')
              ensure
                custom_field&.destroy
              end

              it 'should succeed when custom mandatory (dependent) fields in all levels are filled' do
                custom_field = create_custom_field('problem', field_type: 'nested_field')
                custom_field.required_for_closure = 1
                custom_field.save
                custom_field.reload
                prob = create_problem
                prob.send("#{custom_field.name}=", custom_field.picklist_values.first.value)
                custom_nested_fields = custom_field.nested_fields.pluck(:name)
                prob.send("#{custom_nested_fields[0]}=", custom_field.picklist_values.first.sub_picklist_values.first.value)
                prob.send("#{custom_nested_fields[1]}=", custom_field.picklist_values.first.sub_picklist_values.first.sub_picklist_values.first.value)
                prob.save
                put :quick_action, params: construct_params({ id: prob.display_id, type: 'PROBLEM'}, { assign: 'status', value: Itil::ProblemConstants::CLOSED })[:params]
                prob.reload
                expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
                expect(prob.status).to be_eql(Itil::ProblemConstants::CLOSED)
              ensure
                custom_field&.destroy
              end
            end
          end

          context 'ITSM Client ACL Access Control' do
            before(:each) do
              @account.enable_msp_client_acl!
              stub_private_api
            end

            after(:each) do
              @account.clear_msp_client_acl!
              stub_public_api
            end

            let(:workspace) { Workspace.primary_workspace }
            let(:problem) { create_problem(workspace_id: workspace.display_id, requester_id: @agent.id) }

            it 'should update problem to an agent succesfully' do
              put :quick_action, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { assign: 'agent_group', sub_value: @agent.id })[:params]
              expect(response).to have_http_status(:ok)
              expect(problem.reload.owner_id).to eq(@agent.id)
            end
          end
        end
      end
      # Quick Actions test cases ends

      # bulk action testcase starts
      it_behaves_like 'api_bulk_actions', module_name: :problem
      # bulk action testcase ends

      # api_form_fields API testcase starts.
      describe '#api_form_fields' do
        before(:each) do
          stub_private_api
        end

        context 'private' do
          context 'should verify set api locale for form fields api' do
            it 'api form fields should set the given languate as locale' do
              request.headers['Accept-Language'] = 'ja'
              get :api_form_fields, controller_params(type: 'problem', version: 'private', format: :json)
              response_hash = JSON.parse(response.body)
              problem_fields = Workspace.primary_workspace.problem_fields_from_cache
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(I18n.locale).to eq(:"ja-JP")
              expect(response_hash).to match_json_expression(Itil::ApiFormFieldBlueprint.render_as_hash(problem_fields, view: :private_api_v2, root: :problem_fields))
            end

            it 'api form fields should set the en language as default if invalid lang code is given to Accept-Language' do
              request.headers['Accept-Language'] = 'dskjf'
              get :api_form_fields, controller_params(type: 'problem', version: 'private', format: :json)
              response_hash = JSON.parse(response.body)
              problem_fields = Workspace.primary_workspace.problem_fields_from_cache
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(I18n.locale).to eq(:en)
              expect(response_hash).to match_json_expression(Itil::ApiFormFieldBlueprint.render_as_hash(problem_fields, view: :private_api_v2, root: :problem_fields))
            end
          end

          context '#sla_timer_in_status' do
            it 'should send sla_timer in the status choices if problem_sla_policy is enabled' do
              allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(true)
              get :api_form_fields, controller_params(type: 'problem', version: 'private', format: :json)
              response_hash = JSON.parse(response.body)
              expect(response_hash['problem_fields'].detect { |f| f['name'] == 'status' }['choices'].all? { |c| c.key?('sla_timer') }).to be_truthy
            end

            it 'should not send sla_timer in the status choices if problem_sla_policy is disabled' do
              allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(false)
              get :api_form_fields, controller_params(type: 'problem', version: 'private', format: :json)
              response_hash = JSON.parse(response.body)
              expect(response_hash['problem_fields'].detect { |f| f['name'] == 'status' }['choices'].any? { |c| c.key?('sla_timer') }).to be_falsey
            end
          end
        end
      end
      # api_form_fields API testcase ends.

      it_behaves_like 'itil_activities_and_export', module_name: :problem

      # export API testcase starts.
      it_behaves_like 'export_api_action', module_name: :problem
      # export API testcase ends.

      # show API testcase starts.
      describe '#show' do
        context 'private' do
          before(:each) do
            stub_private_api
          end

          context 'when itam_powered_from_device42 is enabled' do
            include_examples 'api for associated_cis_and_services_ids', module_name: :problem, type: 'PROBLEM'
          end

          it 'should return 200 response' do
            get :show, controller_params({id: problem.display_id, type: 'PROBLEM'})
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          end

          context 'should return expected response payload' do

            it 'without include params' do
              get :show, controller_params({id: problem.display_id, type: 'PROBLEM'})
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = Itil::Problem.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :private_api_show, root: :problem}))
            end

            it 'with include requester' do
              get :show, controller_params({id: problem.display_id, type: 'PROBLEM', include: 'requester'})
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = Itil::Problem.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :private_api_show, root: :problem, include: ['requester']}))
            end
          end
        end
      end
      # show API testcase ends.

      # ember create API testcase starts.
      describe '#ember create' do
        context 'private' do
          before(:each) do
            stub_private_api
          end

          context 'Should create problem with' do

            it 'all default fields' do
              set_authorization_nil
              group = create_group_with_agents(@account, agent_list: [user.id])
              params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                            email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601, agent_id: user.id, group_id: group.id, category: 'Hardware', sub_category: 'Computer', item_category: 'Mac'}
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              response_hash = JSON.parse(response.body)
              problem = Itil::Problem.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :private_api_show, root: :problem, type_cast_num_to_str: true, unescape_html: true, include: ['requester']}))
            end

            it 'attachments' do
              set_authorization_nil
              attachment = create_user_draft_attachment
              params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                            email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601, attachments: [attachment&.id]}
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              response_hash = JSON.parse(response.body)
              assert_equal response_hash['problem']['attachments'].first['id'], attachment.id
              assert_equal response.status, 201
            end

            it 'cloud attachments' do
              set_authorization_nil
              cloud_hash = { name: 'test1.jpg', attachment_url: 'https://drive.google.com/file/d/test1.jpg', provider: 'google_drive' }
              params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                            email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601, cloud_attachments: [cloud_hash]}
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              response_hash = JSON.parse(response.body)
              assert_equal response_hash['problem']['cloud_files'].first['name'], cloud_hash[:name]
              assert_equal response.status, 201
            end

            it 'assets' do
              set_authorization_nil
              cmdb_config_item = Cmdb::ConfigItem.last
              params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                            email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601, assets: [{display_id: cmdb_config_item.display_id}]}
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              response_hash = JSON.parse(response.body)
              problem = Itil::Problem.find_by(display_id: response_hash['problem']['id'])
              assert_equal response.status, 201
              expect(problem.associated_assets).to eq([cmdb_config_item.display_id])
            end

            it 'all custom fields' do
              set_authorization_nil
              custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
              custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
              custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
              custom_dropdown_field = create_custom_field('problem', { field_type: 'custom_dropdown' })
              custom_date_field = create_custom_field('problem', { field_type: 'custom_date' })
              custom_decimal_field = create_custom_field('problem', { field_type: 'custom_decimal' })
              custom_nested_field = create_custom_field('problem', { field_type: 'nested_field' })
              # key = MemcacheKeys.key(:problem_nested_fields, @account.id)
              # MemcacheKeys.delete_from_cache(key)
              params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                            email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601,
                            custom_fields: {
                                                "#{custom_text_field.field_display_name}": Faker::Lorem.words(number: 10).join(' '),
                                                "#{custom_para_field.field_display_name}": Faker::Lorem.words(number: 50).join(' '),
                                                "#{custom_checkbox_field.field_display_name}": true,
                                                "#{custom_dropdown_field.field_display_name}": custom_dropdown_field.reload.picklist_values.pluck(:value)[0],
                                                "#{custom_date_field.field_display_name}": DateTime.now.utc.iso8601,
                                                "#{custom_decimal_field.field_display_name}": Faker::Number.decimal(l_digits: 3),
                                                "#{custom_nested_field.field_display_name}": custom_nested_field.reload.choices.first[0]
                                              }.tap do |result|
                                                custom_nested_field.nested_levels.each do |field|
                                                  result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].keys[0] if field[:level] == 2
                                                  result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].values[0][0] if field[:level] == 3
                                                end
                                              end
                                            }
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              response_hash = JSON.parse(response.body)
              problem = Itil::Problem.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :private_api_show, root: :problem, type_cast_num_to_str: true, unescape_html: true, include: ['requester']}))
            ensure
              custom_text_field.destroy
              custom_checkbox_field.destroy
              custom_date_field.destroy
              custom_decimal_field.destroy
              custom_para_field.destroy
              custom_dropdown_field.destroy
              custom_date_field.destroy
              custom_nested_field.destroy
            end
          end

          context 'Should not create problem when' do

            it 'invalid assets is given' do
              set_authorization_nil
              params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                            email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601, assets: [{display_id: 1000001}]}
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              expect(response.status).to eq(400)
            end

            it 'description field as null with required when submitting the form' do
              set_authorization_nil
              make_problem_field_required('default_description', true)
              params_hash = { description: nil, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                            email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601, assets: [{display_id: 1000001}]}
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('description', :datatype_mismatch, expected_data_type: String, prepend_msg: :input_received, given_data_type: 'Null')])
            ensure
              make_problem_field_required('default_description', false)
            end

            it 'invalid params are given to default value' do
              set_authorization_nil
              params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: Faker::Number.number(digits: 3),
                            email: user.email, status:  Faker::Number.number(digits: 3), impact: Faker::Number.number(digits: 3), due_by: Faker::Lorem.words(number: 10).join(' '), agent_id: Faker::Number.number(digits: 3).to_s, group_id: Faker::Number.number(digits: 3).to_s, department_id: Faker::Number.number(digits: 3).to_s }
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              expect(JSON.parse(response.body)['errors']).to match_json_expression([
                                                                                      bad_request_error_pattern('due_by', :invalid_date_params, code: :invalid_date_params),
                                                                                      bad_request_error_pattern('priority', :not_included, list: '1,2,3,4', code: :invalid_value ),
                                                                                      bad_request_error_pattern('status', :not_included, list: '1,2,3', code: :invalid_value),
                                                                                      bad_request_error_pattern('impact', :not_included, list: '1,2,3', code: :invalid_value ),
                                                                                      bad_request_error_pattern('group_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: String),
                                                                                      bad_request_error_pattern('agent_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: String),
                                                                                      bad_request_error_pattern('department_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: String)
                                                                                  ])
            end

            it 'workload-management fields is sent when workload-management feature is not present' do
              allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
              set_authorization_nil
              params_hash = {  description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601,
                planned_start_date: DateTime.now, planned_end_date: DateTime.now + 2.days, planned_effort: '3h 30m' }
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([
                                                                                      bad_request_error_pattern('planned_start_date', :invalid_field),
                                                                                      bad_request_error_pattern('planned_end_date', :invalid_field),
                                                                                      bad_request_error_pattern('planned_effort', :invalid_field)
                                                                                  ])
            end

            it 'for all non dropdown custom fields, invalid values sent' do
              set_authorization_nil
              custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
              custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
              custom_num_field = create_custom_field('problem', { field_type: 'custom_number' })
              custom_date_field = create_custom_field('problem', { field_type: 'custom_date' })
              custom_decimal_field = create_custom_field('problem', { field_type: 'custom_decimal' })
              params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                            email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601,
                            custom_fields: {
                                              "#{custom_text_field.field_display_name}": Faker::Lorem.characters(number: 300),
                                              "#{custom_checkbox_field.field_display_name}": Faker::Lorem.characters(number: 10),
                                              "#{custom_num_field.field_display_name}": Faker::Lorem.characters(number: 10),
                                              "#{custom_date_field.field_display_name}": Faker::Lorem.characters(number: 10),
                                              "#{custom_decimal_field.field_display_name}": Faker::Lorem.characters(number: 10)
                                            }
                            }
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([
                                                                                      bad_request_error_pattern(custom_text_field.field_display_name, :too_long, max_count: 255, current_count: 300, element_type: :characters, code: :invalid_value),
                                                                                      bad_request_error_pattern(custom_checkbox_field.field_display_name, :datatype_mismatch, expected_data_type: 'Boolean', prepend_msg: :input_received, given_data_type: String),
                                                                                      bad_request_error_pattern(custom_num_field.field_display_name, :datatype_mismatch, expected_data_type: Integer),
                                                                                      bad_request_error_pattern(custom_date_field.field_display_name, :invalid_date_params, code: :invalid_value),
                                                                                      bad_request_error_pattern(custom_decimal_field.field_display_name, :datatype_mismatch, expected_data_type: 'Number')
                                                                                  ])
            ensure
              custom_text_field.destroy
              custom_checkbox_field.destroy
              custom_num_field.destroy
              custom_date_field.destroy
              custom_decimal_field.destroy
            end

            it 'invalid values are sent for dropdown custom fields' do
              set_authorization_nil
              custom_dropdown_field = create_custom_field('problem', { field_type: 'custom_dropdown' })
              params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                            email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601,
                            custom_fields: {
                                              "#{custom_dropdown_field.field_display_name}": Faker::Lorem.characters(number: 10)
                                            }
                            }
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(custom_dropdown_field.field_display_name, :not_included, list: custom_dropdown_field.reload.picklist_values.pluck(:value).join(','), code: :invalid_value)])
            ensure
              custom_dropdown_field.destroy
            end

            it 'invalid level 1 values is sent for nested custom field' do
              set_authorization_nil
              custom_nested_field = create_custom_field('problem', { field_type: 'nested_field' })
              # key = MemcacheKeys.key(:problem_nested_fields, @account.id)
              # MemcacheKeys.delete_from_cache(key)
              params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                            email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601,
                            custom_fields: {
                                              "#{custom_nested_field.field_display_name}": Faker::Lorem.characters(number: 10)
                                            }
                            }
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(custom_nested_field.field_display_name, :not_included, list: custom_nested_field.reload.picklist_values.pluck(:value).join(','), code: :invalid_value)])
            ensure
              custom_nested_field.destroy
            end

            it 'invalid level 2 values is sent for nested custom field' do
              set_authorization_nil
              custom_nested_field = create_custom_field('problem', { field_type: 'nested_field' })
              params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                            email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601,
                            custom_fields: {
                                                "#{custom_nested_field.field_display_name}": custom_nested_field.reload.choices.first[0]
                                            }
                            }.tap do |result|
                                                custom_nested_field.nested_levels.each do |field|
                                                  result["#{field[:name].split('_')[0..-2].join('_')}"] = Faker::Lorem.characters(number: 10) if field[:level] == 2
                                                  result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].values[0][0] if field[:level] == 3
                                                end
                                              end
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            ensure
              custom_nested_field.destroy
            end

            it 'invalid level 3 values is sent for nested custom field' do
              set_authorization_nil
              custom_nested_field = create_custom_field('problem', { field_type: 'nested_field' })
              params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                            email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601,
                            custom_fields: {
                                                "#{custom_nested_field.field_display_name}": custom_nested_field.reload.choices.first[0]
                                            }
                            }.tap do |result|
                                                custom_nested_field.nested_levels.each do |field|
                                                  result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].keys[0] if field[:level] == 2
                                                  result["#{field[:name].split('_')[0..-2].join('_')}"] = Faker::Lorem.characters(number: 10)if field[:level] == 3
                                                end
                                              end
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            ensure
              custom_nested_field.destroy
            end

            it 'due by field is less than todays date' do
              set_authorization_nil
              travel_to(Time.zone.local(2024, 6, 15, 14, 30, 0)) do
                params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                              email: user.email, status:  1, impact: 1, due_by: (Time.zone.now - 2.days).iso8601 }
                post :create, construct_params({ type: 'PROBLEM' }, params_hash)
                expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
                expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('due_by', nil, append_msg: "should not be less than problem's creation date", code: :invalid_value)])
              end
            end

            it 'all default fields as null with required when submitting the form' do
              set_authorization_nil
              %w[default_group default_agent default_department].each { |field_type| make_problem_field_required(field_type, true) }
              params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: Faker::Number.number(digits: 3),
                            email: user.email, status:  nil, impact: nil, due_by: nil, group_id: nil, agent_id: nil, department_id: nil}
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([
                                                                                      bad_request_error_pattern('status', :not_included, list: '1,2,3', code: :invalid_value),
                                                                                      bad_request_error_pattern('priority', :not_included, list: '1,2,3,4', code: :invalid_value ),
                                                                                      bad_request_error_pattern('impact', :not_included, list: '1,2,3', code: :invalid_value ),
                                                                                      bad_request_error_pattern('group_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern('agent_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern('department_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: 'Null')
                                                                                  ])
            ensure
              %w[default_group default_agent default_department].each { |field_type| make_problem_field_required(field_type, false) }
            end

            it 'all custom fields as null with required when submitting the form' do
              set_authorization_nil
              custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
              custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
              custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
              custom_num_field = create_custom_field('problem', { field_type: 'custom_number' })
              custom_date_field = create_custom_field('problem', { field_type: 'custom_date' })
              custom_decimal_field = create_custom_field('problem', { field_type: 'custom_decimal' })
              [custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type, custom_num_field.field_type, custom_date_field.field_type, custom_decimal_field.field_type].each { |field_type| make_problem_field_required(field_type, true) }
              params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 2,
                email: user.email, status:  2, impact: 2, due_by: (DateTime.now + 1.day).utc.iso8601,
                custom_fields: {
                  "#{custom_text_field.field_display_name}": nil,
                  "#{custom_para_field.field_display_name}": nil,
                  "#{custom_checkbox_field.field_display_name}": nil,
                  "#{custom_num_field.field_display_name}": nil,
                  "#{custom_date_field.field_display_name}": nil,
                  "#{custom_decimal_field.field_display_name}": nil
                  }
                }
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([
                                                                                      bad_request_error_pattern(custom_text_field.field_display_name, :datatype_mismatch, expected_data_type: String, prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern(custom_para_field.field_display_name, :datatype_mismatch, expected_data_type: String, prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern(custom_checkbox_field.field_display_name, :boolean_true, prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern(custom_num_field.field_display_name, :datatype_mismatch, expected_data_type: Integer, prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern(custom_date_field.field_display_name, :invalid_date_params, code: :invalid_value),
                                                                                      bad_request_error_pattern(custom_decimal_field.field_display_name, :datatype_mismatch, expected_data_type: 'Number', prepend_msg: :input_received, given_data_type: 'Null')
                                                                                  ])
            ensure
              [custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type, custom_num_field.field_type].each { |field_type| make_problem_field_required(field_type, false) }
              custom_text_field.destroy
              custom_para_field.destroy
              custom_checkbox_field.destroy
              custom_num_field.destroy
              custom_date_field.destroy
              custom_decimal_field.destroy
            end

            it 'status is marked closed and closure rules is enabled for analysis field ' do
              Config.where(config_type: ::Config::TYPES[:closure_rules_problem]).destroy_all
              set_authorization_nil
              closure_rules = create_problem_config({config: {problem: {closed: ['check_analysis_completed']}}})
              params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                            email: user.email, status: Itil::ProblemConstants::CLOSED, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601 }
              post :create, construct_params({ type: 'PROBLEM' }, params_hash)
              result = JSON.parse(response.body)['errors']
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(result[0]['code']).to be_eql('violated_closure_rules')
              expect(result[0]['description'].values[0]).to be_eql(I18n.t('closure_rules.problem_errors.check_analysis_completed'))
            ensure
              closure_rules&.destroy
              Config.where(config_type: ::Config::TYPES[:closure_rules_problem]).destroy_all
            end

            context 'when agent tries to create problem in global workspace' do
              it 'should return 400 and not allow the user to create problem' do
                set_authorization_nil
                allow(@controller).to(receive(:allowed_to_access?).and_return(true))
                group = create_group_with_agents(@account, agent_list: [user.id], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
                params_hash = { description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '), priority: 1,
                                email: user.email, status: 1, impact: 1, due_by: (DateTime.now + 2.days).utc.iso8601, agent_id: user.id,
                                group_id: group.id, category: 'Hardware', sub_category: 'Computer', item_category: 'Mac',
                                workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

                post :create, construct_params({ type: 'PROBLEM' }, params_hash)

                assert_response(400)
                match_json([bad_request_error_pattern(:workspace_id, 'Not a valid Workspace', code: :invalid_value)])
              end
            end
          end
        end
      end
      # ember create API testcase ends.

      # tabs API testcase starts.
      describe '#tabs' do
        context 'private' do
          before(:each) do
            stub_private_api
          end

          before(:each) do
            allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
          end

          it_behaves_like 'itil_tabs', module_name: :problem

          context 'should verify tab response data with' do
            before(:each) do
              allow_any_instance_of(Account).to(receive(:features_included?).and_return(true))
              allow_any_instance_of(Account).to(receive(:features_included?).with(:cmdb).and_return(true))
            end

            it 'associations' do
              map_itil_records(problem, ticket.id, :ticket, :link)
              map_itil_records(problem, change.id, :change, :link)
              get :tabs, construct_params({ id: problem.display_id, type: 'PROBLEM' })
              expect(JSON.parse(response.body)).to match_json_expression(tabs_response(problem))
            end

            it 'associations with change not associated' do
              problem = create_problem
              map_itil_records(problem, ticket.id, :ticket, :link)
              get :tabs, construct_params({ id: problem.display_id, type: 'PROBLEM' })
              expect(JSON.parse(response.body)).to match_json_expression(tabs_response(problem))
            end

            it 'associations with multiple change' do
              prob = create_problem
              chan = create_change
              map_itil_records(prob, change.id, :change, :link)
              map_itil_records(prob, chan.id, :change, :link)
              get :tabs, construct_params({ id: prob.display_id, type: 'PROBLEM' })
              expect(JSON.parse(response.body)).to match_json_expression(tabs_response(prob))
            end

            it 'associations with project' do
              allow_any_instance_of(Account).to(receive(:features_included?).and_return(true))
              allow_any_instance_of(Account).to(receive(:features_included?).with(:project).and_return(true))
              allow_any_instance_of(Account).to(receive(:fr_app).and_return(true))
              allow_any_instance_of(ApplicationHelper).to receive(:associated_freshrelease_item_count).and_return(2)
              get :tabs, construct_params({ id: problem.display_id, type: 'PROBLEM' })
              success = false
              JSON.parse(response.body).each do |association|
                next unless association['name'].eql?('associations')
                expect(association['count']).to be_eql(2)
                expect(association['associated_modules']).to be_eql(['project'])
                success = true
              end
              expect(success).to be_truthy
            end

            it 'associations with archived tickets' do
              map_itil_records(problem, ticket.id, :ticket, :link)
              allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
              allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
              ticket = create_ticket(status: 5, requester_id: @agent.id)
              map_itil_records(problem, ticket.id, :ticket, :link)
              Archive::TicketWorker.new.perform(ticket_id: ticket.id)
              get :tabs, construct_params({ id: problem.display_id, type: 'PROBLEM' })
              expect(JSON.parse(response.body)).to match_json_expression(tabs_response(problem))
            end
          end
        end

        it 'should check for archived tickets and associated projects' do
          prob = create_problem
          chan = create_change

          allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
          allow_any_instance_of(Account).to(receive(:features_included?).and_return(true))
          allow_any_instance_of(Account).to(receive(:features_included?).with(:project).and_return(true))
          allow_any_instance_of(Account).to(receive(:fr_app).and_return(true))
          allow_any_instance_of(ApplicationHelper).to receive(:associated_freshrelease_item_count).and_return(0)

          map_itil_records(prob, change.id, :change, :link)
          map_itil_records(prob, chan.id, :change, :link)
          get :tabs, construct_params({ id: prob.display_id, type: 'PROBLEM' })

          assigns(:assoc_modules).include?('archived_ticket').should be_falsey
          assigns(:assoc_modules).include?('project').should be_falsey
          expect(JSON.parse(response.body)).to match_json_expression(tabs_response(prob))
        end
      end
      # tabs API testcase ends.

      # create API testcase starts.
      describe '#create' do
        before_all do
          requester
        end

        context 'backdated problems' do
          it 'should create for admin user' do
            mock_admin_user
            problem = nil
            begin
              params = problem_params.merge(created_at:'2022-10-15T12:14:47Z', updated_at:'2022-10-20T11:05:12Z')
              # Child AssociationUpdater bumps parent updated_at to Time.zone.now; freeze time so it matches backdated params.
              travel_to(Time.zone.parse(params[:updated_at])) do
                post :create, construct_params({type: 'PROBLEM'}, params)
                result = JSON.parse(response.body)
                problem = Itil::Problem.find_by(display_id: result['problem']['id'])
                expect(result).to match_json_expression(Problem::ProblemBlueprint.render_as_json(problem, {view: :public_api_show, root: :problem}))
                expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
                expect(result['problem']['created_at']).to eq(params[:created_at])
                expect(result['problem']['updated_at']).to eq(params[:updated_at])
              end
            ensure
              problem&.destroy
            end
          end

          it 'should not create for admin user with created_at greater than updated at' do
            mock_admin_user
            params = problem_params.merge(created_at: Time.zone.now - 1.year, updated_at: Time.zone.now - 2.years)
            post :create, construct_params({type: 'PROBLEM'}, params)
            result = JSON.parse(response.body)
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            expect(result['errors'][0]).to match_json_expression(error_object_json('updated_at', :invalid_updated_at))
          end

          it 'should not create for admin user with any field greater than current time' do
            mock_admin_user
            params = problem_params.merge(created_at: Time.zone.now + 1.year, updated_at: Time.zone.now + 1.year)
            post :create, construct_params({type: 'PROBLEM'}, params)
            result = JSON.parse(response.body)
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            expect(result['errors'][0]).to match_json_expression(error_object_json('created_at', :not_gt_current_time))
            expect(result['errors'][1]).to match_json_expression(error_object_json('updated_at', :not_gt_current_time))
          end

          it 'should not create for admin user with created_at invalid' do
            mock_admin_user
            params = problem_params.merge(created_at: 'asda', updated_at: Time.zone.now - 1.year)
            post :create, construct_params({type: 'PROBLEM'}, params)
            result = JSON.parse(response.body)
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            expect(result['errors'][0]).to match_json_expression(error_object_json('created_at', :invalid_date_params))
          end

          it 'should not create for admin user with updated_at invalid' do
            mock_admin_user
            params = problem_params.merge(created_at: Time.zone.now - 1.year, updated_at: 'asda')
            post :create, construct_params({type: 'PROBLEM'}, params)
            result = JSON.parse(response.body)
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            expect(result['errors'][0]).to match_json_expression(error_object_json('updated_at', :invalid_date_params))
          end

          it 'should create for admin user when updated_at is given without created_at' do
            mock_admin_user
            params = problem_params.merge(updated_at: '2022-10-20T11:05:12Z')
            travel_to(Time.zone.parse(params[:updated_at])) do
              post :create, construct_params({type: 'PROBLEM'}, params)
              result = JSON.parse(response.body)
              expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
              expect(result['problem']['created_at']).to eq(params[:updated_at])
              expect(result['problem']['updated_at']).to eq(params[:updated_at])
            end
          end

          it 'show not create for non-admin users' do
            allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
            allow_any_instance_of(User).to receive(:is_admin?).and_return(false)
            params = problem_params.merge(created_at: Time.zone.now - 1.year, updated_at: Time.zone.now - 1.year)
            post :create, construct_params({type: 'PROBLEM'}, params)
            result = JSON.parse(response.body)
            expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            expect(result['errors'][0]).to match_json_expression(error_object_json('created_at', :invalid_field, 'invalid_field'))
            expect(result['errors'][1]).to match_json_expression(error_object_json('updated_at', :invalid_field, 'invalid_field'))
          end
        end
      end
      # create API testcase ends.

      # ember update API testcase starts.
      describe '#ember update' do

        setup :activate_authlogic

        context 'private' do
          before(:each) do
            set_authorization_nil
            stub_private_api
            Config.where(config_type: ::Config::TYPES[:closure_rules_problem]).destroy_all
          end

          after(:each) do
            stub_public_api
          end

          def redirection_meta_for_ember(problem = nil)
            {
              reload: !current_user.privilege?('edit_problems'.to_sym, problem),
              redirect: !current_user.has_problem_permission?(problem)
            }
          end

          def expected_response(problem)
            Problem::ProblemBlueprint.render_as_json(problem, { view: :private_api_show, root: :problem, type_cast_num_to_str: true, unescape_html: true, include: %w[requester stats], meta: redirection_meta_for_ember(problem)})
          end

          context 'should update edit pane with' do
            # subject, description, department, requester, attachment
            it 'all fields' do
              params_hash = { subject: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, department_id: department.id, requester_id: user.id }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            end

            it 'description field with null' do
              make_problem_field_required('default_description', false)
              params_hash = { description: nil }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            ensure
              make_problem_field_required('default_description', true)
            end

            it 'all fields including attachments' do
              attachment = create_user_draft_attachment
              params_hash = { subject: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, requester_id: user.id, attachments: [attachment&.id] }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              travel_to(Time.zone.now) do
                put :update, construct_params(params_hash)
                expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
                response_hash = JSON.parse(response.body)
                problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
                expect(response_hash).to match_json_expression(expected_response(problem))
              end
            end

            it 'all fields including cloud attachments' do
              cloud_hash = { name: 'test1.jpg', attachment_url: 'https://drive.google.com/file/d/test1.jpg', provider: 'google_drive' }
              params_hash =  { subject: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, department_id: department.id, requester_id: user.id, cloud_attachments: [cloud_hash] }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            end

            it 'random fields' do
              params_hash = { subject: Faker::Lorem.words(number: 10).join(' '), department_id: department.id, requester_id: user.id }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            end

            it 'all fields with required when submitting the form' do
              %w[default_subject default_description default_department].each { |field_type| make_problem_field_required(field_type, true) }
              params_hash = { subject: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, department_id: department.id, requester_id: user.id }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            ensure
              %w[default_subject default_description default_department].each { |field_type| make_problem_field_required(field_type, false) }
            end

            it 'random fields with required when submitting the form' do
              %w[default_subject default_department].each { |field_type| make_problem_field_required(field_type, true) }
              params_hash = { subject: Faker::Lorem.words(number: 10).join(' '), department_id: department.id, requester_id: user.id }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            ensure
              %w[default_subject default_department].each { |field_type| make_problem_field_required(field_type, false) }
            end

            it 'all fields with required when closing' do
              %w[default_subject default_description default_department].each { |field_type| make_problem_field_required_for_closure(field_type, true) }
              params_hash = { subject: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, department_id: department.id, requester_id: user.id }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            ensure
              %w[default_subject default_description default_department].each { |field_type| make_problem_field_required_for_closure(field_type, false) }
            end

            it 'random fields with required when closing' do
              %w[default_subject default_department].each { |field_type| make_problem_field_required_for_closure(field_type, true) }
              params_hash = { subject: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, department_id: department.id, requester_id: user.id }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            ensure
              %w[default_subject default_department].each { |field_type| make_problem_field_required_for_closure(field_type, false) }
            end
          end

          context 'should not update edit pane with' do
            it 'fields if agent doesnt have edit privilege (has only view previlege)' do
              custom_role_without_problem = create_role({ name: "Restricted problem role #{(Time.now.to_f * 1000).to_i}", privilege_list: ['view_problems'] })
              new_user = add_agent(@account, { role_ids: ["#{custom_role_without_problem.id}"], privileges: custom_role_without_problem.privileges })
              log_in(new_user)
              params_hash = { subject: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, department_id: department.id, requester_id: new_user.id }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(403)
              expect(JSON.parse(response.body)).to match_json_expression(request_error_pattern(:access_denied))
            end

            it 'fields if agent doesnt have edit privilege (has only delete privilege)' do
              custom_role_without_problem = create_role({ name: "Restricted problem role #{(Time.now.to_f * 1000).to_i}", privilege_list: ['delete_problems'] })
              new_user = add_agent(@account, { role_ids: ["#{custom_role_without_problem.id}"], privileges: custom_role_without_problem.privileges })
              log_in(new_user)
              params_hash = { subject: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, department_id: department.id, requester_id: new_user.id }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(403)
              expect(JSON.parse(response.body)).to match_json_expression(request_error_pattern(:access_denied))
            end

            it 'subject field if it has invalid values' do
              params_hash = { subject: Faker::Lorem.characters(number: 300) }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('subject', :too_long, max_count: 255, current_count: 300, element_type: :characters, code: :invalid_value)])
            end

            it 'department_id field if it has invalid values' do
              params_hash = { department_id: Time.now.to_i }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('department_id', nil, append_msg: 'Invalid department_id', code: :invalid_value)])
            end

            it 'requester_id field if it has invalid values' do
              params_hash = { requester_id: Time.now.to_i }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('requester_id', nil, append_msg: 'Invalid requester_id', code: :invalid_value)])
            end

            it 'agent_id field if it has invalid values' do
              set_authorization_nil
              prob = problem
              params_hash = { agent_id: Time.now.to_i }
              params_hash = params_hash.merge!(id: prob.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('agent_id', nil, append_msg: 'Invalid agent_id', code: :invalid_value)])
            end

            it 'attachments field if it has invalid values' do
              params_hash = { attachments: [Time.now.to_i] }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('attachments', nil, append_msg: 'invalid_attachments', code: :invalid_value)])
            end

            it 'attachments field if it has invalid values (string)' do
              params_hash = { attachments: ['test'] }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern_with_nested_field('attachments', '[0]', 'It should be of type Integer', code: :datatype_mismatch)])
            end

            it 'attachments field when max attachments size exceed' do
              att1 = create_user_draft_attachment
              att2 = create_user_draft_attachment
              update_attachment_size(att1)
              update_attachment_size(att2, 30 * 1024 * 1024)
              params_hash = { attachments: [att1.id, att2.id] }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              att1.reload
              att2.reload
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('attachments', nil, append_msg: "Total attachment(s) size is #{att1.content_file_size + att2.content_file_size}, it should not exceed #{AccountConstants.max_attachment_size_bytes}", code: :invalid_size)])
            end

            it 'attachments field when invalid cloud attachments params sent' do
              cloud_hash = { name: 'test1.jpg', attachment_url: 'https://drive.google.com/file/d/test1.jpg', provider: 'google_drive', test: 'test' }
              params_hash = { cloud_attachments: [cloud_hash] }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('test', :invalid_field)])
            end

            it 'attachments field when invalid cloud attachments provider sent' do
              cloud_hash = { name: 'test1.jpg', attachment_url: 'https://drive.google.com/file/d/test1.jpg', provider: 'box_test' }
              params_hash = { cloud_attachments: [cloud_hash] }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('cloud_attachments', nil, append_msg: 'invalid_provider', code: :invalid_value)])
            end

            it 'attachments field when cloud attachments valid params are not sent' do
              params_hash = { cloud_attachments: [{}] }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('cloud_attachments', nil, append_msg: 'invalid_fields', code: :invalid_value)])
            end

            it 'subject field as null with required when submitting the form' do
              make_problem_field_required('default_subject', true)
              params_hash = { subject: nil }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('subject', :datatype_mismatch, expected_data_type: String, prepend_msg: :input_received, given_data_type: 'Null')])
            ensure
              make_problem_field_required('default_subject', false)
            end

            it 'description field as null with required when submitting the form' do
              make_problem_field_required('default_description', true)
              params_hash = { description: nil }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('description', :datatype_mismatch, expected_data_type: String, prepend_msg: :input_received, given_data_type: 'Null')])
            ensure
              make_problem_field_required('default_description', false)
            end

            it 'department_id field as null with required when submitting the form' do
              make_problem_field_required('default_department', true)
              params_hash = { department_id: nil }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('department_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: 'Null')])
            ensure
              make_problem_field_required('default_department', false)
            end
          end

          context 'should update properties pane with' do
            it 'mark as known - true' do
              params_hash = {id: problem.display_id, known_error: true, type: 'PROBLEM'}
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            end

            it 'mark as known - false' do
              params_hash = {id: problem.display_id, known_error: false, type: 'PROBLEM'}
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            end

            it 'all default fields' do
              params_hash = update_problem_params_hash
              params_hash = params_hash.merge!(id: problem.display_id, requester_id: params_hash[:agent_id], type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            end

            it 'all default fields with workspace feature' do
              primary_workspace = Workspace.primary_workspace
              test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems manage_problems create_problems edit_problems])
              ws_info = {
                workspace_info: [
                  { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
                ]
              }
              agent = add_test_esm_agent(@account, ws_info)
              log_in(agent)
              prob = create_problem({workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID})
              params_hash = update_problem_params_hash({workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, agent_id: agent.id})
              params_hash = params_hash.merge!(id: prob.display_id, agent_id: nil, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            ensure

            end

            it 'workload-management fields if feature is present' do
              allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
              params_hash = { planned_start_date: DateTime.now, planned_end_date: DateTime.now + 3.days, planned_effort: '3h 30m' }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            end

            it 'all custom fields' do
              custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
              custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
              custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
              custom_num_field = create_custom_field('problem', { field_type: 'custom_number' })
              custom_dropdown_field = create_custom_field('problem', { field_type: 'custom_dropdown' })
              custom_date_field = create_custom_field('problem', { field_type: 'custom_date' })
              custom_decimal_field = create_custom_field('problem', { field_type: 'custom_decimal' })
              custom_nested_field = create_custom_field('problem', { field_type: 'nested_field' })
              # key = MemcacheKeys.key(:problem_nested_fields, @account.id)
              # MemcacheKeys.delete_from_cache(key)
              params_hash = update_problem_params_hash
              params_hash['custom_fields'] = {
                                                "#{custom_text_field.field_display_name}": Faker::Lorem.words(number: 10).join(' '),
                                                "#{custom_para_field.field_display_name}": Faker::Lorem.words(number: 50).join(' '),
                                                "#{custom_checkbox_field.field_display_name}": true,
                                                "#{custom_num_field.field_display_name}": Faker::Number.number(digits: 5),
                                                "#{custom_dropdown_field.field_display_name}": custom_dropdown_field.reload.picklist_values.pluck(:value)[0],
                                                "#{custom_date_field.field_display_name}": DateTime.now.utc.iso8601,
                                                "#{custom_decimal_field.field_display_name}": Faker::Number.decimal(l_digits: 3),
                                                "#{custom_nested_field.field_display_name}": custom_nested_field.reload.choices.first[0]
                                              }.tap do |result|
                                                custom_nested_field.nested_levels.each do |field|
                                                  result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].keys[0] if field[:level] == 2
                                                  result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].values[0][0] if field[:level] == 3
                                                end
                                              end
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            ensure
              custom_text_field.destroy
              custom_para_field.destroy
              custom_checkbox_field.destroy
              custom_num_field.destroy
              custom_dropdown_field.destroy
              custom_date_field.destroy
              custom_decimal_field.destroy
              custom_nested_field.destroy
            end

            it 'all default fields with required when submitting the form' do
              %w[default_status default_priority default_impact default_group default_agent default_department].each { |field_type| make_problem_field_required(field_type, true) }
              params_hash = update_problem_params_hash
              params_hash = params_hash.merge!(id: problem.display_id, requester_id: params_hash[:agent_id], type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            ensure
              %w[default_status default_priority default_impact default_group default_agent default_department].each { |field_type| make_problem_field_required(field_type, false) }
            end

            it 'all default fields with required when closing' do
              %w[default_status default_priority default_impact default_group default_agent default_department].each { |field_type| make_problem_field_required_for_closure(field_type, true) }
              params_hash = update_problem_params_hash
              params_hash = params_hash.merge!(id: problem.display_id, status: Itil::ProblemConstants::CLOSED, requester_id: params_hash[:agent_id], type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            ensure
              %w[default_status default_priority default_impact default_group default_agent default_department].each { |field_type| make_problem_field_required_for_closure(field_type, false) }
            end

            it 'all custom fields with required when submitting the form' do
              custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
              custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
              custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
              custom_num_field = create_custom_field('problem', { field_type: 'custom_number' })
              ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type, custom_num_field.field_type].each { |field_type| make_problem_field_required(field_type, true) }
              params_hash = update_problem_params_hash
              params_hash['custom_fields'] = {
                                                "#{custom_text_field.field_display_name}": Faker::Lorem.words(number: 10).join(' '),
                                                "#{custom_para_field.field_display_name}": Faker::Lorem.words(number: 50).join(' '),
                                                "#{custom_checkbox_field.field_display_name}": true,
                                                "#{custom_num_field.field_display_name}": Faker::Number.number(digits: 5)
                                             }
              params_hash = params_hash.merge!(id: problem.display_id, requester_id: params_hash[:agent_id], type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            ensure
              ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type, custom_num_field.field_type].each { |field_type| make_problem_field_required(field_type, false) }
              custom_text_field.destroy
              custom_para_field.destroy
              custom_checkbox_field.destroy
              custom_num_field.destroy
            end

            it 'all custom fields with required when closing' do
              custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
              custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
              custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
              custom_num_field = create_custom_field('problem', { field_type: 'custom_number' })
              ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type, custom_num_field.field_type].each { |field_type| make_problem_field_required_for_closure(field_type, true) }
              params_hash = update_problem_params_hash
              params_hash['custom_fields'] = {
                                                "#{custom_text_field.field_display_name}": Faker::Lorem.words(number: 10).join(' '),
                                                "#{custom_para_field.field_display_name}": Faker::Lorem.words(number: 50).join(' '),
                                                "#{custom_checkbox_field.field_display_name}": true,
                                                "#{custom_num_field.field_display_name}": Faker::Number.number(digits: 5)
                                             }
              params_hash = params_hash.merge!(id: problem.display_id, status: Itil::ProblemConstants::CLOSED, requester_id: params_hash[:agent_id], type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            ensure
              ['default_status', 'default_priority', 'default_impact', 'default_group', 'default_agent', 'default_department', custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type, custom_num_field.field_type].each { |field_type| make_problem_field_required_for_closure(field_type, false) }
              custom_text_field.destroy
              custom_para_field.destroy
              custom_checkbox_field.destroy
              custom_num_field.destroy
            end

            it 'status as closed without closure rules enabled' do
              custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
              custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
              custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
              custom_num_field = create_custom_field('problem', { field_type: 'custom_number' })
              custom_dropdown_field = create_custom_field('problem', { field_type: 'custom_dropdown' })
              custom_date_field = create_custom_field('problem', { field_type: 'custom_date' })
              custom_decimal_field = create_custom_field('problem', { field_type: 'custom_decimal' })
              custom_nested_field = create_custom_field('problem', { field_type: 'nested_field' })
              # key = MemcacheKeys.key(:problem_nested_fields, @account.id)
              # MemcacheKeys.delete_from_cache(key)
              params_hash = update_problem_params_hash
              params_hash['custom_fields'] = {
                                                "#{custom_text_field.field_display_name}": Faker::Lorem.words(number: 10).join(' '),
                                                "#{custom_para_field.field_display_name}": Faker::Lorem.words(number: 50).join(' '),
                                                "#{custom_checkbox_field.field_display_name}": true,
                                                "#{custom_num_field.field_display_name}": Faker::Number.number(digits: 5),
                                                "#{custom_dropdown_field.field_display_name}": custom_dropdown_field.reload.picklist_values.pluck(:value)[0],
                                                "#{custom_date_field.field_display_name}": DateTime.now.utc.iso8601,
                                                "#{custom_decimal_field.field_display_name}": Faker::Number.decimal(l_digits: 3),
                                                "#{custom_nested_field.field_display_name}": custom_nested_field.reload.choices.first[0]
                                              }.tap do |result|
                                                custom_nested_field.nested_levels.each do |field|
                                                  result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].keys[0] if field[:level] == 2
                                                  result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].values[0][0] if field[:level] == 3
                                                end
                                              end
              params_hash = params_hash.merge!(id: problem.display_id, status: Itil::ProblemConstants::CLOSED, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_hash = JSON.parse(response.body)
              problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
              expect(response_hash).to match_json_expression(expected_response(problem))
            end
          end

          context 'should not update properties pane with' do
            it 'all fields if it has invalid values' do
              params_hash = { status: Faker::Number.number(digits: 3), priority: Faker::Number.number(digits: 3), impact: Faker::Number.number(digits: 3), due_by: Faker::Lorem.words(number: 10).join(' '), group_id: Faker::Number.number(digits: 3).to_s, agent_id: Faker::Number.number(digits: 3).to_s, department_id: Faker::Number.number(digits: 3).to_s}
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([
                                                                                      bad_request_error_pattern('due_by', :invalid_date_params, code: :invalid_date_params),
                                                                                      bad_request_error_pattern('status', :not_included, list: '1,2,3', code: :invalid_value),
                                                                                      bad_request_error_pattern('priority', :not_included, list: '1,2,3,4', code: :invalid_value ),
                                                                                      bad_request_error_pattern('impact', :not_included, list: '1,2,3', code: :invalid_value ),
                                                                                      bad_request_error_pattern('group_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: String),
                                                                                      bad_request_error_pattern('agent_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: String),
                                                                                      bad_request_error_pattern('department_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: String)
                                                                                  ])
            end

            it 'workload-management fields if feature is not present' do
              allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
              params_hash = { planned_start_date: DateTime.now, planned_end_date: DateTime.now + 2.days, planned_effort: '3h 30m' }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([
                                                                                      bad_request_error_pattern('planned_start_date', :invalid_field),
                                                                                      bad_request_error_pattern('planned_end_date', :invalid_field),
                                                                                      bad_request_error_pattern('planned_effort', :invalid_field)
                                                                                  ])
            end

            it 'all non dropdown custom fields if it has invalid values' do
              custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
              custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
              custom_num_field = create_custom_field('problem', { field_type: 'custom_number' })
              custom_date_field = create_custom_field('problem', { field_type: 'custom_date' })
              custom_decimal_field = create_custom_field('problem', { field_type: 'custom_decimal' })
              params_hash = update_problem_params_hash
              params_hash['custom_fields'] = {
                                                "#{custom_text_field.field_display_name}": Faker::Lorem.characters(number: 300),
                                                "#{custom_checkbox_field.field_display_name}": Faker::Lorem.characters(number: 10),
                                                "#{custom_num_field.field_display_name}": Faker::Lorem.characters(number: 10),
                                                "#{custom_date_field.field_display_name}": Faker::Lorem.characters(number: 10),
                                                "#{custom_decimal_field.field_display_name}": Faker::Lorem.characters(number: 10)
                                              }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([
                                                                                      bad_request_error_pattern(custom_text_field.field_display_name, :too_long, max_count: 255, current_count: 300, element_type: :characters, code: :invalid_value),
                                                                                      bad_request_error_pattern(custom_checkbox_field.field_display_name, :datatype_mismatch, expected_data_type: 'Boolean', prepend_msg: :input_received, given_data_type: String),
                                                                                      bad_request_error_pattern(custom_num_field.field_display_name, :datatype_mismatch, expected_data_type: Integer),
                                                                                      bad_request_error_pattern(custom_date_field.field_display_name, :invalid_date_params, code: :invalid_value),
                                                                                      bad_request_error_pattern(custom_decimal_field.field_display_name, :datatype_mismatch, expected_data_type: 'Number')
                                                                                  ])
            ensure
              custom_text_field.destroy
              custom_checkbox_field.destroy
              custom_num_field.destroy
              custom_date_field.destroy
              custom_decimal_field.destroy
            end

            it 'dropdown custom fields if it has invalid values' do
              custom_dropdown_field = create_custom_field('problem', { field_type: 'custom_dropdown' })
              params_hash = update_problem_params_hash
              params_hash['custom_fields'] = {
                                                "#{custom_dropdown_field.field_display_name}": Faker::Lorem.characters(number: 10)
                                             }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(custom_dropdown_field.field_display_name, :not_included, list: custom_dropdown_field.reload.picklist_values.pluck(:value).join(','), code: :invalid_value)])
            ensure
              custom_dropdown_field.destroy
            end

            it 'nested custom fields if it has invalid level 1 values' do
              custom_nested_field = create_custom_field('problem', { field_type: 'nested_field' })
              # key = MemcacheKeys.key(:problem_nested_fields, @account.id)
              # MemcacheKeys.delete_from_cache(key)
              params_hash = update_problem_params_hash
              params_hash['custom_fields'] = {
                                                "#{custom_nested_field.field_display_name}": Faker::Lorem.characters(number: 10)
                                             }
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern(custom_nested_field.field_display_name, :not_included, list: custom_nested_field.reload.picklist_values.pluck(:value).join(','), code: :invalid_value)])
            ensure
              custom_nested_field.destroy
            end

            it 'nested custom fields if it has invalid level 2 values' do
              custom_nested_field = create_custom_field('problem', { field_type: 'nested_field' })
              # key = MemcacheKeys.key(:problem_nested_fields, @account.id)
              # MemcacheKeys.delete_from_cache(key)
              params_hash = update_problem_params_hash
              params_hash['custom_fields'] = {
                                                "#{custom_nested_field.field_display_name}": custom_nested_field.reload.choices.first[0]
                                             }.tap do |result|
                                                custom_nested_field.nested_levels.each do |field|
                                                  result["#{field[:name].split('_')[0..-2].join('_')}"] = Faker::Lorem.characters(number: 10) if field[:level] == 2
                                                  result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].values[0][0] if field[:level] == 3
                                                end
                                              end
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            ensure
              custom_nested_field.destroy
            end

            it 'nested custom fields if it has invalid level 3 values' do
              custom_nested_field = create_custom_field('problem', { field_type: 'nested_field' })
              # key = MemcacheKeys.key(:problem_nested_fields, @account.id)
              # MemcacheKeys.delete_from_cache(key)
              params_hash = update_problem_params_hash
              params_hash['custom_fields'] = {
                                                "#{custom_nested_field.field_display_name}": custom_nested_field.reload.choices.first[0]
                                             }.tap do |result|
                                                custom_nested_field.nested_levels.each do |field|
                                                  result["#{field[:name].split('_')[0..-2].join('_')}"] = custom_nested_field.api_nested_choices[custom_nested_field.reload.choices.first[0]].keys[0] if field[:level] == 2
                                                  result["#{field[:name].split('_')[0..-2].join('_')}"] = Faker::Lorem.characters(number: 10)if field[:level] == 3
                                                end
                                              end
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
            ensure
              custom_nested_field.destroy
            end

            it 'due by field less than created_at date' do
              prob = problem
              params_hash = update_problem_params_hash
              params_hash = params_hash.merge!(id: prob.display_id, due_by: (prob.reload.created_at - 1.second).iso8601, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('due_by', nil, append_msg: "should not be less than problem's creation date", code: :invalid_value)])
            end

            it 'all default fields as null with required when submitting the form' do
              %w[default_group default_agent default_department].each { |field_type| make_problem_field_required(field_type, true) }
              params_hash = {due_by: nil, group_id: nil, agent_id: nil, department_id: nil}
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)

              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([
                                                                                      bad_request_error_pattern('group_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern('agent_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern('department_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: 'Null')
                                                                                  ])
            ensure
              %w[default_group default_agent default_department].each { |field_type| make_problem_field_required(field_type, false) }
            end

            it 'all custom fields as null with required when submitting the form' do
              custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
              custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
              custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
              custom_num_field = create_custom_field('problem', { field_type: 'custom_number' })
              custom_date_field = create_custom_field('problem', { field_type: 'custom_date' })
              custom_decimal_field = create_custom_field('problem', { field_type: 'custom_decimal' })
              [custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type, custom_num_field.field_type, custom_date_field.field_type, custom_decimal_field.field_type].each { |field_type| make_problem_field_required(field_type, true) }
              params_hash = update_problem_params_hash
              params_hash['custom_fields'] = {
                                                "#{custom_text_field.field_display_name}": nil,
                                                "#{custom_para_field.field_display_name}": nil,
                                                "#{custom_checkbox_field.field_display_name}": nil,
                                                "#{custom_num_field.field_display_name}": nil,
                                                "#{custom_date_field.field_display_name}": nil,
                                                "#{custom_decimal_field.field_display_name}": nil
                                             }
              params_hash = params_hash.merge!(id: problem.display_id, requester_id: params_hash[:agent_id], type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([
                                                                                      bad_request_error_pattern(custom_text_field.field_display_name, :datatype_mismatch, expected_data_type: String, prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern(custom_para_field.field_display_name, :datatype_mismatch, expected_data_type: String, prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern(custom_checkbox_field.field_display_name, :boolean_true, prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern(custom_num_field.field_display_name, :datatype_mismatch, expected_data_type: Integer, prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern(custom_date_field.field_display_name, :invalid_date_params, code: :invalid_value),
                                                                                      bad_request_error_pattern(custom_decimal_field.field_display_name, :datatype_mismatch, expected_data_type: 'Number', prepend_msg: :input_received, given_data_type: 'Null')
                                                                                  ])
            ensure
              [custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type, custom_num_field.field_type].each { |field_type| make_problem_field_required(field_type, false) }
              custom_text_field.destroy
              custom_para_field.destroy
              custom_checkbox_field.destroy
              custom_num_field.destroy
              custom_date_field.destroy
              custom_decimal_field.destroy
            end

            it 'all default fields as null with required when closing' do
              %w[default_group default_agent default_department].each { |field_type| make_problem_field_required_for_closure(field_type, true) }
              params_hash = {due_by: nil, group_id: nil, agent_id: nil, department_id: nil, status: Itil::ProblemConstants::CLOSED}
              params_hash = params_hash.merge!(id: problem.display_id, type: 'PROBLEM')
              put :update, construct_params(params_hash)

              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([
                                                                                      bad_request_error_pattern('group_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern('agent_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern('department_id', :datatype_mismatch, expected_data_type: 'Positive Integer', prepend_msg: :input_received, given_data_type: 'Null')
                                                                                  ])
            ensure
              %w[default_group default_agent default_department].each { |field_type| make_problem_field_required_for_closure(field_type, false) }
            end

            it 'all custom fields as null with required when closing' do
              custom_text_field = create_custom_field('problem', { field_type: 'custom_text' })
              custom_para_field = create_custom_field('problem', { field_type: 'custom_paragraph' })
              custom_checkbox_field = create_custom_field('problem', { field_type: 'custom_checkbox' })
              custom_num_field = create_custom_field('problem', { field_type: 'custom_number' })
              custom_date_field = create_custom_field('problem', { field_type: 'custom_date' })
              custom_decimal_field = create_custom_field('problem', { field_type: 'custom_decimal' })
              [custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type, custom_num_field.field_type, custom_date_field.field_type, custom_decimal_field.field_type].each { |field_type| make_problem_field_required_for_closure(field_type, true) }
              params_hash = update_problem_params_hash
              params_hash['custom_fields'] = {
                                                "#{custom_text_field.field_display_name}": nil,
                                                "#{custom_para_field.field_display_name}": nil,
                                                "#{custom_checkbox_field.field_display_name}": nil,
                                                "#{custom_num_field.field_display_name}": nil,
                                                "#{custom_date_field.field_display_name}": nil,
                                                "#{custom_decimal_field.field_display_name}": nil
                                             }
              params_hash = params_hash.merge!(id: problem.display_id, status: Itil::ProblemConstants::CLOSED, type: 'PROBLEM')
              put :update, construct_params(params_hash)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([
                                                                                      bad_request_error_pattern(custom_text_field.field_display_name, :datatype_mismatch, expected_data_type: String, prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern(custom_para_field.field_display_name, :datatype_mismatch, expected_data_type: String, prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern(custom_checkbox_field.field_display_name, :boolean_true, prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern(custom_num_field.field_display_name, :datatype_mismatch, expected_data_type: Integer, prepend_msg: :input_received, given_data_type: 'Null'),
                                                                                      bad_request_error_pattern(custom_date_field.field_display_name, :invalid_date_params, code: :invalid_value),
                                                                                      bad_request_error_pattern(custom_decimal_field.field_display_name, :datatype_mismatch, expected_data_type: 'Number', prepend_msg: :input_received, given_data_type: 'Null')
                                                                                  ])
            ensure
              [custom_text_field.field_type, custom_para_field.field_type, custom_checkbox_field.field_type, custom_num_field.field_type].each { |field_type| make_problem_field_required_for_closure(field_type, false) }
              custom_text_field.destroy
              custom_para_field.destroy
              custom_checkbox_field.destroy
              custom_num_field.destroy
              custom_date_field.destroy
              custom_decimal_field.destroy
            end
          end

          context 'should set status as closed with closure rules enabled - with' do
            it 'time entry is added' do
              closure_rules = create_problem_config({config: {problem: {closed: ['check_problem_time_tracker']}}})
              prob = problem
              create_problem_time_entry({}, prob)
              params_hash = {id: prob.display_id, status: Itil::ProblemConstants::CLOSED, type: 'PROBLEM'}
              put :update, construct_params(params_hash)
              result = JSON.parse(response.body)['problem']
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(result['status']).to be_eql(Itil::ProblemConstants::CLOSED)
            ensure
              closure_rules&.destroy
            end

            it 'associated incidents' do
              allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
              closure_rules = create_problem_config({config: {problem: {closed: ['check_incident_closed_or_resolved']}}})
              prob = problem
              incident = create_ticket
              map_itil_records(prob, incident.id, :ticket, :link)
              incident[:status] = ::Ticket::TicketField::TicketStatus::CLOSED
              incident.save
              params_hash = {id: prob.display_id, status: Itil::ProblemConstants::CLOSED, type: 'PROBLEM'}
              put :update, construct_params(params_hash)
              result = JSON.parse(response.body)['problem']
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(result['status']).to be_eql(Itil::ProblemConstants::CLOSED)
            ensure
              closure_rules&.destroy
            end

            it 'associated tasks are completed' do
              closure_rules = create_problem_config({config: {problem: {closed: ['check_problem_incompleted_tasks']}}})
              prob = problem
              create_task({taskable_type:'Itil::Problem', taskable_id: problem.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: problem.display_id})
              prob.reload
              prob.itil_tasks.each do |t|
                t[:status] = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
                t.save
              end
              params_hash = {id: prob.display_id, status: Itil::ProblemConstants::CLOSED, type: 'PROBLEM'}
              put :update, construct_params(params_hash)
              result = JSON.parse(response.body)['problem']
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(result['status']).to be_eql(Itil::ProblemConstants::CLOSED)
            ensure
              closure_rules&.destroy
            end

            it 'analysis fields' do
              closure_rules = create_problem_config({config: {problem: {closed: ['check_analysis_completed']}}})
              prob = problem
              generate_problem_cause(prob)
              generate_problem_impact(prob)
              generate_problem_symptoms(prob)
              prob.save
              params_hash = {id: prob.display_id, status: Itil::ProblemConstants::CLOSED, type: 'PROBLEM'}
              put :update, construct_params(params_hash)
              result = JSON.parse(response.body)['problem']
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(result['status']).to be_eql(Itil::ProblemConstants::CLOSED)
            ensure
              closure_rules&.destroy
            end

          end

          context 'should not set status as closed with closure rules enabled - without' do
            it 'time entry is added' do
              closure_rules = create_problem_config({config: {problem: {closed: ['check_problem_time_tracker']}}})
              params_hash = {id: problem.display_id, status: Itil::ProblemConstants::CLOSED, type: 'PROBLEM'}
              put :update, construct_params(params_hash)
              result = JSON.parse(response.body)['errors']
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(result[0]['code']).to be_eql('violated_closure_rules')
              expect(result[0]['description'].values[0]).to be_eql(I18n.t('closure_rules.problem_errors.check_problem_time_tracker'))
            ensure
              closure_rules&.destroy
            end

            it 'associated incidents' do
              allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
              closure_rules = create_problem_config({config: {problem: {closed: ['check_incident_closed_or_resolved']}}})
              prob = problem
              ticket = create_ticket
              map_itil_records(prob, ticket.id, :ticket, :link)
              params_hash = {id: prob.display_id, status: Itil::ProblemConstants::CLOSED, type: 'PROBLEM'}
              put :update, construct_params(params_hash)
              result = JSON.parse(response.body)['errors']
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(result[0]['code']).to be_eql('violated_closure_rules')
              expect(result[0]['description'].values[0]).to be_eql(I18n.t('closure_rules.problem_errors.check_incident_closed_or_resolved'))
            ensure
              closure_rules&.destroy
            end

            it 'associated tasks are completed' do
              closure_rules = create_problem_config({config: {problem: {closed: ['check_problem_incompleted_tasks']}}})
              create_task({taskable_type:'Itil::Problem', taskable_id: problem.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: problem.display_id})
              params_hash = {id: problem.display_id, status: Itil::ProblemConstants::CLOSED, type: 'PROBLEM'}
              put :update, construct_params(params_hash)
              result = JSON.parse(response.body)['errors']
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(result[0]['code']).to be_eql('violated_closure_rules')
              expect(result[0]['description'].values[0]).to be_eql(I18n.t('closure_rules.problem_errors.check_problem_incompleted_tasks'))
            ensure
              closure_rules&.destroy
            end

            it 'analysis fields' do
              closure_rules = create_problem_config({config: {problem: {closed: ['check_analysis_completed']}}})
              params_hash = {id: problem.display_id, status: Itil::ProblemConstants::CLOSED, type: 'PROBLEM'}
              put :update, construct_params(params_hash)
              result = JSON.parse(response.body)['errors']
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(result[0]['code']).to be_eql('violated_closure_rules')
              expect(result[0]['description'].values[0]).to be_eql(I18n.t('closure_rules.problem_errors.check_analysis_completed'))
            ensure
              closure_rules&.destroy
            end

            it 'workaround or solution' do
              closure_rules = create_problem_config({config: {problem: {closed: ['check_workaround_or_solution_added']}}})
              params_hash = {id: problem.display_id, status: Itil::ProblemConstants::CLOSED, type: 'PROBLEM'}
              put :update, construct_params(params_hash)
              result = JSON.parse(response.body)['errors']
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(result[0]['code']).to be_eql('violated_closure_rules')
              expect(result[0]['description'].values[0]).to be_eql(I18n.t('closure_rules.problem_errors.check_workaround_or_solution_added'))
            ensure
              closure_rules&.destroy
            end
          end
        end
      end
      # ember update API testcase ends.

      # ember adjacent_items API testcase starts.
      it_behaves_like 'itil_adjacent_items', module_name: :problem
      # ember adjacent_items API testcase ends.

      # ember set_view_preference API testcase starts.
      it_behaves_like 'set_view_preference', module_name: :problem
      # ember set_view_preference API testcase ends.
    end

    context '#description case'  do

      before do
        allow_any_instance_of(Problem::ApiValidation).to receive(:valid?).and_return(true)
      end

      it 'should create a problem without description key and should have empty description body' do
        begin
          params = problem_params
          params.delete(:description)
          post :create, params: construct_params({ type: 'PROBLEM' }, params)[:params]
          assert_response(201)
          resp = JSON.parse(response.body)
          id = resp['problem']['id']
          problem = @account.problems.find_by(display_id: id)
          expect(problem.problem_body).not_to be nil
        ensure
          stub_public_api
        end
      end

      it 'should not delete description body if problem update throws validation error' do
        begin
          problem_object = problem
          # priority validation will fail.
          put :update, params: construct_params({ id: problem_object.reload.display_id, type: 'PROBLEM' }, { priority: Faker::Number.number(digits: 2) })[:params]
          assert_response(400)
          expect(problem_object.reload.problem_body).not_to be nil
        ensure
          stub_public_api
        end
      end

      it 'should update a problem without description key and should have empty description body' do
        begin
          problem_object = problem
          problem_object.problem_body.destroy
          put :update, params: construct_params({ id: problem_object.reload.display_id, type: 'PROBLEM' }, { subject: Faker::Lorem.characters(number: 30) })[:params]
          assert_response(200)
          expect(problem_object.reload.problem_body).not_to be nil
        ensure
          stub_public_api
        end
      end
    end

    context '#sla_changes' do
      it 'should render resolution time taken in the response if the problem is closed' do
        begin
          set_authorization_nil
          stub_private_api
          allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(true)
          problem = create_problem
          problem.update(status: Itil::ProblemConstants::CLOSED)
          get :show, params: controller_params({ id: problem.display_id, type: 'PROBLEM', include: 'requester, stats' })[:params]
          assert_response(200)
          resp = JSON.parse(response.body)
          expect(resp['problem']['resolution_time_taken']).not_to be nil
          expect(resp['problem'].key?('stats')).to be_truthy
        ensure
          stub_public_api
        end
      end

      it 'should render stats in update call response' do
        begin
          set_authorization_nil
          stub_private_api
          allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(true)
          problem = create_problem
          put :update, params: construct_params({ id: problem.display_id, type: 'PROBLEM' }, { subject: Faker::Lorem.sentence })[:params]
          assert_response(200)
          resp = JSON.parse(response.body)
          expect(resp['problem'].key?('stats')).to be_truthy
        ensure
          stub_public_api
        end
      end
    end

    describe 'Sanitizing picklist values' do
      before_all do
        @global_ws = create_workspaces({template_type: Workspace::TEMPLATE_TYPE[:global], display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
        @primary_ws = create_workspaces({primary: true, template_type: Workspace::TEMPLATE_TYPE[:it], display_id: Workspace.primary_workspace_display_id})
        @primary_ws.make_current
      end
      context 'Problem create' do
        it 'custom dropdown values should be sanitized' do
          custom_field = create_custom_field_dropdown('problem', Faker::Lorem.word, ['Test&amp;3'], @primary_ws.display_id)
          params = problem_params.merge(custom_fields: { custom_field.field_display_name => 'Test&3'})
          post :create, params: construct_params({type: 'PROBLEM'}, params)[:params]
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          response_body = parse_response(response.body)
          expect(response_body.dig('problem', 'custom_fields', custom_field.field_display_name)).to eq('Test&amp;3')
        end

        it 'custom nested field values should be sanitized' do
          custom_field = create_custom_field('problem', field_type: 'nested_field', workspace_id: @primary_ws.display_id)
          picklist_value = create_picklist_value(custom_field.id, 'Itil::CustomFormField', 3, 'Test&amp;1')
          sub_picklist_value = create_picklist_value(picklist_value.id, 'Itil::PicklistValue', 1, 'Test&amp;2')
          create_picklist_value(sub_picklist_value.id, 'Itil::PicklistValue', 1, 'Test&amp;3')
          picklist_field_value = picklist_value
          params = problem_params.merge(custom_fields: { custom_field.field_display_name => 'Test&1'})
          custom_field.nested_fields.each do |nested_field|
            sub_picklist_value = picklist_field_value.sub_picklist_values.first
            params.dig(:custom_fields).merge!(nested_field.field_display_name => CGI.unescapeHTML(sub_picklist_value.value))
            picklist_field_value = sub_picklist_value
          end
          post :create, params: construct_params({type: 'PROBLEM'}, params)[:params]
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          response_body = parse_response(response.body)
          expect(response_body.dig('problem', 'custom_fields', custom_field.field_display_name)).to eq(picklist_value.value)
          custom_field.nested_fields.each do |nested_field|
            sub_picklist_value = picklist_value.sub_picklist_values.first
            expect(response_body.dig('problem', 'custom_fields', nested_field.field_display_name)).to eq(sub_picklist_value.value)
            picklist_value = sub_picklist_value
          end
        end
      end

      context 'Problem update' do
        it 'custom dropdown values should be sanitized' do
          custom_field = create_custom_field_dropdown('problem', Faker::Lorem.word, ['Test&amp;3'], @primary_ws.display_id)
          problem = create_problem(problem_params.merge({workspace_id: @primary_ws.display_id}))
          put :update, params: construct_params({ id: problem.reload.display_id, type: 'PROBLEM' }, { custom_fields: { custom_field.field_display_name => 'Test&3' }})[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_body = parse_response(response.body)
          expect(response_body.dig('problem', 'custom_fields', custom_field.field_display_name)).to eq('Test&amp;3')
        end

        it 'custom nested field values should be sanitized' do
          custom_field = create_custom_field('problem', field_type: 'nested_field', workspace_id: @primary_ws.display_id)
          picklist_value = create_picklist_value(custom_field.id, 'Itil::CustomFormField', 3, 'Test&amp;1')
          sub_picklist_value = create_picklist_value(picklist_value.id, 'Itil::PicklistValue', 1, 'Test&amp;2')
          create_picklist_value(sub_picklist_value.id, 'Itil::PicklistValue', 1, 'Test&amp;3')
          picklist_field_value = picklist_value
          problem = create_problem(problem_params.merge({workspace_id: @primary_ws.display_id}))
          params = { custom_fields: { custom_field.field_display_name => 'Test&1'} }
          custom_field.nested_fields.each do |nested_field|
            sub_picklist_value = picklist_field_value.sub_picklist_values.first
            params.dig(:custom_fields).merge!(nested_field.field_display_name => CGI.unescapeHTML(sub_picklist_value.value))
            picklist_field_value = sub_picklist_value
          end
          put :update, params: construct_params({ id: problem.reload.display_id, type: 'PROBLEM' }, params)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response_body = parse_response(response.body)
          expect(response_body.dig('problem', 'custom_fields', custom_field.field_display_name)).to eq(picklist_value.value)
          custom_field.nested_fields.each do |nested_field|
            sub_picklist_value = picklist_value.sub_picklist_values.first
            expect(response_body.dig('problem', 'custom_fields', nested_field.field_display_name)).to eq(sub_picklist_value.value)
            picklist_value = sub_picklist_value
          end
        end
      end
    end

    def create_picklist_value(field_id, field_type, pos, value)
      picklist_value = FactoryBot.build(:itil_picklist_value, pickable_id: field_id, pickable_type: field_type, position: pos, value: value, account_id: @account.id)
      picklist_value.save
      picklist_value
    end

    def mock_admin_user
      allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
      allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
    end

    def error_object_json(field, message, code = 'invalid_date_params')
      {
        field: field,
        message: message,
        code: code
      }
    end

    def problem_params
      @create_group ||= create_group_with_agents(@account, agent_list: [@agent.id])
      params_hash = {
        requester_id: @user.id,
        subject: "New Problem #{(Time.zone.now.to_f * 1000).to_i}",
        status: 1,
        priority: 1,
        impact: 1,
        due_by: (DateTime.now + 1.day).utc.iso8601,
        agent_id: @agent.id,
        group_id: @create_group.id,
        description: '<p>Testing</p>',
        known_error: false
      }
      params_hash
    end

    it_behaves_like 'api_form_fields', module_name: :problem

    describe '#br_workspace_id' do
      context 'when action is in MOVE_WS_ACTIONS' do
        let(:target_workspace_id) { 32 }

        before do
          allow(controller).to receive(:params).and_return({ workspace_id: target_workspace_id })
        end

        it 'returns target workspace_id for move_ws action' do
          allow(controller).to receive(:action_name).and_return('move_ws')
          expect(controller.send(:br_workspace_id)).to eq(target_workspace_id)
        end

        it 'returns target workspace_id for move_workspace action' do
          allow(controller).to receive(:action_name).and_return('move_workspace')
          expect(controller.send(:br_workspace_id)).to eq(target_workspace_id)
        end
      end

      context 'when action is not in MOVE_WS_ACTIONS' do
        it 'returns workspace workspace_condition' do
          workspace = double('Workspace', workspace_condition: 123)
          problem = double('Problem', workspace: workspace)
          allow(controller).to receive(:action_name).and_return('update')
          allow(controller).to receive(:br_entity).and_return(problem)
          expect(controller.send(:br_workspace_id)).to eq(123)
        end
      end
    end

    describe '#bulk_action_pre_execution_hook' do
      context 'when item workspace is nil' do
        it 'handles nil workspace gracefully' do
          item = double('Itil::Problem', workspace: nil)
          bulk_failed_items_info = {}
          br_validate_fields = {}

          allow(Account.current).to receive(:itsm_problem_business_rule?).and_return(true)
          allow(ItilBusinessRuleCore::Validator).to receive(:new).and_return(double(validate: double(errors: [])))
          expect { controller.send(:bulk_action_pre_execution_hook, item, bulk_failed_items_info, br_validate_fields) }.not_to raise_error
        end
      end
    end

    private
    def stub_data_type_validator
      allow_any_instance_of(DataTypeValidator).to receive(:valid_type?).and_return(true)
    end
  end
end
