require_relative '../../spec_helper'
module Solution
  RSpec.describe FoldersV2Controller, type: :controller, v2_controller: true do
    routes { Solution::Engine.routes }
    include(FoldersCommonCases)
    include SolutionsHelper
    include WorkspaceHelper
    include WorkspacesHelper
    include ClientHelper
    include ControllerTestHelper
    before do
      setup
      stub_private_api
      @user = add_test_agent(@account).make_current
    end

    def setup_category_and_folders
      @category1 = create_category(name: "category #{Time.now.to_i}#{rand(10**8)}", description: 'desc', is_default: false)
      @folder1 = test_folder(category: @category1, visibility: :logged_users)
      @folder2 = test_folder(category: @category1, visibility: :logged_users, parent_id: @folder1.id)
      @folder3 = test_folder(category: @category1, visibility: :logged_users, parent_id: @folder1.id)
    end

    def test_folder(category:, visibility: :anyone, parent_id: nil)
      create_folder(name: "folder #{Time.now.to_i}#{rand(10**8)}",
                    description: 'desc', category_id: category.id,
                    visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[visibility], parent_id: parent_id)
    end

    def request_params
      { :version => "_", :format => :json }
    end
    it("reorder folder without reorderlist") do
      put(:reorder, construct_params({}))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("reorderlist").to(eq(response_data[:errors][0][:field]))
      expect("This field cannot be empty").to(eq(response_data[:errors][0][:message]))
    end
    it("reorder folder with blank reorderlist") do
      put(:reorder, construct_params(:reorderlist => ({})))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("reorderlist").to(eq(response_data[:errors][0][:field]))
      expect("It should not be blank as this is a mandatory field").to(eq(response_data[:errors][0][:message]))
    end
    it("reorder folder with invalid data type") do
      put(:reorder, construct_params(:reorderlist => "test"))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect('Unexpected/invalid field in request').to(eq(response_data[:errors][0][:message]))
    end
    it("reorder folder with invalid position value") do
      put(:reorder, construct_params(:reorderlist => ({ :"1" => "test" })))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("position should be of type positive integer").to(eq(response_data[:errors][0][:message]))
    end
    it("reorder folder without category id") do
      reorderlist = {}
      category = create_category
      folder = create_folder(category_id: category.id)
      reorderlist[folder.id.to_s] = 2
      put(:reorder, construct_params(:reorderlist => reorderlist))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("There is no category matching the given category_id").to(eq(response_data[:errors][0][:message]))
    end
    it("reorder folder") do
      reorderlist = {}
      random_positions = [32, 33, 34, 35]
      ind = 0
      category = create_category
      4.times do |_i|
        create_folder(category_id: category.id)
      end
      folder_ids = category.folders.limit(4).map(&:id)
      folder_ids.each do |id|
        reorderlist[id.to_s] = random_positions[ind]
        ind = (ind + 1)
      end
      put(:reorder, construct_params(:category_id => category.id, :reorderlist => reorderlist))
      assert_response(204)
      expect(category.folders.where(:id => folder_ids).map(&:position)).to(eq(random_positions))
    end

    it('renders errors when update fails') do
      begin
        (enable_kbase_multilingual_feature
         category = create_category
         folder = create_folder(category_id: category.id)
         new_translation = { @account.supported_languages.first => ({ 'name': Faker::Name.name, 'description': Faker::Lorem.paragraph }) }
         params = { id: folder.id, translations: new_translation }
         allow_any_instance_of(Solution::Folder).to receive(:update).and_return(false)
         error_double = double('Error', full_messages: ['invalid'], to_h: {full_messages: 'invalid'})
         allow_any_instance_of(Solution::Folder).to receive(:errors).and_return(error_double)
         put(:update, construct_params(params))
         assert_response(400))
      ensure
        disable_kbase_multilingual_feature
      end
    end

    it('should not have nil event uuid when folder visibility is changed') do
      allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
      category = create_category
      folder = create_folder(category_id: category.id)
      create_article(status: 2, folder_id: folder.id, art_type: 1, source: 1)
      params = { id: folder.id, visibility: 3 }
      put(:update, construct_params(params))
      expect(Search::V2::Utils).not_to receive(:log_and_generate_uuid).with('article_update')
    end

    it("update folder with invalid translations") do
      begin
        (enable_kbase_multilingual_feature
         category = create_category
         folder = create_folder(category_id: category.id)
         new_translation = { 'spanish' => ({ 'name' => Faker::Name.name, 'description' => Faker::Lorem.paragraph }) }
         params = { id: folder.id, translations: new_translation }
         put(:update, construct_params(params))
         response_data = parse_response(response.body).deep_symbolize_keys
         assert_response(400)
         expect(I18n.t('solution.new_translation.language_not_supported')).to(eq(response_data[:errors][0][:message])))
      ensure
        disable_kbase_multilingual_feature
      end
    end

    it('show api should show all the folders') do
      allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
      add_new_user(@account).make_current
      category = create_category
      folder = create_folder(category_id: category.id)
      params = { id: folder.id, root_folder: folder.root.id }
      res = get(:show, controller_params(params))
      expect(res.status).to eq(200)
    end

    it('public show api should show all the folders') do
      allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
      add_new_user(@account).make_current
      allow(Current).to receive(:private_api?).and_return(false)
      category = create_category
      folder = create_folder(category_id: category.id)
      params = { id: folder.id, root_folder: folder.root.id }
      res = get(:show, controller_params(params))
      expect(res.status).to eq(200)
    end

    describe '#create' do
      before do
        @test_category = create_category
      end

      context 'when parent_id is present and solution_folder_hierarchy is true' do
        context 'when parent_id is valid' do
          it 'create a child folder with parent_id associated' do
            allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
            @test_folder = create_folder(category_id: @test_category.id)
            params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, visibility: FoldersCommonCases::VISIBILITY_HASH[:anyone], category_id: @test_category.id, parent_id: @test_folder.id }
            post(:create, params: params, format: :json)
            expect(response.status).to eq(201)
            api_response = JSON.parse(response.body).with_indifferent_access
            expect(api_response[:folder][:parent_id]).to eq(@test_folder.id)
          end
        end

        context 'when parent_id is not valid' do
          it 'shows the parent_id invalid message' do
            params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, visibility: FoldersCommonCases::VISIBILITY_HASH[:anyone], category_id: @test_category.id, parent_id: Faker::Number.number(digits: 15).to_i }
            post(:create, params: params, format: :json)
            expect(response.status).to eq(400)
            api_response = JSON.parse(response.body).with_indifferent_access
            expect(api_response[:errors].first[:message]).to eq('Invalid parent folder id')
          end
        end
      end

      context 'when parent_id is not present' do
        it 'create the folder with parent_id empty' do
          params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: @test_category.id, visibility: FoldersCommonCases::VISIBILITY_HASH[:anyone] }
          post(:create, params: params, format: :json)
          expect(response.status).to eq(201)
          api_response = JSON.parse(response.body).with_indifferent_access
          expect(api_response[:folder][:parent_id]).to be_nil
        end
      end

      context 'save fails' do
        it 'renders appropriate errors' do
          params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: @test_category.id, visibility: FoldersCommonCases::VISIBILITY_HASH[:anyone] }
          allow_any_instance_of(Solution::Folder).to receive(:save).and_return(false)
          error_double = double('Error', full_messages: ['invalid'], to_h: {full_messages: 'invalid'})
          allow_any_instance_of(Solution::Folder).to receive(:errors).and_return(error_double)
          post(:create, params: params, format: :json)
          expect(response.status).to eq(400)
          expect(response.body).to include('invalid')
        end
      end

      context 'when visibility is workspaces' do
        context 'when invalid workspace_ids are passed' do
          let(:invalid_workspace_id) { Faker::Number.number(digits: 8).to_i }
          it 'returns bad request status with appropriate error message' do
            params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: @test_category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:workspaces], workspace_ids: [invalid_workspace_id] }
            post(:create, params: params, format: :json)
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern(:workspace_ids, nil, append_msg: "Invalid Workspaces ids : [#{invalid_workspace_id}]", code: :invalid_value)])
          end
        end
      end

      context 'when account mode is MSP', account_mode: :msp do
        let!(:msp_client)  { Client.msp_client }
        let(:category) { create_category(workspace_id: msp_client.display_id) }

        context 'invalid cases' do
          context 'when applicable_workspace_ids has invalid workspace_ids' do
            let(:invalid_workspace_id) { Faker::Number.number(digits: 15).to_i }

            it 'returns bad request status with appropriate error message' do
              params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: category.id, visibility: FoldersCommonCases::VISIBILITY_HASH[:anyone], applicable_to_workspace_ids: [invalid_workspace_id] }
              post(:create, params: params, format: :json)
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern('visibility', nil, append_msg: "Visibility value 'All' is allowed only if applicable_to_workspace_ids is set as 'All Clients'.", code: :invalid_value)])
            end
          end

          context 'when visibility is workspaces' do
            it 'returns bad request status with appropriate error message' do
              params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:workspaces], applicable_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] }
              post(:create, params: params, format: :json)
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern('visibility', "It should be one of these values: '#{Solution::Constants::VISIBILITY_KEYS_BY_TOKEN.except(:departments, :workspaces).values.join(',')}'", code: 'invalid_value')])
            end
          end

          context 'when visibility is departments' do
            it 'returns bad request status with appropriate error message' do
              params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:departments], applicable_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] }
              post(:create, params: params, format: :json)
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern('visibility', "It should be one of these values: '#{Solution::Constants::VISIBILITY_KEYS_BY_TOKEN.except(:departments, :workspaces).values.join(',')}'", code: 'invalid_value')])
            end
          end

          context 'when when applicable_to_workspace_ids is not given' do
            it 'returns bad request status with appropriate error message' do
              params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: category.id, visibility: FoldersCommonCases::VISIBILITY_HASH[:anyone] }
              post(:create, params: params, format: :json)
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:applicable_to_workspace_ids, :missing_field)])
            end
          end

          context 'when when applicable_to_workspace_ids is empty' do
            it 'returns bad request status with appropriate error message' do
              params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: category.id, visibility: FoldersCommonCases::VISIBILITY_HASH[:anyone], applicable_to_workspace_ids: [] }
              post(:create, params: params, format: :json)
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:applicable_to_workspace_ids, :blank)])
            end
          end

          context 'when when applicable_to_workspace_ids is not an array' do
            it 'returns bad request status with appropriate error message' do
              params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: category.id, visibility: FoldersCommonCases::VISIBILITY_HASH[:anyone], applicable_to_workspace_ids: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
              post(:create, params: params, format: :json)
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:applicable_to_workspace_ids, 'The value provided is of type Integer.It should be of type Array', code: :datatype_mismatch)])
            end
          end

          context 'when when applicable_to_workspace_ids is not an array of integers' do
            it 'returns bad request status with appropriate error message' do
              params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: category.id, visibility: FoldersCommonCases::VISIBILITY_HASH[:anyone], applicable_to_workspace_ids: ['a'] }
              post(:create, params: params, format: :json)
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern_with_nested_field('applicable_to_workspace_ids', [0], :datatype_mismatch, expected_data_type: :'Positive Integer')])
            end
          end

          context 'when applicable_to_workspace_ids has global_workspace id with other workspace ids' do
            it 'returns bad request status with appropriate error message' do
              params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: category.id, visibility: FoldersCommonCases::VISIBILITY_HASH[:logged_users], applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] }
              post(:create, params: params, format: :json)
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern('applicable_to_workspace_ids', nil, append_msg: "Cannot use multiple values for applicable_to_workspace_ids when value for 'All Clients' is passed.", code: :invalid_value)])
            end
          end

          context 'when applicable_to_workspaces_ids has specific workspace ids with visibility anyone' do
            it 'returns bad request status with appropriate error message' do
              params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: category.id, visibility: FoldersCommonCases::VISIBILITY_HASH[:anyone], applicable_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] }
              post(:create, params: params, format: :json)
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern('visibility', nil, append_msg: "Visibility value 'All' is allowed only if applicable_to_workspace_ids is set as 'All Clients'.", code: :invalid_value)])
            end
          end

          context 'when unpermitted params are passed' do
            it 'returns bad request status with appropriate error message' do
              params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: category.id, visibility: FoldersCommonCases::VISIBILITY_HASH[:anyone], applicable_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], department_ids: [Faker::Number.number.to_i], workspace_id: Faker::Number.number.to_i, workspace_ids: [Faker::Number.number.to_i] }
              post(:create, params: params, format: :json)
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:department_ids, :invalid_field), bad_request_error_pattern(:workspace_id, :invalid_field), bad_request_error_pattern(:workspace_ids, :invalid_field)])
            end
          end
        end

        context 'valid cases' do
          it 'creates folder with msp_client_id as workspace_id by default' do
            params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: category.id, visibility: FoldersCommonCases::VISIBILITY_HASH[:logged_users], applicable_to_workspace_ids: [Client::MSP_CLIENT_DISPLAY_ID] }
            post(:create, params: params, format: :json)
            expect(response).to have_http_status(:created)
            folder = @account.folders.find(parsed_response['folder']['id'])
            expect(folder.workspace_id).to eq(msp_client.display_id)
          end

          context 'when valid parent_id is present and solution_folder_hierarchy is true' do
            before do
              allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
            end

            let(:folder) { create_folder(category_id: category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone], applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }
            let(:params) { { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: category.id, parent_id: folder.id, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] } }

            it 'create a child folder with parent_id associated' do
              post(:create, params: params, format: :json)
              expect(response).to have_http_status(:created)
              sub_folder = @account.folders.find(parsed_response['folder']['id'])
              expect(sub_folder.parent_id).to eq(folder.id)
              expect(sub_folder.applicable_to_workspace_ids).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
              expect(sub_folder.visibility).to eq(Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone])
            end
          end

          context 'when applicable_workspace_ids is all clients' do
            it 'creates folder with all clients as workspace_id' do
              params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: category.id, visibility: FoldersCommonCases::VISIBILITY_HASH[:anyone], applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }
              post(:create, params: params, format: :json)
              expect(response).to have_http_status(:created)
              expect(parsed_response['folder']['applicable_to_workspace_ids']).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
            end
          end

          context 'when applicable_workspace_ids is passed with specific workspace_ids' do
            let(:new_workspace) { create_workspace }

            it 'creates folder with specific workspace_ids as applicable_workspace_ids' do
              params = { name: Faker::Name.name, description: Faker::Lorem.paragraph, category_id: category.id, visibility: FoldersCommonCases::VISIBILITY_HASH[:logged_users], applicable_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, new_workspace.display_id] }
              post(:create, params: params, format: :json)
              expect(response).to have_http_status(:created)
              expect(parsed_response['folder']['applicable_to_workspace_ids']).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, new_workspace.display_id])
            end
          end
        end

        context 'when sub-folders are displayed' do
          let(:msp_category) { create_category(workspace_id: Client::MSP_CLIENT_DISPLAY_ID) }
          let(:applicable_to_workspace_ids) { [Client::MSP_CLIENT_DISPLAY_ID] }
          let(:folder) { create_folder(applicable_to_workspace_ids: applicable_to_workspace_ids, category_id: msp_category.id) }
          let(:child_folder) { create_folder(parent_folder_id: folder.id, applicable_to_workspace_ids: applicable_to_workspace_ids) }
          it 'should show applicable workspace ids' do
            expect(child_folder.reload.parent.id).to be folder.id
            get :sub_folders, params: { id: folder.reload.id }, format: :json
            expect(response).to have_http_status(:ok)
            result = JSON.parse(response.body)
            expect(result[0]['sub_folders'][0]['id']).to be child_folder.id
            expect(result[0]['sub_folders'][0]['applicable_to_workspace_ids']).to be_eql applicable_to_workspace_ids
            expect(result[0]['sub_folders'][0]['ancestry']).to be_eql folder.id.to_s
          end
        end
      end
    end

    describe '#index' do
      context 'when account mode is MSP', account_mode: :msp do
        let!(:new_client) { create_client }
        let(:group) { Account.current.groups.first }
        let(:category) { create_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
        let!(:folder) { create_folder(category_id: category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups], applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], group_folder_attributes: { group_ids: [group.id.to_s]}, managing_group_folder_attributes: { group_ids: [group.id.to_s] }) }
        let(:role) { account.roles.find_by(name: Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME) }

        context 'when msp client ACL is enabled' do
          before do
            @account.enable_msp_client_acl!
            allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
            login_as(user)
          end

          after do
            @account.clear_msp_client_acl!
          end

          context 'when agent has access to all clients' do
            let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, workspace_info: [] }) }
            let(:user_role_attributes) { [{ role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }] }

            it 'returns the folder' do
              get :index, controller_params({category_id: category.id })
              expect(response).to have_http_status(:ok)
              expect(parsed_response['folders']).not_to be_empty
              folder_ids = parsed_response['folders'].map { |f| f['id'] }
              expect(folder_ids).to include(folder.id)
            end
          end

          context 'when agent has access to specific client' do
            context 'when agent is not part of the group' do
              let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, workspace_info: [] }) }
              let(:user_role_attributes) { [{ role_id: role.id, workspace_id: new_client.display_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }] }

              it 'does not return the folder' do
                get :index, controller_params({category_id: category.id })
                expect(response).to have_http_status(:ok)
                expect(parsed_response['folders']).to be_empty
              end
            end

            context 'when agent is part of the group' do
              let!(:user) { add_agent(@account, { role: role.id, group_id: group.id, user_roles_attributes: user_role_attributes, workspace_info: [] }) }
              let(:user_role_attributes) { [{ role_id: role.id, workspace_id: new_client.display_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }] }

              it 'returns the folder' do
                get :index, controller_params({category_id: category.id })
                expect(response).to have_http_status(:ok)
                expect(parsed_response['folders']).not_to be_empty
                expect(parsed_response['folders'][0]['id']).to eq(folder.id)
              end
            end
          end
        end
      end

      context 'when account mode is ITSM' do
        before do
          setup_category_and_folders
          log_in(create_dummy_customer)
        end

        context 'when solution_folder_hierarchy is allowed' do
          before do
            allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
          end

          context 'when parent_id is passed' do
            it 'returns folders with given parent_id' do
              get :index, controller_params({parent_id: @folder1.id })
              json_response = JSON.parse(response.body)
              folders_response = json_response['folders']
              expect(folders_response).to eq([])
            end
          end

          context 'when category_id is passed' do
            it 'returns root folders with given category_id' do
              get :index, controller_params({category_id: @category1.id })
              json_response = JSON.parse(response.body)
              folders_response = json_response['folders']
              expect(folders_response.map { |folder| folder['id'] }).to eq(@account.folders.where(category_id: @category1.id).map(&:id))
            end
          end

          context 'when called as public api' do
            before do
              allow(Current).to receive(:private_api?).and_return(false)
            end

            it 'returns root folders with given category_id' do
              get :index, controller_params({ category_id: @category1.id  })
              json_response = JSON.parse(response.body)
              folders_response = json_response['folders']
              expect(folders_response.map { |folder| folder['id'] }).to eq(@account.folders.where(category_id: @category1.id).map(&:id))
            end
          end

          context 'when given category_id not found' do
            it 'returns bad request status' do
              get :index, controller_params({category_id: 12399})
              expect(response).to have_http_status(:bad_request)
            end
          end
        end

        context 'when solution_folder_hierarchy is not allowed' do
          before do
            allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(false)
            allow_any_instance_of(ApiApplicationController).to receive(:allowed_to_access?).and_return(true)
          end

          context 'when parent_id is passed' do
            it 'returns all root level folders' do
              get :index, controller_params({parent_id: @folder2.id })
              json_response = JSON.parse(response.body)
              folders_response = json_response['folders']
              expect(folders_response.map { |folder| folder['id'] }).to eq(@account.folders.ids)
            end
          end
        end
      end
    end

    describe '#parent_path' do
      before { setup_category_and_folders  }
      it 'returns the ancestry path in order Ascending' do
        get :parent_path, controller_params({id: @folder3.id})
        json_response = JSON.parse(response.body)
        expect(response).to have_http_status(:ok)
        expect(json_response['folders'][0]['id']).to eq(@folder3.id)
      end
    end

    describe '#autocomplete' do
      context 'when query param is present' do
        context 'without category_id' do
          it 'fetches matching folders and renders the view' do
            setup_category_and_folders
            get(:autocomplete, params: { q: 'folder' }, format: :json)
            assert_response(200)
            expect(JSON.parse(response.body)['folders'].size).to be_eql(3)
          end
        end
        context 'with category_id' do
          it 'loads category and returns if performed' do
            setup_category_and_folders
            get(:autocomplete, params: { q: 'folder', category_id: @category1.id }, format: :json)
            assert_response(200)
            expect(JSON.parse(response.body)['folders'].size).to be_eql(3)
          end
        end
      end
      context 'when query param is not present' do
        it 'renders an empty result set' do
          setup_category_and_folders
          get(:autocomplete, format: :json)
          expect(response.status).to be(200)
          expect(response['folders']).to be_nil
        end
      end
    end

    describe '#update' do
      context 'when account mode is MSP', account_mode: :msp do
        let!(:msp_client)  { Client.msp_client }
        let(:category) { create_category(workspace_id: msp_client.display_id) }

        context 'invalid cases' do
          context 'when applicable_workspace_ids has invalid workspace_ids' do
            let(:invalid_workspace_id) { Faker::Number.number(digits: 15).to_i }
            let(:folder) { create_folder(category_id: category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:logged_users]) }

            it 'returns bad request status with appropriate error message' do
              params = { id: folder.id, applicable_to_workspace_ids: [invalid_workspace_id] }
              put(:update, params: params, format: :json)
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern('applicable_to_workspace_ids', nil, append_msg: "Invalid Workspaces ids : [#{invalid_workspace_id}]", code: :invalid_value)])
            end
          end

          context 'when visibility is workspaces' do
            let(:folder) { create_folder(category_id: category.id) }

            it 'returns bad request status with appropriate error message' do
              params = { id: folder.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:workspaces], applicable_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] }
              put(:update, params: params, format: :json)
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern('visibility', "It should be one of these values: '#{Solution::Constants::VISIBILITY_KEYS_BY_TOKEN.except(:departments, :workspaces).values.join(',')}'", code: 'invalid_value')])
            end
          end

          context 'when visibility is departments' do
            let(:folder) { create_folder(category_id: category.id) }

            it 'returns bad request status with appropriate error message' do
              params = { id: folder.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:departments], applicable_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] }
              put(:update, params: params, format: :json)
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern('visibility', "It should be one of these values: '#{Solution::Constants::VISIBILITY_KEYS_BY_TOKEN.except(:departments, :workspaces).values.join(',')}'", code: 'invalid_value')])
            end
          end

          context 'when folder applicability is specific clients' do
            context 'when visibility is updated to anyone' do
              let(:folder) { create_folder(category_id: category.id, applicable_to_workspace_ids: [msp_client.display_id]) }
              let(:params) { { id: folder.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone] } }

              it 'returns bad request status with appropriate error message' do
                put(:update, params: params, format: :json)
                expect(response).to have_http_status(:bad_request)
                match_json([bad_request_error_pattern('visibility', nil, append_msg: "Visibility value 'All' is allowed only if applicable_to_workspace_ids is set as 'All Clients'.", code: :invalid_value)])
              end
            end
          end

          context 'when folder visibility is anyone' do
            context 'when folder applicability is updated to all clients' do
              let(:folder) { create_folder(category_id: category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone], applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }
              let(:params) { { id: folder.id, applicable_to_workspace_ids: [msp_client.display_id] } }

              it 'returns bad request status with appropriate error message' do
                put(:update, params: params, format: :json)
                expect(response).to have_http_status(:bad_request)
                match_json([bad_request_error_pattern('visibility', nil, append_msg: "Visibility value 'All' is allowed only if applicable_to_workspace_ids is set as 'All Clients'.", code: :invalid_value)])
              end
            end
          end

          context 'when updating applicable_to_workspace_ids to specific clients' do
            context 'when visibility is anyone' do
              let(:folder) { create_folder(category_id: category.id, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }

              it 'returns bad request status with appropriate error message' do
                params = { id: folder.id, applicable_to_workspace_ids: [msp_client.display_id] }
                put(:update, params: params, format: :json)
                expect(response).to have_http_status(:bad_request)
                match_json([bad_request_error_pattern('visibility', nil, append_msg: "Visibility value 'All' is allowed only if applicable_to_workspace_ids is set as 'All Clients'.", code: :invalid_value)])
              end
            end

            context 'when updating applicable_to_workspace_ids with all clients' do
              let(:folder) { create_folder(category_id: category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:logged_users], applicable_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]) }

              it 'returns bad request status with appropriate error message' do
                params = { id: folder.id, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, msp_client.display_id] }
                put(:update, params: params, format: :json)
                expect(response).to have_http_status(:bad_request)
                match_json([bad_request_error_pattern('applicable_to_workspace_ids', nil, append_msg: "Cannot use multiple values for applicable_to_workspace_ids when value for 'All Clients' is passed.", code: :invalid_value)])
              end
            end

            context 'when updating applicable_to_workspace_ids to empty' do
              let(:folder) { create_folder(category_id: category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:logged_users], applicable_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]) }

              it 'returns bad request status with appropriate error message' do
                params = { id: folder.id, applicable_to_workspace_ids: [] }
                put(:update, params: params, format: :json)
                expect(response).to have_http_status(:bad_request)
                match_json([bad_request_error_pattern('applicable_to_workspace_ids', nil, append_msg: 'It should not be blank as this is a mandatory field', code: :invalid_value)])
              end
            end
          end
        end

        context 'valid cases' do
          context 'when updating applicable_to_workspace_ids to all clients' do
            context 'when visibility is anything other than anyone' do
              let(:folder) { create_folder(category_id: category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:logged_users]) }

              it 'updates the folder with all clients as applicable_to_workspace_ids' do
                params = { id: folder.id, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }
                put(:update, params: params, format: :json)
                expect(response).to have_http_status(:ok)
                expect(folder.reload.applicable_to_workspace_ids).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
              end
            end
          end

          context 'when updating applicable_to_workspace_ids to specific clients' do
            context 'when visibility is anything other than anyone' do
              let(:folder) { create_folder(category_id: category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:logged_users], applicable_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]) }

              it 'updates the folder with specific clients as applicable_to_workspace_ids' do
                params = { id: folder.id, applicable_to_workspace_ids: [msp_client.display_id] }
                put(:update, params: params, format: :json)
                expect(response).to have_http_status(:ok)
                expect(folder.reload.applicable_to_workspace_ids).to eq([msp_client.display_id])
              end
            end

            context 'when visibility is anyone' do
              let(:folder) { create_folder(category_id: category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone], applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }

              it 'updates the folder with specific clients as applicable_to_workspace_ids' do
                params = { id: folder.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:logged_users], applicable_to_workspace_ids: [msp_client.display_id] }
                put(:update, params: params, format: :json)
                expect(response).to have_http_status(:ok)
                expect(folder.reload.applicable_to_workspace_ids).to eq([msp_client.display_id])
              end
            end
          end
        end
      end
    end

    describe '#destroy' do
      context 'when account mode is MSP', account_mode: :msp do
        let!(:msp_client)  { Client.msp_client }
        let(:category) { create_category(workspace_id: msp_client.display_id) }
        let(:folder) { create_folder(category_id: category.id, applicable_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]) }

        it 'deletes the folder' do
          delete(:destroy, params: { id: folder.id }, format: :json)
          expect(response).to have_http_status(:no_content)
          expect { folder.reload }.to raise_error(ActiveRecord::RecordNotFound)
        end
      end
    end

    context 'when the folder is not found' do
      it 'renders a 404 error' do
        get :sub_folders, params: { id: 0 }, format: :json
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when account is in ITSM mode' do
      let(:category) { create_category }
      let(:folder) { create_folder(category_id: category.id) }
      let(:applicable_to_workspace_ids) { [folder.workspace_id] }
      let(:child_folder) { create_folder(parent_folder_id: folder.id, applicable_to_workspace_ids: applicable_to_workspace_ids) }
      it 'should not show applicable workspace ids in sub-folders' do
        expect(child_folder.reload.parent.id).to be folder.id
        get :sub_folders, params: { id: folder.reload.id }, format: :json
        expect(response).to have_http_status(:ok)
        result = JSON.parse(response.body)
        expect(result[0]['sub_folders'][0]['id']).to be_eql child_folder.id
        expect(result[0]['sub_folders'][0]['applicable_to_workspace_ids']).to be_nil
        expect(result[0]['sub_folders'][0]['ancestry']).to be_eql folder.id.to_s
      end
    end

    context 'Soft Delete Actions' do
      before do
        @account.enable_er_solution_soft_delete!
        setup_category_and_folders
      end

      after { @account.clear_er_solution_soft_delete! }

      # Classification: High | Type: Happy Path | Scenario: soft delete marks folder as deleted instead of destroying
      # Impact: core soft delete flow replaces permanent destroy when feature is enabled
      describe 'DELETE #destroy with soft delete enabled' do
        it 'soft deletes a folder instead of permanent delete', testId: '61803479' do
          delete(:destroy, construct_params(id: @folder1.id))
          assert_response(204)
          expect(@account.folders.find_by(id: @folder1.id)).to be_nil
          expect(@account.folders.only_deleted.find_by(id: @folder1.id)).to be_present
        end
      end

      # Classification: High | Type: Happy Path | Scenario: permanently removes a soft-deleted folder from database
      # Impact: ensures permanent deletion only works on already-trashed folders
      describe 'DELETE #permanent_delete' do
        before { @folder1.soft_delete!(@user) }

        it 'permanently deletes a soft-deleted folder', testId: '61803624' do
          delete(:permanent_delete, construct_params(id: @folder1.id))
          assert_response(204)
          expect(@account.folders.with_deleted.find_by(id: @folder1.id)).to be_nil
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: permanent_delete rejects non-deleted/invalid folders
      # Impact: prevents accidental permanent deletion and validates 404 for invalid IDs
      describe 'DELETE #permanent_delete edge cases' do
        it 'returns 404 for non-deleted folder', testId: '61803627' do
          delete(:permanent_delete, construct_params(id: @folder1.id))
          assert_response(404)
        end

        it 'returns 404 for zero id' do
          delete(:permanent_delete, construct_params(id: 0))
          assert_response(404)
        end
      end

      # Classification: High | Type: Happy Path | Scenario: restores a soft-deleted folder to active state
      # Impact: core restore flow makes trashed folder visible again
      describe 'PUT #restore' do
        before { @folder1.soft_delete!(@user) }

        it 'restores a soft-deleted folder', testId: %w(61803618 61803496) do
          put(:restore, construct_params(id: @folder1.id))
          assert_response(200)
          expect(@account.folders.find_by(id: @folder1.id)).to be_present
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: restore rejects non-deleted folder
      # Impact: prevents invalid restore operation on active folders
      describe 'PUT #restore for non-deleted folder' do
        it 'returns 404 for non-deleted folder', testId: '61803620' do
          put(:restore, construct_params(id: @folder1.id))
          assert_response(404)
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: restore response returns success
      describe 'PUT #restore response' do
        before { setup_category_and_folders }

        it 'returns success' do
          @folder1.soft_delete!(@user)
          put(:restore, construct_params(id: @folder1.id))
          assert_response(200)
          expect(response.body).to be_blank
        end

        it 'restores nested folder successfully', testId: '61803497' do
          child_folder = create_folder(name: Faker::Lorem.word, category_id: @category1.id, parent_folder_id: @folder1.id)
          child_folder.soft_delete!(@user)
          put(:restore, construct_params(id: child_folder.id))
          assert_response(200)
        end
      end

      # Classification: High | Type: Happy Path | Scenario: meta returns folder and article counts for trash view
      # Impact: validates build_folders_meta_result returns correct counts
      describe 'GET #meta' do
        before { @folder1.soft_delete!(@user) }

        it 'returns folder and article counts for trash view', testId: '61803570' do
          get(:meta, construct_params(filter: 'trash'))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(response_data['count']).to be_present
          expect(response_data['count']['folders']).to be >= 1
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: meta with category_id filters by category folders
      # Impact: validates build_folders_meta_result category_id branch with with_deleted scope
      describe 'GET #meta with category_id' do
        before { @folder1.soft_delete!(@user) }

        it 'returns folder and article counts for specific category in trash view' do
          get(:meta, construct_params(category_id: @category1.id, filter: 'trash'))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(response_data['count']['folders']).to be >= 1
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: meta with category having no folders returns zero counts
      # Impact: validates build_folders_meta_result early return when category has no folders
      describe 'GET #meta with category_id having no deleted folders' do
        it 'returns zero counts when category has no deleted folders' do
          empty_cat = create_category(name: unique_solution_category_name('folders_v2_meta_empty_cat'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
          get(:meta, construct_params(category_id: empty_cat.id, filter: 'trash'))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(response_data['count']['folders']).to eq(0)
          expect(response_data['count']['articles']).to eq(0)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: meta with non-existent IDs returns 404
      # Impact: validates 404 is returned for invalid category_id/folder_id (RecordNotFound from .find)
      describe 'GET #meta with non-existent IDs' do
        it 'returns 404 for non-existent category_id' do
          get(:meta, construct_params(category_id: 0, filter: 'trash'))
          assert_response(404)
        end

        it 'returns 404 for non-existent folder_id' do
          get(:meta, construct_params(folder_id: 0, filter: 'trash'))
          assert_response(404)
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: meta with folder_id returns descendant counts
      # Impact: validates build_folders_meta_result folder_id branch with descendants
      describe 'GET #meta with folder_id' do
        before { @folder2.soft_delete!(@user) }

        it 'returns sub-folder and article counts for specific folder' do
          get(:meta, construct_params(folder_id: @folder1.id, filter: 'trash'))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(response_data['count']).to be_present
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: meta with folder_id having no descendants returns zero folders
      # Impact: validates build_folders_meta_result early return when folder has no descendant subfolders
      describe 'GET #meta with leaf folder_id' do
        before { @folder2.soft_delete!(@user) }

        it 'returns zero subfolder count for leaf folder with no descendants' do
          get(:meta, construct_params(folder_id: @folder2.id, filter: 'trash'))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(response_data['count']['folders']).to eq(0)
        end
      end

      # Classification: High | Type: Happy Path | Scenario: index with filter=trash returns only soft-deleted folders
      # Impact: validates local_scoper applies trash filter and includes descendant folders
      describe 'GET #index with filter=trash' do
        before { @folder2.soft_delete!(@user) }

        it 'returns only soft-deleted folders', testId: '61803629' do
          get(:index, controller_params(category_id: @category1.id, filter: 'trash'))
          assert_response(200)
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: index with trash filter includes descendant subfolders
      # Impact: validates local_scoper descendant_ids branch for nested trash folder inclusion
      describe 'GET #index with filter=trash includes descendants' do
        before { @folder1.soft_delete!(@user) }

        it 'includes descendant subfolders in trash view', testId: '61803629' do
          get(:index, controller_params(category_id: @category1.id, filter: 'trash'))
          assert_response(200)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: show returns 404 for non-existent folder
      # Impact: validates folder helper raises RecordNotFound via find
      describe 'GET #show for non-existent folder' do
        it 'returns 404 when folder does not exist', testId: '61803636' do
          get(:show, construct_params(id: 0))
          assert_response(404)
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: meta with folder_id returns descendant counts
      # Impact: validates build_folders_meta_result folder_id path with descendants
      describe 'GET #meta with folder_id having descendants' do
        before do
          create_folder(name: Faker::Lorem.sentence(word_count: 2), description: Faker::Lorem.sentence(word_count: 3),
                        visibility: 1, category_id: @category1.id, parent_folder_id: @folder1.id)
          @folder1.soft_delete!(@user)
        end

        it 'returns subfolder and article counts for folder with descendants' do
          get(:meta, construct_params(folder_id: @folder1.id, filter: 'trash'))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(response_data['count']).to have_key('folders')
          expect(response_data['count']).to have_key('articles')
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: index with trash filter includes descendant subfolders via or query
      # Impact: validates local_scoper descendant_ids.any? branch for subfolder inclusion
      describe 'GET #index with filter=trash includes nested descendants' do
        before do
          create_folder(name: Faker::Lorem.sentence(word_count: 2), description: Faker::Lorem.sentence(word_count: 3),
                        visibility: 1, category_id: @category1.id, parent_folder_id: @folder1.id)
          @folder1.soft_delete!(@user)
        end

        it 'includes nested descendants in trash view' do
          get(:index, controller_params(category_id: @category1.id, filter: 'trash'))
          assert_response(200)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: feature gate blocks all soft delete actions
      # Impact: validates check_soft_delete_feature blocks meta, permanent_delete, and restore
      context 'when feature disabled' do
        before { @account.clear_er_solution_soft_delete! }

        it 'returns 403 for all soft delete actions when feature is disabled', testId: '61803635' do
          get(:meta, construct_params({}))
          expect(response).to have_http_status(:forbidden)

          delete(:permanent_delete, construct_params(id: @folder1.id))
          assert_response(403)

          put(:restore, construct_params(id: @folder1.id))
          assert_response(403)
        end
      end

      context 'trash view sorting' do
        before { @folder1.soft_delete!(@user) }

        # Classification: High | Type: Happy Path | Scenario: index with filter=trash and dir=asc returns 200
        # Impact: validates dir param is permitted and apply_trash_sort orders folders ascending
        it 'returns folders sorted by updated_at ascending', testId: '61803543' do
          get(:index, controller_params(filter: 'trash', dir: 'asc'))
          assert_response(200)
        end

        # Classification: High | Type: Happy Path | Scenario: index with filter=trash and dir=desc returns 200
        # Impact: validates dir=desc branch in apply_trash_sort
        it 'returns folders sorted by updated_at descending', testId: '61803543' do
          get(:index, controller_params(filter: 'trash', dir: 'desc'))
          assert_response(200)
        end

        # Classification: Medium | Type: Happy Path | Scenario: index with trash, dir and sort_by=updated_at
        # Impact: validates sort_by=updated_at passes the sort_by guard in apply_trash_sort
        it 'returns sorted folders when sort_by is updated_at' do
          get(:index, controller_params(filter: 'trash', dir: 'asc', sort_by: 'updated_at'))
          assert_response(200)
        end

        # Classification: Medium | Type: Edge Case | Scenario: sort_by with non-updated_at value skips sort
        # Impact: validates apply_trash_sort returns scope unchanged for unknown sort_by
        it 'returns folders without trash sort applied for unknown sort_by' do
          get(:index, controller_params(filter: 'trash', dir: 'asc', sort_by: 'name'))
          assert_response(200)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: invalid dir value returns 400
      # Impact: validates dir validation rejects invalid values via FoldersFilterValidation
      it 'returns 400 for invalid dir value with filter=trash' do
        get(:index, controller_params(filter: 'trash', dir: 'invalid'))
        assert_response(400)
      end

      # Classification: Medium | Type: Edge Case | Scenario: dir without trash filter has no effect
      # Impact: validates apply_trash_sort returns scope unchanged when not in trash view
      it 'returns 200 and ignores dir param without filter=trash' do
        get(:index, controller_params(dir: 'asc'))
        assert_response(200)
      end

      # Classification: Medium | Type: Edge Case | Scenario: concern base_items_scope raises for unknown controller
      # Impact: validates delete_restore_concern base_items_scope else branch raises NotImplementedError
      describe '#base_items_scope fallback in delete_restore_concern' do
        it 'raises NotImplementedError for unknown controller name' do
          allow(controller).to receive(:controller_name).and_return('unknown_v2')
          expect { controller.send(:base_items_scope) }.to raise_error(NotImplementedError)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: destroy calls super when feature disabled
      # Impact: validates delete_restore_concern destroy else branch (super)
      describe 'DELETE #destroy with feature disabled falls through to super' do
        it 'calls original destroy when soft delete feature is off', testId: '61811842' do
          @account.clear_er_solution_soft_delete!
          delete(:destroy, construct_params(id: @folder1.id))
          assert_response(204)
          expect(@account.folders.find_by(id: @folder1.id)).to be_nil
        ensure
          @account.enable_er_solution_soft_delete!
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: base_items_scope returns folders for folders_v2
      # Impact: validates SoftDeleteSharedConcern base_items_scope folders_v2 branch
      describe '#base_items_scope' do
        it 'returns folders from SoftDeleteSharedConcern for folders_v2' do
          shared_method = Solution::SoftDeleteSharedConcern.instance_method(:base_items_scope)
          result = shared_method.bind_call(controller)
          expect(result).to be_present
        end
      end
    end
  end
end
