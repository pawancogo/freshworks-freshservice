require Rails.root.join('components/problem/spec/spec_helper.rb')
Dir.glob("#{Rails.root}/components/problem/app/controllers/problem/problem_notes_controller.rb") do |file|
  require(file)
end
module Problem
  RSpec.describe ProblemNotesController, type: :controller, v2_controller: true do
    routes { Problem::Engine.routes }
    include(::PCRNoteTestHelper)
    include(::Itil::ProblemHelper)
    include(::JsonPattern)
    include(::AttachmentHelper)
    include NoteTestHelper

    before do
      setup
      note
    end
    def wrap_cname(params)
      { :problem_note => params }
    end
    def note
      @note ||= create_problem_note(:user_id => @agent.id, :problem_id => create_problem.id)
    end
    def update_problem_note_params(body: Faker::Lorem.paragraph)
      params_hash = { :body => body }
      params_hash
      params_hash
    end
    def create_note_params
      body = Faker::Lorem.paragraph
      notify_emails = [Faker::Internet.email]
      params_hash = { :notify_emails => notify_emails, :body => body }
      params_hash
    end
    let(:problem) { create_problem }

    let(:user) { add_test_agent(@account) }

    def wrap_cname(params)
      { problem_note: params }
    end

    before(:each) do
      setup
    end

    def note
      @note ||= create_problem_note(user_id: @agent.id, problem_id: create_problem.id)
    end

    it("show") do
      note_obj = @note
      get(:show, controller_params(:id => note_obj.id, :problem_id => problem_display_id(note_obj), :type => "itil_problems"))
      assert_response(200)
    end
    it("show object not present") do
      note_obj = @note
      get(:show, controller_params(:id => 999, :problem_id => problem_display_id(note_obj), :type => "itil_problems"))
      assert_response(404)
    end
    it("create") do
      note_obj = @note
      params = create_note_params
      params = params.merge!(:problem_id => problem_display_id(note_obj), :type => "itil_problems")
      post(:create, construct_params(params))
      result = parse_response(@response.body)
      assert_response(201)
    end
    it("destroy invalid id") do
      note_obj = @note
      delete(:destroy, construct_params(:id => "78798", :problem_id => problem_display_id(note_obj), :type => "itil_problems"))
      assert_response(404)
    end
    it("destroy problem note") do
      note_obj = create_problem_note(:user_id => @agent.id, :problem_id => create_problem.id)
      delete(:destroy, construct_params(:id => note_obj.id, :problem_id => problem_display_id(note_obj), :type => "itil_problems"))
      assert_response(204)
    end
    it("update empty params") do
      note_obj = @note
      params_hash = {}
      put(:update, construct_params({ :id => note_obj.id, :problem_id => problem_display_id(note_obj), :type => "itil_problems" }, params_hash))
      assert_response(400)
    end
    it("update extra params invalid") do
      note_obj = @note
      params_hash = update_problem_note_params
      params_hash = params_hash.merge!(:id => note_obj.id, :problem_id => problem_display_id(note_obj), :type => "itil_problems", :junk => "test")
      put(:update, construct_params(params_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("junk", :invalid_field)])
    end
    it("update with invalid attachment params format") do
      note_obj = @note
      params = { "attachments" => ([1, 2]), :id => note_obj.id, :problem_id => problem_display_id(note_obj), :type => "itil_problems" }
      put(:update, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("attachments", :invalid_field, :message => "Unexpected/invalid field in request")])
    end
    it("create with invalid field") do
      note_obj = @note
      params = { :test123 => "test", :id => note_obj.id, :problem_id => problem_display_id(note_obj), :type => "itil_problems" }
      post(:create, construct_params(params))
      assert_response(400)
    end
    it("update with invalid field") do
      note_obj = @note
      params = { :test123 => "test" }
      put(:update, construct_params({ :id => note_obj.id, :problem_id => problem_display_id(note_obj), :type => "itil_problems" }, params))
      assert_response(400)
    end
    it("create missing params") do
      note_obj = @note
      post(:create, construct_params(:problem_id => problem_display_id(note_obj), :type => "itil_problems"))
      assert_response(400)
      match_json([bad_request_error_pattern("body", :datatype_mismatch, :code => :missing_field, :expected_data_type => (String))])
    end
    it("create with attachment") do
      note_obj = @note
      file = fixture_file_upload("attachment.txt", "plain/text", :binary)
      file2 = fixture_file_upload("image33kb.jpg", "image/jpg")
      params = create_note_params
      params = params.merge!(:problem_id => problem_display_id(note_obj), :type => "itil_problems", "attachments" => ([file, file2]))
      allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
      post(:create, construct_params(params))

      assert_response(201)
      response = parse_response(@response.body)
      expect(2).to(eq(Itil::Note.find_by(:id => response["note"]["id"]).attachments.count))
    end
    it("update deleted") do
      n = create_problem_note(:user_id => @agent.id, :problem_id => create_problem.id)
      n.update_column(:deleted, true)
      params = update_problem_note_params
      params = params.merge!(:id => n.id, :problem_id => problem_display_id(n), :type => "itil_problems")
      put(:update, construct_params(params))
      assert_response(404)
      n.update_column(:deleted, false)
    end
    it("destroy deleted") do
      n = create_problem_note(:user_id => @agent.id, :problem_id => create_problem.id)
      n.update_column(:deleted, true)
      delete(:destroy, construct_params(:id => n.id, :problem_id => problem_display_id(n), :type => "itil_problems"))
      assert_response(404)
      n.update_column(:deleted, false)
    end
    it("create with valid attachment extension") do
      begin
        (whitelist_attachment_extension([".txt"])
        note_obj = @note
        file = fixture_file_upload("attachment.txt", "plain/text", :binary)
        params = create_note_params
        params = params.merge!(:problem_id => problem_display_id(note_obj), :type => "itil_problems", :attachments => ([file]))
        allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
        post(:create, construct_params(params))
        assert_response(201)
        response = parse_response(@response.body)
        expect(1).to(eq(Itil::Note.find_by(:id => response["note"]["id"]).attachments.count)))
      ensure

        clear_whitelist_attachment_extension
      end
    end
    it("create with invalid attachment extension") do
      begin
        (whitelist_attachment_extension([".pdf"])
        note_obj = @note
        file = fixture_file_upload("attachment.txt", "plain/text", :binary)
        params = create_note_params
        params = params.merge!(:problem_id => problem_display_id(note_obj), :type => "itil_problems", :attachments => ([file]))
        allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
        post(:create, construct_params(params))
        assert_response(400)
        match_json([bad_request_error_pattern("attachments", "is invalid", :code => :invalid_value)]))
      ensure

        clear_whitelist_attachment_extension
      end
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

    def costruct_private_create_note_param(obj, is_private = false)
      construct_params(create_note_params.merge({ private: is_private, problem_id: obj.display_id, type: 'itil_problems' }))[:params]
    end

    def costruct_create_note_param(obj)
      construct_params(create_note_params.merge({ problem_id: obj.display_id, type: 'itil_problems' }))[:params]
    end

    describe '#index' do
      context 'public' do
        before(:each) do
          stub_public_api
        end
        it 'should list notes' do
          create_problem_note(user_id: @agent.id, problem_id: problem.id)
          create_problem_note(user_id: @agent.id, problem_id: problem.id)
          get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to match_json_expression(notes_pattern(notes: problem.notes))
        end
      end
      context 'private' do
        before(:each) do
          stub_private_api
        end

        after(:each) do
          stub_public_api
        end

        it 'should list notes' do
          create_problem_note(user_id: @agent.id, problem_id: problem.id)
          create_problem_note(user_id: @agent.id, problem_id: problem.id)
          get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to match_json_expression(notes_pattern(notes: problem.notes.order('created_at desc')))
        end

        it 'should list notes data with meta' do
          35.times do
            create_problem_note(user_id: @agent.id, problem_id: problem.id)
          end
          get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to match_json_expression(notes_pattern(notes: problem.notes.order('created_at desc').limit(30), has_next: true))
        end

        it 'should list notes data with user' do
          create_problem_note(user_id: @agent.id, problem_id: problem.id)
          get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems', include: 'user' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to match_json_expression(notes_pattern(notes: problem.notes, options: { include: 'user' }))
        end

        it 'should throw error when invalid include options is sent' do
          get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems', include: 'test' })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('include', nil, append_msg: "It should be one of these values: 'user'", code: :invalid_value)])
        end

        context 'privilege' do
          it 'should not list the notes data if user is restricted' do
            custom_role_without_problem = create_role({ name: 'Restricted problem role', privilege_list: user.abilities - [:view_problems, :create_problems, :edit_problems] } )
            restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_problem.id}"], privileges: custom_role_without_problem.privileges })
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
            get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems' })
            expect(response).to have_http_status(403)
          end
        end
      end
    end

    describe '#create' do
      it_behaves_like 'api_note_create', module_name: :problem

      context 'backdated problem notes' do
        it 'should create for admin user' do
          mock_admin_user
          params = create_note_params.merge(created_at: problem.created_at, updated_at: problem.created_at)
          post :create, construct_params(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          result = JSON.parse(response.body)
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          expect(result['note']['created_at'].to_time).to eq(problem.created_at)
          expect(result['note']['updated_at'].to_time).to eq(problem.created_at)
        end

        it 'should not create for admin user with created_at greater than updated at' do
          mock_admin_user
          allow_any_instance_of(Itil::Problem).to receive(:created_at).and_return(Time.zone.now - 1.year)
          params = create_note_params.merge(created_at: problem.created_at + 5.days, updated_at: problem.created_at + 2.days)
          post :create, construct_params(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          result = JSON.parse(response.body)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(result['errors'][0]).to match_json_expression(error_object_json('updated_at', :invalid_updated_at))
        end

        it 'should not create for admin user with any field greater than current time' do
          mock_admin_user
          params = create_note_params.merge(created_at: problem.created_at + 2.days, updated_at: problem.created_at + 2.days)
          post :create, construct_params(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          result = JSON.parse(response.body)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(result['errors'][0]).to match_json_expression(error_object_json('created_at', :not_gt_current_time))
          expect(result['errors'][1]).to match_json_expression(error_object_json('updated_at', :not_gt_current_time))
        end

        it 'should not create for admin user with created_at invalid' do
          mock_admin_user
          params = create_note_params.merge(created_at: 'asda', updated_at: problem.created_at + 2.seconds)
          post :create, construct_params(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          result = JSON.parse(response.body)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(result['errors'][0]).to match_json_expression(error_object_json('created_at', :invalid_date_params))
        end

        it 'should not create for admin user with updated_at invalid' do
          mock_admin_user
          params = create_note_params.merge(created_at: problem.created_at + 2.seconds, updated_at: 'asda')
          post :create, construct_params(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          result = JSON.parse(response.body)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(result['errors'][0]).to match_json_expression(error_object_json('updated_at', :invalid_date_params))
        end

        it 'should create for admin user when updated_at is given without created_at' do
          mock_admin_user
          allow_any_instance_of(Itil::Problem).to receive(:created_at).and_return(Time.zone.now - 1.year)
          params = create_note_params.merge(updated_at: problem.created_at + 2.seconds)
          post :create, construct_params(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          result = JSON.parse(response.body)
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          expect(result['note']['created_at'].to_time).to eq((problem.created_at + 2.seconds).utc.iso8601)
          expect(result['note']['updated_at'].to_time).to eq((problem.created_at + 2.seconds).utc.iso8601)
        end

        it 'show not create for non-admin users' do
          allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
          allow_any_instance_of(User).to receive(:is_admin?).and_return(false)
          params = create_note_params.merge(created_at: problem.created_at + 2.seconds, updated_at: problem.created_at + 2.seconds)
          post :create, construct_params(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          result = JSON.parse(response.body)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(result['errors'][0]).to match_json_expression(error_object_json('created_at', :invalid_field, 'invalid_field'))
          expect(result['errors'][1]).to match_json_expression(error_object_json('updated_at', :invalid_field, 'invalid_field'))
        end

        it 'should not create for admin user if created_at is less than problem creation time' do
          mock_admin_user
          params = create_note_params.merge(created_at: problem.created_at - 2.days, updated_at: problem.created_at)
          post :create, construct_params(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          result = JSON.parse(response.body)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(result['errors'][0]).to match_json_expression(error_object_json('created_at', :note_created_at_lt_problem_created_at, 'invalid_value'))
        end

        it 'should not create for admin user if updated_at is less than problem creation time' do
          mock_admin_user
          params = create_note_params.merge(created_at: problem.created_at, updated_at: problem.created_at - 2.days)
          post :create, construct_params(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          result = JSON.parse(response.body)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(result['errors']).to match_json_expression(
            [
              bad_request_error_pattern(:updated_at, :invalid_updated_at, code: :invalid_date_params),
              bad_request_error_pattern(:updated_at, :note_updated_at_lt_problem_created_at)
            ]
          )
        end
      end
      context 'private' do
        before(:each) do
          stub_private_api
        end

        after(:each) do
          stub_public_api
        end

        it 'should create a note and verify response format' do
          post :create, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, create_note_params)
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['note']).to match_json_expression(api_note_pattern(problem.notes.first, { include: 'user' }))
        end

        context 'attachments' do
          context 'valid use cases' do
            it 'should create a note with local attachments' do
              att1 = create_user_draft_attachment
              att2 = create_user_draft_attachment
              params = create_note_params
              params[:attachments] = [att1.id, att2.id]
              post :create, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['note']['attachments'].length).to be_eql(2)
            end

            it 'should create a note with cloud attachments' do
              params = create_note_params
              cloud_hash = { name: 'test1.jpg', attachment_url: 'https://drive.google.com/file/d/test1.jpg', provider: 'google_drive' }
              params[:cloud_attachments] = [cloud_hash]
              post :create, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['note']['cloud_files'].length).to be_eql(1)
            end
          end

          context 'invalid use cases' do
            it 'should throw error when invalid local attachments sent' do
              params = create_note_params
              params[:attachments] = [Time.now.to_i]
              post :create, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('attachments', nil, append_msg: 'invalid_attachments', code: :invalid_value)])
            end

            it 'should throw error when invalid local attachments sent as string' do
              params = create_note_params
              params[:attachments] = ['test']
              post :create, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern_with_nested_field('attachments', '[0]', 'It should be of type Integer', code: :datatype_mismatch)])
            end

            it 'should throw error when max attachments size exceed' do
              att1 = create_user_draft_attachment
              att2 = create_user_draft_attachment
              update_attachment_size(att1)
              update_attachment_size(att2, 30 * 1024 * 1024)
              params = create_note_params
              params[:attachments] = [att1.id, att2.id]
              post :create, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, params)
              att1.reload
              att2.reload
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('attachments', nil, append_msg: "Total attachment(s) size is #{att1.content_file_size + att2.content_file_size}, it should not exceed #{AccountConstants.max_attachment_size_bytes}", code: :invalid_size)])
            end

            it 'should throw error when invalid cloud attachments params sent' do
              params = create_note_params
              cloud_hash = { attachment_url: 'test', provider: 'box_test', name: 'test.txt', test: 'test' }
              params[:cloud_attachments] = [cloud_hash]
              post :create, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('test', :invalid_field)])
            end

            it 'should throw error when invalid cloud attachments provider sent' do
              params = create_note_params
              cloud_hash = { attachment_url: 'test', provider: 'box_test', name: 'test.txt' }
              params[:cloud_attachments] = [cloud_hash]
              post :create, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('cloud_attachments', nil, append_msg: 'invalid_provider', code: :invalid_value)])
            end

            it 'should throw error when cloud attachments valid params are not sent' do
              params = create_note_params
              params[:cloud_attachments] = [{}]
              post :create, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('cloud_attachments', nil, append_msg: 'invalid_fields', code: :invalid_value)])
            end
          end
        end

        context 'notify_emails' do
          context 'valid' do
            it 'should create a note with notify emails' do
              params = create_note_params
              notify_emails = ["test<#{Faker::Internet.email}>"]
              params[:notify_emails] = notify_emails
              post :create, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['note']['notify_emails']).to be_eql(notify_emails)
            end
          end
          context 'invalid' do
            it 'should throw error when invalid emails sent' do
              params = create_note_params
              params[:notify_emails] = ['test<invalid_email>']
              post :create, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern_with_nested_field('notify_emails', '[0]', "It should be in the 'valid email address' format")])
            end
          end
        end

        context 'privilege' do
          it 'should create a note when a user has create problem access' do
            primary_workspace = Workspace.primary_workspace
            test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems manage_problems])
            ws_info = {
              workspace_info: [
                { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
              ]
            }
            agent = add_test_esm_agent(@account, ws_info)
            log_in(agent)
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(agent.single_access_token, 'X')
            post :create, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, create_note_params)
            expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          end

          it 'should not create a note when a user has restricted access' do
            custom_role_without_problem = create_role({ name: 'restricted problem create role', privilege_list: user.abilities - [:edit_problems, :create_problems] } )
            restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_problem.id}"], privileges: custom_role_without_problem.privileges })
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
            post :create, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, create_note_params)
            expect(response).to have_http_status(403)
          end
        end
      end

      context 'public' do
        before(:each) do
          stub_public_api
        end
        context 'notify_emails' do
          context 'valid' do
            it 'should create a note with notify emails' do
              params = create_note_params
              post :create, construct_params(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
              expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['note']['notify_emails']).to be_eql(params[:notify_emails])
            end
          end
          context 'invalid' do
            it 'should throw error when invalid emails sent' do
              params = create_note_params
              params[:notify_emails] = ['invalid_email']
              post :create, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern_with_nested_field('notify_emails', '[0]', "It should be in the 'valid email address' format")])
            end
          end
        end
      end

      it 'should create a note with sanitized html in body_html and body' do
        params = { body: "<!DOCTYPE html><html><head><title>Clickable Image Link</title></head><body><a href='https://google.com'><img src='https://cdn.pixabay.com/photo/2018/06/17/20/35/chain-3481377_1280.jpg' alt='Image' style='width:200px;height:200px;'><p>Click this now!</p></a><button onclick='showAlert()'>Click me for alert</button><script>function showAlert(){alert('ok');}</script> <del>deleted</del>  Check out my website at http://bing.com</body></html>" }
        post :create, params: request_params.merge!(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['note']['body']).to be_eql('<a href="https://google.com" rel="noreferrer"><img src="https://cdn.pixabay.com/photo/2018/06/17/20/35/chain-3481377_1280.jpg" alt="Image" style="width:200px;height:200px;"><div>Click this now!</div></a>Click me for alert <span>deleted</span>  Check out my website at <a href="http://bing.com" rel="noreferrer">http://bing.com</a>')
        expect(JSON.parse(response.body)['note']['body_text']).to be_eql('Click this now! Click me for alert deleted  Check out my website at http://bing.com')
      end
    end

    describe '#partner api transaction' do
      context 'partner_migration' do
        before(:each) do
          Account.current.partner_migrations.create({
            domain: 'abishek.freshservice.com',
            partner_name: 'Abishek',
            migration_user_id: Agent.first.user_id,
            token: 'dummy',
            planned_start_date: Time.now.utc.to_datetime,
            planned_end_date: 2.days.from_now.utc.to_datetime
          })
        end

        it 'should assign author from params if partner migration' do
          @current_user = Agent.first.user.make_current
          params = { body: '<div> Sample Pbm Note </div>', user_id: @current_user.id }
          request.headers[::ApplicationConcern::MIGRATION_HEADER] = Account.current.partner_migrations.first.token
          allow_any_instance_of(User).to(receive(:has_problem_permission?).and_return(true))
          allow(User).to(receive(:has_problem_permission?).and_return(true))
          post :create, params: request_params.merge!(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          expect(problem.reload.notes.last.user_id).to eq(@current_user.id)
        end

        it 'should not accept user_id unless partner migration' do
          params = { body: '<div> Sample Pbm Note </div>', user_id: Agent.first.user_id }
          post :create, params: request_params.merge!(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('user_id', :invalid_field)])
        end

        it 'should assign author as current api user if user_id not passed in partner migration' do
          params = { body: '<div> Sample Pbm Note </div>' }
          request.headers[::ApplicationConcern::MIGRATION_HEADER] = Account.current.partner_migrations.first.token
          post :create, params: request_params.merge!(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          expect(problem.reload.notes.last.user_id).to eq(User.current.id)
        end

        it 'should not create note if invalid user_id passed in partner migration' do
          params = { body: '<div> Sample Pbm Note </div>', user_id: 0 }
          request.headers[::ApplicationConcern::MIGRATION_HEADER] = Account.current.partner_migrations.first.token
          post :create, params: request_params.merge!(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          expect(response).to have_http_status(404)
          expect(JSON.parse(response.body)).to match_json_expression(request_error_pattern('invalid_user_id', 'user_id').stringify_keys!)
        end

        it 'should create note if user has edit permissions in partner migration' do
          params = { body: '<div> Sample Pbm Note </div>', user_id: Agent.first.user_id }
          request.headers[::ApplicationConcern::MIGRATION_HEADER] = Account.current.partner_migrations.first.token
          allow_any_instance_of(Itil::ApiChildObjectHelper).to(receive(:verify_itil_permission).and_return(true)) # to skip check_privilege which checks for api_current_user
          allow_any_instance_of(User).to receive(:privilege?).and_call_original
          allow_any_instance_of(User).to(receive(:privilege?).and_return(true)) # to handle other priv checks
          allow_any_instance_of(User).to(receive(:privilege?).with(:edit_problems, problem).and_return(true)) # checks for params[:user_id]
          allow_any_instance_of(User).to(receive(:privilege?).with(:create_problems, problem).and_return(false)) # checks for params[:user_id]
          post :create, params: request_params.merge!(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          expect(problem.reload.notes.last.user_id).to eq(params[:user_id])
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'should create note if user has create permissions in partner migration' do
          params = { body: '<div> Sample Pbm Note </div>', user_id: Agent.first.user_id }
          request.headers[::ApplicationConcern::MIGRATION_HEADER] = Account.current.partner_migrations.first.token
          allow_any_instance_of(Itil::ApiChildObjectHelper).to(receive(:verify_itil_permission).and_return(true)) # to skip check_privilege which checks for api_current_user
          allow_any_instance_of(User).to receive(:privilege?).and_call_original
          allow_any_instance_of(User).to(receive(:privilege?).and_return(true)) # to handle other priv checks
          allow_any_instance_of(User).to(receive(:privilege?).with(:edit_problems, problem).and_return(false)) # checks for params[:user_id]
          allow_any_instance_of(User).to(receive(:privilege?).with(:create_problems, problem).and_return(true)) # checks for params[:user_id]
          post :create, params: request_params.merge!(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          expect(problem.reload.notes.last.user_id).to eq(params[:user_id])
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'should not create note if user dont have permissions in partner migration' do
          params = { body: '<div> Sample Pbm Note </div>', user_id: Agent.first.user_id }
          request.headers[::ApplicationConcern::MIGRATION_HEADER] = Account.current.partner_migrations.first.token
          allow_any_instance_of(Itil::ApiChildObjectHelper).to(receive(:verify_itil_permission).and_return(true)) # to skip check_privilege which checks for api_current_user
          allow_any_instance_of(User).to receive(:privilege?).and_call_original
          allow_any_instance_of(User).to(receive(:privilege?).and_return(false)) # to handle other priv checks
          allow_any_instance_of(User).to(receive(:privilege?).with(:edit_problems, problem).and_return(false)) # checks for params[:user_id]
          allow_any_instance_of(User).to(receive(:privilege?).with(:create_problems, problem).and_return(false)) # checks for params[:user_id]
          post :create, params: request_params.merge!(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          expect(response).to have_http_status(403)
          expect(JSON.parse(response.body)).to match_json_expression(request_error_pattern('access_denied', 'user_id').stringify_keys!)
        end

        it 'should create note if user has all permissions in partner migration' do
          params = { body: '<div> Sample Pbm Note </div>', user_id: Agent.first.user_id }
          request.headers[::ApplicationConcern::MIGRATION_HEADER] = Account.current.partner_migrations.first.token
          allow_any_instance_of(User).to receive(:privilege?).and_call_original
          allow_any_instance_of(User).to(receive(:privilege?).and_return(true)) # to handle other priv checks
          allow_any_instance_of(Itil::ApiChildObjectHelper).to(receive(:verify_itil_permission).and_return(true)) # to skip check_privilege which checks for api_current_user
          allow_any_instance_of(User).to(receive(:privilege?).and_return(true)) # checks for params[:user_id]
          post :create, params: request_params.merge!(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          expect(problem.reload.notes.last.user_id).to eq(params[:user_id])
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'should throw 4xx incase of any exception while validating user privileges in partner migration' do
          params = { body: '<div> Sample Pbm Note </div>', user_id: Agent.first.user_id }
          request.headers[::ApplicationConcern::MIGRATION_HEADER] = Account.current.partner_migrations.first.token
          allow_any_instance_of(Account).to(receive(:users).and_raise(StandardError))
          post :create, params: request_params.merge!(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to match_json_expression(request_error_pattern('fetch_user_exception', 'user_id').stringify_keys!)
        end

        it 'should not create note if user dont have edit or create access' do
          request.headers[::ApplicationConcern::MIGRATION_HEADER] = Account.current.partner_migrations.first.token
          params = { body: '<div> Sample Pbm Note </div>', user_id: Agent.first.user_id }
          allow_any_instance_of(User).to receive(:privilege?).and_call_original
          allow_any_instance_of(User).to(receive(:privilege?).and_return(true)) # to handle other priv checks
          allow_any_instance_of(Itil::ApiChildObjectHelper).to(receive(:verify_itil_permission).and_return(true)) # to skip check_privilege which checks for api_current_user
          allow_any_instance_of(Itil::ApiNotesConcern).to(receive(:edit_create_access?).and_return(false))
          post :create, params: request_params.merge!(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          expect(response).to have_http_status(403)
          expect(JSON.parse(response.body)).to match_json_expression(request_error_pattern('user_insufficient_permissions', 'user_id').stringify_keys!)
        end

        it 'should not create note in partner migration if the action is not create' do
          request.headers[::ApplicationConcern::MIGRATION_HEADER] = Account.current.partner_migrations.first.token
          params = { body: '<div> Sample Pbm Note </div>', user_id: Agent.first.user_id }
          allow_any_instance_of(User).to receive(:privilege?).and_call_original
          allow_any_instance_of(User).to(receive(:privilege?).and_return(true)) # to handle other priv checks
          allow_any_instance_of(Itil::ApiChildObjectHelper).to(receive(:verify_itil_permission).and_return(true)) # to skip check_privilege which checks for api_current_user
          allow_any_instance_of(Itil::ApiNotesConcern).to(receive(:edit_create_access?).and_return(false))
          allow_any_instance_of(Itil::ApiNotesConcern).to(receive(:action_name).and_return('update'))
          post :create, params: request_params.merge!(params.merge({ problem_id: problem.display_id, type: 'itil_problems' }))
          expect(response).to have_http_status(404)
        end
      end
    end

    describe '#update' do

      context 'private' do
        before(:each) do
          stub_private_api
        end

        after(:each) do
          stub_public_api
        end
        context 'attachments' do
          context 'valid use cases' do
            it 'should update a note with local attachments' do
              params = update_problem_note_params
              att = create_user_draft_attachment
              params[:attachments] = [att.id]
              put :update, construct_params({ problem_id: problem_display_id(note), id: note.id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['note']['attachments'].length).to be_eql(1)
            end

            it 'should update a note(has one attachments attached) with new local attachment' do
              note.attachments.build(content: fixture_file_upload('/image33kb.jpg', 'image/jpg'), description: Faker::Lorem.characters(number: 10), account_id: @account.id)
              note.save
              params = update_problem_note_params
              att = create_user_draft_attachment
              params[:attachments] = [att.id]
              put :update, construct_params({ problem_id: problem_display_id(note), id: note.id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['note']['attachments'].length).to be_eql(2)
            end

            it 'should update a note with cloud attachments' do
              params = update_problem_note_params
              cloud_hash = { name: 'test1.jpg', attachment_url: 'https://drive.google.com/file/d/test1.jpg', provider: 'google_drive' }
              params[:cloud_attachments] = [cloud_hash]
              put :update, construct_params({ problem_id: problem_display_id(note), id: note.id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['note']['cloud_files'].length).to be_eql(1)
            end
          end

          context 'invalid use cases' do
            it 'should throw error when invalid local attachments sent' do
              params = update_problem_note_params
              params[:attachments] = [Time.now.to_i]
              put :update, construct_params({ problem_id: problem_display_id(note), id: note.id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('attachments', nil, append_msg: 'invalid_attachments', code: :invalid_value)])
            end

            it 'should throw error when max description sent' do
              params = update_problem_note_params(body: Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_TEXT + 1))
              put :update, construct_params({ problem_id: problem_display_id(note), id: note.id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('body', nil, append_msg: "Has #{ApiConstants::MAX_LENGTH_TEXT + 1} characters, it can have maximum of #{ApiConstants::MAX_LENGTH_TEXT} characters", code: :invalid_value)])
            end

            it 'should throw error when invalid local attachments sent as string' do
              params = update_problem_note_params
              params[:attachments] = ['test']
              put :update, construct_params({ problem_id: problem_display_id(note), id: note.id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern_with_nested_field('attachments', '[0]', 'It should be of type Integer', code: :datatype_mismatch)])
            end

            it 'should throw error when max attachments size exceed' do
              note.attachments.build(content: fixture_file_upload('/image33kb.jpg', 'image/jpg'), description: Faker::Lorem.characters(number: 10), account_id: @account.id)
              note.save
              att1 = create_user_draft_attachment
              att2 = create_user_draft_attachment
              update_attachment_size(att1)
              update_attachment_size(att2, 30 * 1024 * 1024)
              params = update_problem_note_params
              params[:attachments] = [att1.id, att2.id]
              put :update, construct_params({ problem_id: problem_display_id(note), id: note.id, type: 'itil_problems' }, params)
              att1.reload
              att2.reload
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('attachments', nil, append_msg: "Total attachment(s) size is #{att1.content_file_size + att2.content_file_size}, it should not exceed #{AccountConstants.max_attachment_size_bytes}", code: :invalid_size)])
            end

            it 'should throw error when invalid cloud attachments params sent' do
              params = create_note_params
              cloud_hash = { attachment_url: 'test', provider: 'box_test', name: 'test.txt', test: 'test' }
              params[:cloud_attachments] = [cloud_hash]
              put :update, construct_params({ problem_id: problem_display_id(note), id: note.id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('test', :invalid_field)])
            end

            it 'should throw error when invalid cloud attachments provider sent' do
              params = update_problem_note_params
              cloud_hash = { attachment_url: 'test', provider: 'box_test', name: 'test.txt' }
              params[:cloud_attachments] = [cloud_hash]
              put :update, construct_params({ problem_id: problem_display_id(note), id: note.id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('cloud_attachments', nil, append_msg: 'invalid_provider', code: :invalid_value)])
            end

            it 'should throw error when cloud attachments valid params are not sent' do
              params = update_problem_note_params
              params[:cloud_attachments] = [{}]
              put :update, construct_params({ problem_id: problem_display_id(note), id: note.id, type: 'itil_problems' }, params)
              expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
              expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('cloud_attachments', nil, append_msg: 'invalid_fields', code: :invalid_value)])
            end
          end
        end

        context 'privilege' do
          it 'should not update a note when a user has restricted edit access' do
            custom_role_without_problem = create_role({ name: 'restricted problem create role', privilege_list: user.abilities - [:edit_problems] } )
            restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_problem.id}"], privileges: custom_role_without_problem.privileges })
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
            put :update, construct_params({ problem_id: problem_display_id(note), id: note.id, type: 'itil_problems' }, update_problem_note_params)
            expect(response).to have_http_status(403)
          end
        end
      end
    end

    private
    def problem_display_id(note_obj)
      problem_obj = note_obj.notable
      problem_obj.display_id
    end

    context 'public' do
      before(:each) do
        stub_public_api
      end

      it 'should update a note with html body' do
        current_note = create_problem_note(user_id: @agent.id, problem_id: problem.id, body: 'simple')
        params = { body: "<!DOCTYPE html><html><head><title>Clickable Image Link</title></head><body><a href='https://google.com'><img src='https://cdn.pixabay.com/photo/2018/06/17/20/35/chain-3481377_1280.jpg' alt='Image' style='width:200px;height:200px;'><p>Click this now!</p></a><button onclick='showAlert()'>Click me for alert</button><script>function showAlert(){alert('ok');}</script> <del>deleted</del>  Check out my updated website at http://bing.com</body></html>" }
        post :update, params: construct_params({ problem_id: problem.display_id, type: 'itil_problems', id: current_note.id }, params)[:params]
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['note']['body']).to be_eql('<a href="https://google.com" rel="noreferrer"><img src="https://cdn.pixabay.com/photo/2018/06/17/20/35/chain-3481377_1280.jpg" alt="Image" style="width:200px;height:200px;"><div>Click this now!</div></a>Click me for alert <span>deleted</span>  Check out my updated website at <a href="http://bing.com" rel="noreferrer">http://bing.com</a>')
        expect(JSON.parse(response.body)['note']['body_text']).to be_eql('Click this now! Click me for alert deleted  Check out my updated website at http://bing.com')
      end
    end
  end
end
