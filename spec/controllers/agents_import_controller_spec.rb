require 'spec_helper'

describe AgentsImportController do
  include GroupHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ContactFieldsHelper
  include ControllerTestHelper
  include ClientHelper

  setup :activate_authlogic
  let(:group_mapping) { Hash[@account.groups_from_cache.map{ |group| [group.id,group.name]}].transform_values! {|group_name| group_name.strip.downcase } }
  let(:admin_role) { @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN) }
  let(:agent_with_admin_role) do
    admin_role = @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN)
    ws_info = {
        role: admin_role.id,
        workspace_info: [
            { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, roles: [{role_id: admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}] }
        ]
    }
    add_test_esm_agent(@account, ws_info)
  end
  let(:account_admin_role) { @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN) }
  let(:agent_with_account_admin_role) do
    admin_role = @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN)
    ws_info = {
        role: admin_role.id,
        workspace_info: [
            { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, roles: [{role_id: account_admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}] }
        ]
    }
    add_test_esm_agent(@account, ws_info)
  end

  HEADER_MAP = {
    'Roles and Scope': 'roles'
  }

  before_all do
    @account.remove_freshid_key
  end

  context "Validate import page and file" do
    before do
      @account.reload
      @account.remove_freshid_key
      log_in(agent_with_account_admin_role)
    end

    it "should render any import running status" do
      get :csv, format: 'json'
      status_json = JSON.parse(response.body)
      expect(response).to be_successful
      expect(status_json['is_import_running']).to be_eql(false)
      end

    it "should render any import running status with hr_data_management enabled and render custom fields for assumed user" do
      allow_any_instance_of(Import::Users::Agent).to receive(:is_assumed_user?).and_return(true)
      allow_any_instance_of(Import::Users::Agent).to receive(:original_user_obj).and_return(agent_with_account_admin_role)
      allow_any_instance_of(Import::Users::Agent).to receive(:set_current_user).and_return(User.current)
      get :csv, format: 'json'
      status_json = JSON.parse(response.body)
      expect(response).to be_successful
      expect(status_json['is_import_running']).to be_eql(false)
      import_instance = Import::Users::Agent.new({
        account_id: @account.id,
        email: agent_with_account_admin_role.email,
        type: 'agent',
        agents: {
          file_name: "test",
          file_location: "/tmp/import/files/test",
          fields: SpecConstants::AGENT_IMPORT
        }
      })
      custom_fields = import_instance.instance_variable_get(:@custom_fields)
      expect(custom_fields.count).to be_eql(agent_with_account_admin_role.viewable_custom_contact_fields.count)
    end

    it "should render any import running status with hr_data_management enabled and render custom fields for assumed user" do
      allow_any_instance_of(Import::Users::Agent).to receive(:is_assumed_user?).and_return(false)
      get :csv, format: 'json'
      status_json = JSON.parse(response.body)
      expect(response).to be_successful
      expect(status_json['is_import_running']).to be_eql(false)
      import_instance = Import::Users::Agent.new({
        account_id: @account.id,
        email: agent_with_account_admin_role.email,
        type: 'agent',
        agents: {
          file_name: "test",
          file_location: "/tmp/import/files/test",
          fields: SpecConstants::AGENT_IMPORT
        }
      })
      custom_fields = import_instance.instance_variable_get(:@custom_fields)
      expect(custom_fields.count).to be_eql(User.current.viewable_custom_contact_fields.count)
    end

    it "should accept file and display fields for mapping" do
      file = Rack::Test::UploadedFile.new('spec/fixtures/files/agents_import/agent.csv', 'csv')
      class << file
        attr_reader :tempfile
        end
      post :map_fields, params: { file: file }
      expect(response).to render_template(partial: 'agents_import/_map_fields')
      expect(assigns["rows"].count).to be_eql(2)
      expect(assigns["fields"]).to_not be_nil
      expect(assigns["headers"]).to_not be_nil
      agent_import_allowed_fields(@account).each { |key, value| expect(response.body).to match("#{I18n.t(value)}") }
    end

    it "should accept file and display fields for mapping" do
      allow_any_instance_of(Import::Users::AgentUtil).to receive(:is_assumed_user?).and_return(true)
      allow_any_instance_of(Import::Users::AgentUtil).to receive(:original_user_obj).and_return(agent_with_account_admin_role)
      file = Rack::Test::UploadedFile.new('spec/fixtures/files/agents_import/agent.csv', 'csv')
      class << file
        attr_reader :tempfile
      end
      post :map_fields, params: { file: file }
      expect(response).to render_template(partial: 'agents_import/_map_fields')
      expect(assigns["rows"].count).to be_eql(2)
      expect(assigns["fields"]).to_not be_nil
      expect(assigns["headers"]).to_not be_nil
      agent_import_allowed_fields(@account).each { |_key, value| expect(response.body).to match("#{I18n.t(value)}") }
    end

    it 'should accept file and display fields for mapping assume identity is false' do
      allow_any_instance_of(Import::Users::AgentUtil).to receive(:is_assumed_user?).and_return(false)
      allow_any_instance_of(ImportCsvUtil).to receive(:is_assumed_user?).and_return(false)
      Workspace.primary_workspace.make_current
      test_role = Account.current.roles.find_by(name: 'Account Admin')
      ws_info = {
        workspace_info: [
          { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_agent(@account, ws_info)
      agent.make_current
      log_in(agent)
      file = Rack::Test::UploadedFile.new('spec/fixtures/files/agents_import/agent.csv', 'csv')
      class << file
        attr_reader :tempfile
      end
      post :map_fields, params: { file: file }
      assert_response(302)
    end

    it 'should accept file and display fields for mapping' do
      file = Rack::Test::UploadedFile.new('spec/fixtures/files/agents_import/agent.csv', 'csv')
      class << file
        attr_reader :tempfile
      end
      post :map_fields, params: { file: file }
      expect(response).to render_template(partial: 'agents_import/_map_fields')
      expect(assigns['rows'].count).to be_eql(2)
      expect(assigns['fields']).to_not be_nil
      expect(assigns['headers']).to_not be_nil
      agent_import_allowed_fields(@account).each { |_key, value| expect(response.body).to match("#{I18n.t(value)}") }
    end

    it "should accept only csv file format" do
      file = Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png', 'image/png')
      class << file
        attr_reader :tempfile
        end
      post :map_fields, params: { file: file }
      expect(flash[:error]).to match("#{I18n.t(:'flash.customers_import.wrong_format')}")
      expect(response).to redirect_to "/agents"
    end

    it "should redirect to agents page when fields aren't mapped" do
      file = Rack::Test::UploadedFile.new('spec/fixtures/files/agents_import/agent_modified_freshid_update.csv', 'csv')
      class << file
        attr_reader :tempfile
      end
      post :map_fields, params: { file: file }
      allow(controller).to receive(:fields_mapped?).and_return(false)
      post :import_data, params: { fields: SpecConstants::AGENT_IMPORT }
      expect(response).to redirect_to "/agents"
    end

    it "should redirect to agents page when file is blank" do
      post :map_fields, params: { file: nil }
      expect(flash[:error]).to match("#{I18n.t(:'flash.customers_import.no_file')}")
      expect(response).to redirect_to "/agents"
    end

    it "should redirect to agents page when fields are blank" do
      file = Rack::Test::UploadedFile.new('spec/fixtures/files/agents_import/agent_modified_freshid_update.csv', 'csv')
      class << file
        attr_reader :tempfile
      end
      post :map_fields, params: { file: file }
      post :import_data, params: {}
      expect(flash[:error]).to match("#{I18n.t(:'flash.customers_import.failure')}")
      expect(response).to redirect_to "/agents"
    end

  end

  context "Import create and update user by Account admin" do
    before do
      @account.reload
      @account.remove_freshid_key
      log_in(agent_with_account_admin_role)
    end
    # value of dropdown field should only be the choices present for that particular field.
    # If we encounter an already existing agent email during import, then the other details of the agent will be updated.
    # email should be in correct format. Ex: sample@freshdesk.com respectively
    # checkbox accepts 'true' or 'false'. Any other value encountered during the import will be considered as error.

    # rubocop:disable Rails/DynamicFindBy
    it "should update the imported contacts from agents import" do
      @account.reload
      @account.add_feature(:agent_assignability)
      @account.reset_feature_from_cache_variable
      allow_any_instance_of(User).to receive(:blank?).and_return(false)
      allow_any_instance_of(User).to receive(:present?).and_return(false)
      file = Rack::Test::UploadedFile.new('spec/fixtures/files/agents_import/agent_update_accadmin.csv', 'csv')
      class << file
        attr_reader :tempfile
      end
      post :map_fields, params: { file: file }

      Sidekiq::Testing.inline! do
        post :import_data, params: { fields: SpecConstants::AGENT_IMPORT }
      end

      @account.reload
      user = @account.users.find_by(email: 'agim9@yopmail.com')
      agent = user.agent
      expect(user).to_not be_nil
      expect(agent).to_not be_nil
      expect(user.first_name).to eql("OAK")
      @account.reload
      @account.remove_feature(:agent_assignability)
      @account.reset_feature_from_cache_variable
    end
    # rubocop:enable Rails/DynamicFindBy

    it "should not be able to Import more Agents once Agent limit is reached in subscription" do
      @account.subscription.update_column(:state, "active")
      @account.subscription.update_column(:agent_limit, @account.full_time_agents.count)

      file = Rack::Test::UploadedFile.new('spec/fixtures/files/agents_import/agent_no_create_agent_limit.csv', 'csv')
      class << file
        attr_reader :tempfile
      end
      post :map_fields, params: { file: file }

      Sidekiq::Testing.inline! do
        post :import_data, params: { fields: SpecConstants::AGENT_IMPORT }
      end

      @account.reload
      created_user = @account.users.find_by(email: 'agimlimit9@yopmail.com')
      expect(created_user).to be_nil
      @account.subscription.update_column(:state, "trial")
      @account.subscription.update_column(:agent_limit, nil)
    end

    it "should throw validation error if freshid v2 validation fails" do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      file = Rack::Test::UploadedFile.new('spec/fixtures/files/agents_import/agent_validate_freshid_fields.csv', 'csv')
      class << file
        attr_reader :tempfile
      end
      post :map_fields, params: { file: file }
      Sidekiq::Testing.inline! do
        post :import_data, params: { fields: SpecConstants::AGENT_IMPORT_NEW }
      end
      @account.reload
      @account.users.find_by(email: 'testimportfid1@freshtestmail.com').should be_nil
      @account.users.find_by(email: 'testimportfid2@freshtestmail.com').should be_nil
    end

    it "should throw validation error if already taken alias given as primary or secondary email" do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
      allow(Freshid::V2::Models::User).to receive(:find_by_alias).and_return(Freshid::V2::Models::User.new({ email: Faker::Internet.email }))
      file = Rack::Test::UploadedFile.new('spec/fixtures/files/agents_import/agent_validate_freshid_fields.csv', 'csv')
      class << file
        attr_reader :tempfile
      end
      post :map_fields, params: { file: file }
      Sidekiq::Testing.inline! do
        post :import_data, params: { fields: SpecConstants::AGENT_IMPORT_NEW }
      end
      @account.reload
      @account.users.find_by(email: 'testimportfid3@freshtestmail.com').should be_nil
    end
  end

  context "Import create and update user by non Account admin" do
    before do
      @account.reload
      @account.remove_freshid_key
      agent = agent_with_admin_role
      log_in(agent)
    end

    it "should not be able to Import more Agents once Agent limit is reached in subscription - import by non account admin" do
      @account.subscription.update_column(:state, "active")
      @account.subscription.update_column(:agent_limit, @account.full_time_agents.count)
      file = Rack::Test::UploadedFile.new('spec/fixtures/files/agents_import/agent_no_create_agent_limit.csv', 'csv')
      class << file
        attr_reader :tempfile
      end
      post :map_fields, params: { file: file }
      Sidekiq::Testing.inline! do
        post :import_data, params: { fields: SpecConstants::AGENT_IMPORT }
      end
      @account.reload
      created_user = @account.users.find_by(email: 'agimlimit9@yopmail.com')
      expect(created_user).to be_nil
      login_admin
      @account.subscription.update_column(:state, "trial")
      @account.subscription.update_column(:agent_limit, nil)
    end
  end

   context "with access control" do
    before do
      @account.reload
      @account.remove_freshid_key
      stub_access_control
      agent = agent_with_admin_role
      allow_any_instance_of(Group).to receive(:restricted_group_admin_notification).and_return(true)
      @account.add_feature(:agent_assignability)
      log_in(agent)
    end

    context 'when MSP account', account_mode: :msp do
      it 'should not create user when trying to assign data role in non global workspace' do
        begin
          user_email = Faker::Internet.email
          headers = ['First Name', 'Occasional', 'Email', 'License Type', 'Roles and Scope', 'Member of', 'Observer of', 'Workspaces']
          user_data = [Faker::Lorem.word, false, user_email, 'it', [{role_name: "IT Agent", assignment_scope: "entire_helpdesk"}].to_json, "", "", Workspace.primary_workspace.name]
          file_path, field_mapping = construct_workspace_payload(nil, headers, user_data)
          Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
          @account.reload
          expect(@account.users.find_by(email: user_email)).to be_nil
        ensure
          File.delete(file_path) if file_path && File.exist?(file_path)
        end
      end

      it 'should not create user when trying to agent role with assigned_items scope' do
        begin
          user_email = Faker::Internet.email
          headers = ['First Name', 'Occasional', 'Email', 'License Type', 'Roles and Scope', 'Member of', 'Observer of']
          user_data = [Faker::Lorem.word, false, user_email, 'it', [{role_name: "Account Admin", assignment_scope: "assigned_items"}].to_json, "", ""]
          file_path, field_mapping = construct_workspace_payload(nil, headers, user_data)
          Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
          @account.reload
          expect(@account.users.find_by(email: user_email)).to be_nil
        ensure
          File.delete(file_path) if file_path && File.exist?(file_path)
        end
      end

      context 'when msp_client_acl is enabled', :sidekiq_testing_inline do
        let(:user_email) { Faker::Internet.email }
        let(:first_name) { Faker::Name.first_name }
        let(:last_name) { Faker::Name.last_name }
        let(:client1) { create_client(@account) }
        let(:client2) { create_client(@account) }
        let(:it_agent_role) { @account.roles.find_by(name: Itil::RolesConstants::IT_AGENT_ROLE_NAME) }
        let(:roles_data) { [{role_name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, assignment_scope: 'entire_helpdesk', workspace_name: client1.name}, {role_name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, assignment_scope: 'assigned_items', workspace_name: client1.name}] }
        let(:roles_data_admin) { [{ role_name: 'Admin', assignment_scope: 'entire_helpdesk', workspace_name: client1.name }] }
        let(:headers) { ['First Name', 'Last Name', 'Occasional', 'Email', 'License Type', 'Roles and Scope'] }
        let(:user_data) { [first_name, last_name, false, user_email, 'it', roles_data.to_json] }
        let(:user_data_admin) { [first_name, last_name, false, user_email, 'it', roles_data_admin.to_json] }
        let(:file_path) { Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv") }
        let(:file) { upload_file(file_path) }

        before(:each) do
          allow_any_instance_of(WorkspacePrivilege).to receive(:send_agent_addition_or_removal_email).and_return(true)
          @account.enable_msp_client_acl!
        end

        after(:each) do
          @account.clear_msp_client_acl!
        end

        it 'should not create user with duplicate role and client combination with different scopes' do
          begin
            CSV.open(file_path, 'w') do |row|
              row << headers
              row << user_data
            end
            post :map_fields, params: { file: file }
            field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
              trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
              hash[trans_key] = index.to_s
            end
            post :import_data, params: { fields: field_mapping }
            @account.reload
            expect(@account.users.find_by(email: user_email)).to be_nil
          ensure
            File.delete(file_path) if file_path && File.exist?(file_path)
          end
        end

        it 'should not allow admin role to be assigned to specific client' do
          begin
            CSV.open(file_path, 'w') do |row|
              row << headers
              row << user_data_admin
            end
            post :map_fields, params: { file: file }
            field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
              trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
              hash[trans_key] = index.to_s
            end
            post :import_data, params: { fields: field_mapping }
            @account.reload
            expect(@account.users.find_by(email: user_email)).to be_nil
          ensure
            File.delete(file_path) if file_path && File.exist?(file_path)
          end
        end

        context 'when a role is added to all clients' do
          let(:roles_data) { [{role_name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, assignment_scope: 'entire_helpdesk', workspace_name: 'global'}] }

          it 'should create user with role added to all clients' do
            begin
              CSV.open(file_path, 'w') do |row|
                row << headers
                row << user_data
              end
              post :map_fields, params: { file: file }
              field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
                trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
                hash[trans_key] = index.to_s
              end
              post :import_data, params: { fields: field_mapping }
              @account.reload
              user = @account.users.find_by(email: user_email)
              expect(user).to_not be_nil
              expect(user.user_roles.map(&:role_id)).to match_array([it_agent_role.id])
            ensure
              File.delete(file_path) if file_path && File.exist?(file_path)
            end
          end
        end

        context 'when same role is assigned to different clients' do
          let(:roles_data) { [{role_name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, assignment_scope: 'entire_helpdesk', workspace_name: client1.name}, {role_name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, assignment_scope: 'entire_helpdesk', workspace_name: client2.name}] }

          it 'should create user with role added to all clients' do
            begin
              CSV.open(file_path, 'w') do |row|
                row << headers
                row << user_data
              end
              post :map_fields, params: { file: file }
              field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
                trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
                hash[trans_key] = index.to_s
              end
              post :import_data, params: { fields: field_mapping }
              @account.reload
              user = @account.users.find_by(email: user_email)
              expect(user).to_not be_nil
              expect(user.user_roles.map(&:role_id)).to match_array([it_agent_role.id, it_agent_role.id])
            ensure
              File.delete(file_path) if file_path && File.exist?(file_path)
            end
          end

          context 'when same role is assigned to different clients with different scopes' do
            let(:roles_data) { [{role_name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, assignment_scope: 'entire_helpdesk', workspace_name: client1.name}, {role_name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, assignment_scope: 'assigned_items', workspace_name: client2.name}] }

            it 'should not create user' do
              begin
                CSV.open(file_path, 'w') do |row|
                  row << headers
                  row << user_data
                end
                post :map_fields, params: { file: file }
                field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
                  trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
                  hash[trans_key] = index.to_s
                end
                post :import_data, params: { fields: field_mapping }
                @account.reload
                expect(@account.users.find_by(email: user_email)).to be_nil
              ensure
                File.delete(file_path) if file_path && File.exist?(file_path)
              end
            end
          end
        end
      end
    end

    it 'should throw error when trying to remove only leader of a restricted group' do
      begin
        test_agent = add_test_agent(@account, { user_roles_attributes: [{role_id: admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}] })
        agent_list = [test_agent.id]
        test_group, first_name = create_group(@account), Faker::Lorem.word
        member_res_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: agent_list, leader_list: agent_list)
        file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
        headers = ['First Name', 'Occasional', 'Email', 'Roles and Scope', 'Member of', 'Observer of']
        [['nil', ''], [test_group.name, ''], ['', ''], [nil, nil]].each do |input|
          user_data = [first_name, test_agent.occasional_agent?, test_agent.email, [{role_name: "Admin", assignment_scope: "entire_helpdesk"}].to_json, *input]
          CSV.open(file_path, 'w') do |row|
            row << headers
            row << user_data
          end
          file = upload_file(file_path)
          post :map_fields, params: { file: file }
          field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
            trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
            hash[trans_key] = index.to_s
          end
          Sidekiq::Testing.inline! do
              post :import_data, params: { fields: field_mapping }
          end
          @account.reload
          test_agent.reload
          expect(test_agent.groups.map(&:name)).to match_array([member_res_group.name])
          expect(test_agent.first_name).to_not eql(first_name)
        end
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end

    it 'should not convert a pending member/member_leader to observer' do
    end

    it 'should not convert a pending observer/observer_leader to member' do
    end

  end

  context 'custom fields' do

  end

  context 'ESM enabled import cases' do
    before(:each) do
      admin_role = @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN)
      ws_info = {
          role: admin_role.id,
          workspace_info: [
              { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, roles: [{role_id: admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}] }
          ]
      }
      @esm_agent = add_test_esm_agent(@account, ws_info)
      login_as(@esm_agent)
      Workspace.primary_workspace.clear_workspace_groups_from_cache
    end

    it 'should validate specified groups' do
      begin
        sd_agent = Role.find_by(name: "IT Agent")
        primary_workspace_id = Workspace.primary_workspace_display_id
        test_group1 = create_group(@account, {workspace_id: primary_workspace_id})
        test_group2 = create_group(@account, {workspace_id: primary_workspace_id})
        group_names = "#{test_group1.name},#{test_group2.name}"

        ws_info = {
            workspace_info: [
                { workspace_id: primary_workspace_id, roles: [{role_id: sd_agent.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}] }
            ]
        }
        test_user = add_test_esm_agent(@account, ws_info)

        file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
        headers = ['First Name', 'Occasional', 'Email', 'Roles and Scope', 'Member of', 'Observer of', 'Workspaces']
        user_data = [Faker::Lorem.word, false, test_user.email, [{role_name: "IT Supervisor", assignment_scope: "specified_groups", groups: group_names, workspace_name: Workspace.primary_workspace.name}].to_json, group_names, "", Workspace.primary_workspace.name]
        CSV.open(file_path, 'w') do |row|
          row << headers
          row << user_data
        end
        file = upload_file(file_path)
        post :map_fields, params: { file: file }
        field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
          trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
          hash[trans_key] = index.to_s
        end
        Sidekiq::Testing.inline! do
          post :import_data, params: { fields: field_mapping }
        end
        @account.reload
        test_user.reload
        expect(test_user.user_roles_with_scope(primary_workspace_id).size).to be(1)
        expect(test_user.user_roles_with_scope(primary_workspace_id).first[:role_name]).to eql('IT Supervisor')
        expect(test_user.user_roles_with_scope(primary_workspace_id).first[:group_id].size).to be(2)
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end

    it 'should not map to groups in the workspace the agent is not part of' do
      begin
        sd_agent = Role.find_by(name: "IT Agent")
        primary_workspace_id = Workspace.primary_workspace_display_id
        ws_info = {
          workspace_info: [
              { workspace_id: primary_workspace_id, roles: [{role_id: sd_agent.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}] }
          ]
        }
        test_user = add_test_esm_agent(@account, ws_info)
        secondary_ws = create_workspaces({primary: false})
        test_group = create_group_with_agents(@account, { workspace_id: secondary_ws.display_id })
        file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
        headers = ['First Name', 'Occasional', 'Email', 'Roles and Scope', 'Member of', 'Observer of']
        user_data = [Faker::Lorem.word, false, test_user.email, [{role_name: "IT Supervisor", assignment_scope: "entire_helpdesk"}].to_json, test_group.name, ""]
        CSV.open(file_path, 'w') do |row|
          row << headers
          row << user_data
        end
        file = upload_file(file_path)
        post :map_fields, params: { file: file }
        field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
          trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
          hash[trans_key] = index.to_s
        end
        Sidekiq::Testing.inline! do
          post :import_data, params: { fields: field_mapping }
        end
        @account.reload
        test_group.reload
        expect(test_group.agents.map(&:email)).to match_array([])
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end  
  end

  context 'Business Agent Addon' do
    before do
      allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
      admin_role = @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN) || @account.roles.find_by(name: 'Account Admin')
      ws_info = {
        workspace_info: [
          { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, roles: [{role_id: admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}] }
        ]
      }
      @esm_agent = add_test_esm_agent(@account, ws_info)
      log_in(@esm_agent)
    end

    it 'should convert a business agent to a full time IT agent' do
      begin
        stub_business_agent_addon_spec
        allow_any_instance_of(Subscription).to receive(:agent_limit).and_return(@account.full_time_agents.count + 5)
        sd_agent = Role.find_by(name: "IT Agent")
        test_user = add_test_agent(@account, { user_roles_attributes: [{role_id: sd_agent.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}], license_type: Agent.license_types['business_agent'] })
        file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
        headers = ['First Name', 'Occasional', 'Email', 'License Type', 'Roles and Scope', 'Member of', 'Observer of']
        user_data = [Faker::Lorem.word, false, test_user.email, 'it', [{role_name: "IT Agent", assignment_scope: "entire_helpdesk"}].to_json, "", ""]
        CSV.open(file_path, 'w') do |row|
          row << headers
          row << user_data
        end
        file = upload_file(file_path)
        post :map_fields, params: { file: file }
        field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
          trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
          hash[trans_key] = index.to_s
        end
        Sidekiq::Testing.inline! do
          post :import_data, params: { fields: field_mapping }
        end
        @account.reload
        test_user.reload
        expect(test_user.business_agent?).to be(false)
        expect(test_user.it_agent?).to be(true)
        expect(test_user.occasional_agent?).to be(false)
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end

    it 'should convert a business agent to a occasional IT agent even when IT agent licenses are not available' do
      begin
        stub_business_agent_addon_spec
        allow_any_instance_of(Subscription).to receive(:agent_limit).and_return(@account.full_time_agents.count)
        sd_agent = Role.find_by(name: "IT Agent")
        test_user = add_test_agent(@account, { user_roles_attributes: [{role_id: sd_agent.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}], license_type: Agent.license_types['business_agent'] })
        file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
        headers = ['First Name', 'Occasional', 'Email', 'License Type', 'Roles and Scope', 'Member of', 'Observer of']
        user_data = [Faker::Lorem.word, true, test_user.email, 'it', [{role_name: "IT Agent", assignment_scope: "entire_helpdesk"}].to_json, "", ""]
        CSV.open(file_path, 'w') do |row|
          row << headers
          row << user_data
        end
        file = upload_file(file_path)
        post :map_fields, params: { file: file }
        field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
          trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
          hash[trans_key] = index.to_s
        end
        Sidekiq::Testing.inline! do
          post :import_data, params: { fields: field_mapping }
        end
        @account.reload
        test_user.reload
        expect(test_user.business_agent?).to be(false)
        expect(test_user.it_agent?).to be(true)
        expect(test_user.occasional_agent?).to be(true)
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end

    it 'should not convert a business agent to IT agent when IT agent licenses are not available' do
      begin
        stub_business_agent_addon_spec
        allow_any_instance_of(Subscription).to receive(:agent_limit).and_return(@account.full_time_agents.count)
        sd_agent = Role.find_by(name: "IT Agent")
        test_user = add_test_agent(@account, { user_roles_attributes: [{role_id: sd_agent.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}], license_type: Agent.license_types['business_agent'] })
        file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
        headers = ['First Name', 'Occasional', 'Email', 'License Type', 'Roles and Scope', 'Member of', 'Observer of']
        user_data = [Faker::Lorem.word, false, test_user.email, 'it', [{role_name: "IT Agent", assignment_scope: "entire_helpdesk"}].to_json, "", ""]
        CSV.open(file_path, 'w') do |row|
          row << headers
          row << user_data
        end
        file = upload_file(file_path)
        post :map_fields, params: { file: file }
        field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
          trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
          hash[trans_key] = index.to_s
        end
        Sidekiq::Testing.inline! do
          post :import_data, params: { fields: field_mapping }
        end
        @account.reload
        test_user.reload
        expect(test_user.business_agent?).to be(true)
        expect(test_user.it_agent?).to be(false)
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end

    it 'should not convert IT agent from occasional to full-time when IT agent licenses are not available' do
      begin
        stub_business_agent_addon_spec
        allow_any_instance_of(Subscription).to receive(:agent_limit).and_return(@account.full_time_agents.count)
        sd_agent = Role.find_by(name: "IT Agent")
        test_user = add_test_agent(@account, { user_roles_attributes: [{role_id: sd_agent.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}], license_type: Agent.license_types['it'], occasional: true })
        file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
        headers = ['First Name', 'Occasional', 'Email', 'License Type', 'Roles and Scope', 'Member of', 'Observer of']
        user_data = [Faker::Lorem.word, false, test_user.email, 'it', [{role_name: "IT Agent", assignment_scope: "entire_helpdesk"}].to_json, "", ""]
        CSV.open(file_path, 'w') do |row|
          row << headers
          row << user_data
        end
        file = upload_file(file_path)
        post :map_fields, params: { file: file }
        field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
          trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
          hash[trans_key] = index.to_s
        end
        Sidekiq::Testing.inline! do
          post :import_data, params: { fields: field_mapping }
        end
        @account.reload
        test_user.reload
        expect(test_user.it_agent?).to be(true)
        expect(test_user.occasional_agent?).to be(true)
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end

    it 'should create business agents when IT agent licenses are not available' do
      begin
        stub_business_agent_addon_spec
        allow(controller).to receive(:current_user).and_return(@esm_agent)
        allow_any_instance_of(Subscription).to receive(:agent_limit).and_return(@account.full_time_agents.count)
        user_email = Faker::Internet.email
        file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
        headers = ['First Name', 'Occasional', 'Email', 'License Type', 'Roles and Scope', 'Member of', 'Observer of']
        user_data = [Faker::Lorem.word, false, user_email, 'business', [{role_name: "IT Agent", assignment_scope: "entire_helpdesk"}].to_json, "", ""]
        CSV.open(file_path, 'w') do |row|
          row << headers
          row << user_data
        end
        file = upload_file(file_path)
        post :map_fields, params: { file: file }
        field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
          trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
          hash[trans_key] = index.to_s
        end
        Sidekiq::Testing.inline! do
          post :import_data, params: { fields: field_mapping }
        end
        @account.reload
        created_user = @account.users.find_by(email: user_email)
        expect(created_user).not_to be_nil
        expect(created_user.business_agent?).to be(true)
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end

    it 'should convert a reqester to business agent' do
      begin
        stub_business_agent_addon_spec
        test_user = create_dummy_customer
        file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
        headers = ['First Name', 'Occasional', 'Email', 'License Type', 'Roles and Scope', 'Member of', 'Observer of']
        user_data = [Faker::Lorem.word, false, test_user.email, 'business', [{role_name: "IT Agent", assignment_scope: "entire_helpdesk"}].to_json, "", ""]
        CSV.open(file_path, 'w') do |row|
          row << headers
          row << user_data
        end
        file = upload_file(file_path)
        post :map_fields, params: { file: file }
        field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
          trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
          hash[trans_key] = index.to_s
        end
        Sidekiq::Testing.inline! do
          post :import_data, params: { fields: field_mapping }
        end
        test_user.reload
        expect(test_user).not_to be_nil
        expect(test_user.business_agent?).to be(true)
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end

    it 'should not convert a reqester to business agent if not licenses are available' do
    end

    it 'should create an agent as business agent' do
      begin
        stub_business_agent_addon_spec
        allow(controller).to receive(:current_user).and_return(@esm_agent)
        user_email = Faker::Internet.email
        file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
        headers = ['First Name', 'Occasional', 'Email', 'License Type', 'Roles and Scope', 'Member of', 'Observer of']
        user_data = [Faker::Lorem.word, false, user_email, 'business', [{role_name: "IT Agent", assignment_scope: "entire_helpdesk"}].to_json, "", ""]
        CSV.open(file_path, 'w') do |row|
          row << headers
          row << user_data
        end
        file = upload_file(file_path)
        post :map_fields, params: { file: file }
        field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
          trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
          hash[trans_key] = index.to_s
        end
        Sidekiq::Testing.inline! do
          post :import_data, params: { fields: field_mapping }
        end
        @account.reload
        created_user = @account.users.find_by(email: user_email)
        expect(created_user).not_to be_nil
        expect(created_user.business_agent?).to be(true)
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end

    it 'should update business agent even without business agent license' do
      begin
        stub_business_agent_addon_spec(true)
        sd_agent = Role.find_by(name: "IT Agent")
        test_user = add_test_agent(@account, { user_roles_attributes: [{role_id: sd_agent.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}], license_type: Agent.license_types['business_agent'] })
        file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
        headers = ['First Name', 'Occasional', 'Email', 'License Type', 'Roles and Scope', 'Member of', 'Observer of']
        user_data = [Faker::Lorem.word, false, test_user.email, 'business', [{role_name: "IT Agent", assignment_scope: "entire_helpdesk"}].to_json, "", ""]
        CSV.open(file_path, 'w') do |row|
          row << headers
          row << user_data
        end
        file = upload_file(file_path)
        post :map_fields, params: { file: file }
        field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
          trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
          hash[trans_key] = index.to_s
        end
        Sidekiq::Testing.inline! do
          post :import_data, params: { fields: field_mapping }
        end
        @account.reload
        test_user.reload
        expect(test_user.business_agent?).to be(true)
        expect(test_user.first_name).to eq(user_data[0])
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end

    it 'should not create business agents when business agents licenses are not available' do
      begin
        stub_business_agent_addon_spec(true)
        allow_any_instance_of(Subscription).to receive(:agent_limit).and_return(@account.full_time_agents.count)
        user_email = Faker::Internet.email
        file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
        headers = ['First Name', 'Occasional', 'Email', 'License Type', 'Roles and Scope', 'Member of', 'Observer of']
        user_data = [Faker::Lorem.word, false, user_email, 'business', [{role_name: "IT Agent", assignment_scope: "entire_helpdesk"}].to_json, "", ""]
        CSV.open(file_path, 'w') do |row|
          row << headers
          row << user_data
        end
        file = upload_file(file_path)
        post :map_fields, params: { file: file }
        field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
          trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
          hash[trans_key] = index.to_s
        end
        Sidekiq::Testing.inline! do
          post :import_data, params: { fields: field_mapping }
        end
        @account.reload
        created_user = @account.users.find_by(email: user_email)
        expect(created_user).to be_nil
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end

    it 'business agents cannot be occasional' do
      begin
        stub_business_agent_addon_spec
        user_email = Faker::Internet.email
        file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
        headers = ['First Name', 'Occasional', 'Email', 'License Type', 'Roles and Scope', 'Member of', 'Observer of']
        user_data = [Faker::Lorem.word, true, user_email, 'business', [{role_name: "IT Agent", assignment_scope: "entire_helpdesk"}].to_json, "", ""]
        CSV.open(file_path, 'w') do |row|
          row << headers
          row << user_data
        end
        file = upload_file(file_path)
        post :map_fields, params: { file: file }
        field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
          trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
          hash[trans_key] = index.to_s
        end
        Sidekiq::Testing.inline! do
          post :import_data, params: { fields: field_mapping }
        end
        @account.reload
        created_user = @account.users.find_by(email: user_email)
        expect(created_user).to be_nil
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end

    it 'should not update their own license type' do
      begin
        stub_business_agent_addon_spec
        sd_agent = Role.find_by(name: "IT Agent")
        it_agent = add_test_agent(@account, { user_roles_attributes: [{role_id: sd_agent.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}] })
        log_in(it_agent)
        file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
        headers = ['First Name', 'Occasional', 'Email', 'License Type', 'Roles and Scope', 'Member of', 'Observer of']
        user_data = [Faker::Lorem.word, false, it_agent.email, 'business', [{role_name: "IT Agent", assignment_scope: "entire_helpdesk"}].to_json, "", ""]
        CSV.open(file_path, 'w') do |row|
          row << headers
          row << user_data
        end
        file = upload_file(file_path)
        post :map_fields, params: { file: file }
        field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
          trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
          hash[trans_key] = index.to_s
        end
        Sidekiq::Testing.inline! do
          post :import_data, params: { fields: field_mapping }
        end
        @account.reload
        it_agent.reload
        expect(it_agent.business_agent?).to be(false)
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end

    it 'should test restricted workspace agent addition without privileges' do
      begin
        test_user = add_test_agent(@account, { user_roles_attributes: [{role_id: Role.find_by(name: "IT Agent").id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}], license_type: Agent.license_types['business_agent'] })
        workspace = @account.workspaces.create({ name: "HR #{rand(50..100)}", account_id: @account.id,
                                                 state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr], restricted: true })
        headers = ['First Name', 'Occasional', 'Email', 'License Type', 'Roles and Scope', 'Member of', 'Observer of', 'Workspaces']
        user_data = [Faker::Lorem.word, false, test_user.email, 'it', [{role_name: "IT Agent", assignment_scope: "entire_helpdesk", workspace_name: workspace.name}].to_json, "", "", workspace.name]
        file_path, field_mapping = construct_workspace_payload(workspace, headers, user_data)
        Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
        @account.reload
        test_user.reload
        expect(test_user.workspace_privileges.map(&:workspace_id).include?(workspace.display_id)).to be(false)
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end

    it 'should test restricted workspace agent addition with privileges' do
      begin
        stub_business_agent_addon_spec
        test_user = add_test_agent(@account, { user_roles_attributes: [{role_id: Role.find_by(name: "IT Agent").id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}], license_type: Agent.license_types['business_agent'] })
        workspace = @account.workspaces.create({ name: "HR #{rand(50..100)}", account_id: @account.id,
                                                 state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr], restricted: true })
        headers = ['First Name', 'Occasional', 'Email', 'License Type', 'Roles and Scope', 'Member of', 'Observer of', 'Workspaces']
        user_data = [Faker::Lorem.word, false, test_user.email, 'it', [{role_name: "IT Agent", assignment_scope: "entire_helpdesk", workspace_name: workspace.name}].to_json, "", "", workspace.name]
        file_path, field_mapping = construct_workspace_payload(workspace, headers, user_data)
        populate_test_privileges(User.current, workspace, true)
        allow_any_instance_of(User).to receive(:privileged_workspaces_cache).and_return([@account.global_workspace_from_cache.display_id, workspace.display_id])
        Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
        @account.reload
        test_user.reload
        expect(test_user.privileged_workspaces_cache.include?(workspace.display_id)).to be(true)
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end
  end

  context "validate freshid" do
    before do
      @account.reload
      log_in(agent_with_account_admin_role)
    end

  end

  context 'Business Agent esm_cloud_type' do
    before do
      allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
      admin_role = @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN) || @account.roles.find_by(name: 'Account Admin')
      ws_info = {
        workspace_info: [
          { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, roles: [{role_id: admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}] }
        ]
      }
      @esm_agent = add_test_esm_agent(@account, ws_info)
      log_in(@esm_agent)
      allow(controller).to receive(:current_user).and_return(@esm_agent)
    end

    it 'should create an agent as normal agent in esm_cloud type' do
      begin
        allow_any_instance_of(Account).to receive(:esm_cloud_type?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:agent_limit).and_return(@account.full_time_agents.count + 5)
        user_email = Faker::Internet.email
        file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
        headers = ['First Name', 'Occasional', 'Email', 'Roles and Scope', 'Member of', 'Observer of']
        user_data = [Faker::Lorem.word, false, user_email, [{role_name: "IT Agent", assignment_scope: "entire_helpdesk"}].to_json, "", ""]
        CSV.open(file_path, 'w') do |row|
          row << headers
          row << user_data
        end
        file = upload_file(file_path)
        post :map_fields, params: { file: file }
        field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
          trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
          hash[trans_key] = index.to_s
        end
        Sidekiq::Testing.inline! do
          post :import_data, params: { fields: field_mapping }
        end
        @account.reload
        created_user = @account.users.find_by(email: user_email)
        expect(created_user).not_to be_nil
        expect(created_user.business_agent?).to be(false)
      ensure
        File.delete(file_path) if file_path && File.exist?(file_path)
      end
    end
  end

  it 'should create the imported agent along with field api key enabled status' do
    begin
      allow(controller).to receive(:current_user).and_return(@agent)
      user_email = Faker::Internet.email
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
      headers = ['First Name', 'Occasional', 'Email', 'Vip User', 'API Key Enabled']
      user_data = [Faker::Lorem.word, false, user_email, true, true]
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      @account.reload
      created_user = @account.users.find_by(email: user_email)
      expect(created_user).not_to be_nil
      expect(created_user.api_key_enabled?).to be(true)
      expect(created_user.vip_user?).to be(true)
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end
  end

  it 'should not create the imported agent if field api key enabled status value is invalid' do
    begin
      allow(controller).to receive(:current_user).and_return(@agent)
      user_email = Faker::Internet.email
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
      headers = ['First Name', 'Occasional', 'Email', 'Vip User', 'API Key Enabled']
      user_data = [Faker::Lorem.word, false, user_email, true, 9999999]
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      @account.reload
      created_user = @account.users.find_by(email: user_email)
      expect(created_user).to be_nil
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end
  end

  it 'should not update deactivated agent API key during import' do
    begin
      allow(controller).to receive(:current_user).and_return(@agent)
      agent = add_agent(@account, { api_key_enabled: false })
      agent.deleted = true
      agent.save(validate: false)
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
      headers = ['First Name', 'Occasional', 'Email', 'Vip User', 'API Key Enabled']
      user_data = [agent.name, false, agent.email, true, true]
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      expect(agent.reload.api_key_enabled).to be(false)
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end
  end

  it 'should not add an agent when passing invalid department which is not part of msp client', account_mode: :msp do
    begin
      allow(controller).to receive(:current_user).and_return(@agent)
      allow_any_instance_of(Workspace).to receive(:department_ids).and_return([1])
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
      user_email = Faker::Internet.email
      user_data = [Faker::Lorem.word, false, user_email, 'testDept']
      headers = ['First Name', 'Occasional', 'Email', 'Department']
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      @account.reload
      created_user = @account.users.find_by(email: user_email)
      expect(created_user).to be_nil
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end
  end

  it 'should not add an agent when passing more than one department', account_mode: :msp do
    begin
      allow(controller).to receive(:current_user).and_return(@agent)
      allow_any_instance_of(Workspace).to receive(:department_ids).and_return([1])
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
      user_email = Faker::Internet.email
      user_data = [Faker::Lorem.word, false, user_email, 'testDept,testDept2']
      headers = ['First Name', 'Occasional', 'Email', 'Department']
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      @account.reload
      created_user = @account.users.find_by(email: user_email)
      expect(created_user).to be_nil
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end
  end

  it 'should add an agent when passing department in params', account_mode: :itsm do
    begin
      allow(controller).to receive(:current_user).and_return(@agent)
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
      user_email = Faker::Internet.email
      user_data = [Faker::Lorem.word, false, user_email, 'testDept']
      headers = ['First Name', 'Occasional', 'Email', 'Department']
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      @account.reload
      created_user = @account.users.find_by(email: user_email)
      expect(created_user).not_to be_nil
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end
  end

  it 'should not add an agent when passing email id which is not whitelisted for msp client', account_mode: :msp do
    begin
      allow(controller).to receive(:current_user).and_return(@agent)
      allow_any_instance_of(Workspace).to receive(:email_domains).and_return(['test.com'])
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
      user_email = Faker::Internet.email
      user_data = [Faker::Lorem.word, false, user_email]
      headers = ['First Name', 'Occasional', 'Email']
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      @account.reload
      created_user = @account.users.find_by(email: user_email)
      expect(created_user).to be_nil
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end
  end

  it 'should add an agent when passing email which is whitelisted for msp client', account_mode: :msp do
    begin
      allow(controller).to receive(:current_user).and_return(@agent)
      allow_any_instance_of(Workspace).to receive(:email_domains).and_return([])
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
      user_email = Faker::Internet.email
      user_data = [Faker::Lorem.word, false, user_email]
      headers = ['First Name', 'Occasional', 'Email']
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      @account.reload
      created_user = @account.users.find_by(email: user_email)
      expect(created_user).not_to be_nil
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end
  end

  it 'should not add an agent when passing invalid reporting manager which is not part of for msp client', account_mode: :msp do
    begin
      allow(controller).to receive(:current_user).and_return(@agent)
      allow_any_instance_of(Workspace).to receive(:email_domains).and_return([])
      allow_any_instance_of(User).to receive(:client).and_return(Workspace.new(display_id: 6))
      agent = add_agent(@account)
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
      user_email = Faker::Internet.email
      user_data = [Faker::Lorem.word, false, user_email, agent.email]
      headers = ['First Name', 'Occasional', 'Email', 'Reporting Manager']
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      @account.reload
      created_user = @account.users.find_by(email: user_email)
      expect(created_user).to be_nil
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end
  end

  it 'should not add an agent when passing invalid reporting manager is not part of any client', account_mode: :msp do
    begin
      allow(controller).to receive(:current_user).and_return(@agent)
      allow_any_instance_of(Workspace).to receive(:email_domains).and_return([])
      allow_any_instance_of(User).to receive(:client).and_return(nil)
      agent = add_agent(@account)
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
      user_email = Faker::Internet.email
      user_data = [Faker::Lorem.word, false, user_email, agent.email]
      headers = ['First Name', 'Occasional', 'Email', 'Reporting Manager']
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      @account.reload
      created_user = @account.users.find_by(email: user_email)
      expect(created_user).to be_nil
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end
  end

  it 'should add an agent when passing deactivated reporting manager but not assigning for the user', account_mode: :itsm do
    begin
      allow(controller).to receive(:current_user).and_return(@agent)
      agent = add_agent(@account, { deleted: true })
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
      user_email = Faker::Internet.email
      user_data = [Faker::Lorem.word, false, user_email, agent.email]
      headers = ['First Name', 'Occasional', 'Email', 'Reporting Manager']
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      @account.reload
      created_user = @account.users.find_by(email: user_email)
      expect(created_user).not_to be_nil
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end
  end

  it 'should add an agent when passing new reporting manager email', account_mode: :msp do
    begin
      allow(controller).to receive(:current_user).and_return(@agent)
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
      user_email = Faker::Internet.email
      user_data = [Faker::Lorem.word, false, user_email, 'random@test.com']
      headers = ['First Name', 'Occasional', 'Email', 'Reporting Manager']
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      @account.reload
      created_user = @account.users.find_by(email: user_email)
      expect(created_user).not_to be_nil
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end
  end

  it 'should add an agent when passing deactivated reporting manager but not assigning for the user', account_mode: :msp do
    begin
      allow(controller).to receive(:current_user).and_return(@agent)
      allow_any_instance_of(Workspace).to receive(:email_domains).and_return(['test.com'])
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
      user_email = Faker::Internet.email
      user_data = [Faker::Lorem.word, false, user_email, 'random@check.com']
      headers = ['First Name', 'Occasional', 'Email', 'Reporting Manager']
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      @account.reload
      created_user = @account.users.find_by(email: user_email)
      expect(created_user).to be_nil
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end
  end

  it 'should add an agent when passing valid department id of msp client', account_mode: :msp do
    begin
      allow(controller).to receive(:current_user).and_return(@agent)
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
      user_email = Faker::Internet.email
      Itil::Department.create(name: 'msp_dept', workspace_id: Client::MSP_CLIENT_DISPLAY_ID, account_id: @account.id)
      user_data = [Faker::Lorem.word, false, user_email, 'msp_dept']
      headers = ['First Name', 'Occasional', 'Email', 'Department']
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      @account.reload
      created_user = @account.users.find_by(email: user_email)
      expect(created_user).not_to be_nil
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end
  end

  it 'should add an agent when passing valid reporting manager', account_mode: :msp do
    begin
      allow(controller).to receive(:current_user).and_return(@agent)
      agent = add_new_user(@account, {workspace_id: Client::MSP_CLIENT_DISPLAY_ID, helpdesk_agent: true})
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
      user_email = Faker::Internet.email
      user_data = [Faker::Lorem.word, false, user_email, agent.email]
      headers = ['First Name', 'Occasional', 'Email', 'Reporting Manager']
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      @account.reload
      created_user = @account.users.find_by(email: user_email)
      expect(created_user).not_to be_nil
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end
  end

  it 'should not add an agent when department save is invalid', account_mode: :itsm do
    begin
      department_double = instance_double(Itil::Department, import: true, save: nil)
      allow(department_double).to receive(:import=)
      allow(department_double).to receive(:save).and_return(nil)
      allow(department_double).to receive(:id).and_return(nil)
      allow_any_instance_of(Account).to receive_message_chain(:departments, :new).and_return(department_double)
      allow(controller).to receive(:current_user).and_return(@agent)
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
      user_email = Faker::Internet.email
      user_data = [Faker::Lorem.word, false, user_email, 'msp_dept']
      headers = ['First Name', 'Occasional', 'Email', 'Department']
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      @account.reload
      created_user = @account.users.find_by(email: user_email)
      expect(created_user).to be_nil
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end
  end

  context 'when the workspace is restricted' do

    before_all do
      create_role(name: Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME, account_id: @account.id)
    end

    before do
      @account.reload
      @account.remove_freshid_key

      @agent = agent_with_admin_role
      log_in(@agent)

      @restricted_workspace = @account.workspaces.create!(
        name: "HR #{rand(50..100)}",
        account_id: @account.id,
        state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:hr],
        restricted: true
      )

      @agent_role = @account.roles.find_by(name: Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME)
      workspace_info = [{ workspace: @restricted_workspace, observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"] }] }]
      # login user is member of restricted workspace he will be performing import activites
      add_user_to_workspace(@agent, workspace_info)
    end

    context 'and the agent is the sole workspace manager' do
      context 'with the esm workspace manager flag disabled' do
        it 'does not allow removing Workspace Admin and IT Supervisor roles' do
          ws_info = build_multi_workspace_info([
                                                 { workspace: @restricted_workspace, role_names: [Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME, Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME] }
                                               ])
          test_user = add_test_esm_agent(@account, ws_info)
          test_user.workspace_privileges.where(workspace_id: @restricted_workspace.display_id).update(leader: true)
          stub_privileged_workspaces_cache([@restricted_workspace.display_id])

          headers = ['First Name', 'Occasional', 'Email', 'Roles and Scope']
          user_data = [
            Faker::Lorem.word,
            false,
            test_user.email,
            [{ role_name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, assignment_scope: "entire_helpdesk", workspace_name: @restricted_workspace.name }].to_json
          ]

          with_import_file do
            perform_import(nil, headers:, user_data:)
          end

          expect(test_user.reload.user_roles_with_scope(@restricted_workspace.display_id).map { |r| r[:role_name] })
            .to include("IT Supervisor", "Workspace Admin")
        end
      end
      context 'with the esm workspace manager flag enabled' do
        it 'does not allow removing Workspace Admin and IT Supervisor roles' do
          ws_info = build_multi_workspace_info([
                                                 { workspace: @restricted_workspace, role_names: [Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME, Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME] }
                                               ])
          test_user = add_test_esm_agent(@account, ws_info)
          test_user.workspace_privileges.where(workspace_id: @restricted_workspace.display_id).update(leader: true)
          stub_privileged_workspaces_cache([@restricted_workspace.display_id])

          headers = ['First Name', 'Occasional', 'Email', 'Roles and Scope']
          user_data = [
            Faker::Lorem.word,
            false,
            test_user.email,
            [{ role_name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, assignment_scope: "entire_helpdesk", workspace_name: @restricted_workspace.name }].to_json
          ]

          with_import_file do
            perform_import(nil, headers:, user_data:)
          end

          expect(@test_attachment_content).to include("Restricted workspaces must have at least one workspace manager")
          expect(test_user.reload.user_roles_with_scope(@restricted_workspace.display_id).map { |r| r[:role_name] })
            .to include("IT Supervisor", "Workspace Admin")
        end
        it 'does allow to add on role' do
          ws_info = build_multi_workspace_info([
                                                 { workspace: @restricted_workspace, role_names: [Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME, Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME] }
                                               ])
          test_user = add_test_esm_agent(@account, ws_info)
          test_user.workspace_privileges.where(workspace_id: @restricted_workspace.display_id).update(leader: true)
          stub_privileged_workspaces_cache([@restricted_workspace.display_id])

          headers = ['First Name', 'Occasional', 'Email', 'Roles and Scope']
          user_data = [
            Faker::Lorem.word,
            false,
            test_user.email,
            [{ role_name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, assignment_scope: "entire_helpdesk", workspace_name: @restricted_workspace.name },
             { role_name: Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME, assignment_scope: "entire_helpdesk", workspace_name: @restricted_workspace.name },
             { role_name: Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME, assignment_scope: "entire_helpdesk", workspace_name: @restricted_workspace.name }].to_json
          ]
          with_import_file do
            perform_import(nil, headers:, user_data:)
          end

          @account.reload
          expect(@test_mail_body).to include("Your import has been successfully completed.")
          expect(
            test_user.reload.user_roles_with_scope(@restricted_workspace.display_id).map { |r| r[:role_name] }
          ).to include("IT Agent")
        end
        it 'does not  allow to unmap workspace ' do
          begin
            ws_info = build_multi_workspace_info([
                                                   { workspace: @restricted_workspace, role_names: [Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME, Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME] },
                                                   { workspace: Workspace.primary_workspace, role_names: [Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME, Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME] }

                                                 ])
            test_user = add_test_esm_agent(@account, ws_info)
            test_user.workspace_privileges.where(workspace_id: @restricted_workspace.display_id).update(leader: true)

            headers = ['First Name', 'Occasional', 'Email', 'Workspaces']
            user_data = [
              Faker::Lorem.word,
              false,
              test_user.email,
              Workspace.primary_workspace.name]

            with_import_file do
              perform_import(nil, headers:, user_data:)
            end

            @account.reload
            expect(@test_attachment_content).to include(
                                                  "is the only workspace manager in some restricted workspaces"
                                                )
            expect(test_user.workspace_privileges.map(&:workspace_id).include?(@restricted_workspace.display_id)).to be(true)

          end
        end
        it 'allows unmapping the workspace more than one manager case' do
          ws_info = build_multi_workspace_info([
                                                 { workspace: @restricted_workspace, role_names: [Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME, Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME] },
                                                 { workspace: Workspace.primary_workspace, role_names: [Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME, Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME] }

                                               ])
          test_user = add_test_esm_agent(@account, ws_info)
          test_user.workspace_privileges.where(workspace_id: @restricted_workspace.display_id).update(leader: true)
          headers = ['First Name', 'Occasional', 'Email', 'Workspaces']
          user_data = [
            Faker::Lorem.word,
            false,
            test_user.email,
            @restricted_workspace.name]
          stub_privileged_workspaces_cache([@restricted_workspace.display_id])

          with_import_file do
            perform_import(nil, headers:, user_data:)
          end

          @account.reload
          expect(test_user.workspace_privileges.map(&:workspace_id).include?(Workspace.primary_workspace.display_id)).to be(false)

        end
      end
    end

  end

  context 'workspace manager' do
    before do
      @account.reload
      @account.remove_freshid_key
      create_role(name: Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME, account_id: @account.id)
      @agent = agent_with_admin_role
      log_in(@agent)
      @secondary_ws = create_workspaces({ primary: false })
    end

    context 'with the esm workspace manager flag enabled' do
      it 'adding Supervisor role should promote agent' do
        ws_info = build_multi_workspace_info([
                                               { workspace: @secondary_ws, role_names: [Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME] }
                                             ])
        test_user = add_test_esm_agent(@account, ws_info)

        headers = ['First Name', 'Occasional', 'Email', 'Roles and Scope']
        user_data = [
          Faker::Lorem.word,
          false,
          test_user.email,
          [{ role_name: Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME, assignment_scope: "entire_helpdesk", workspace_name: @secondary_ws.name },
           { role_name: Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME, assignment_scope: "entire_helpdesk", workspace_name: @secondary_ws.name }].to_json
        ]

        with_import_file do
          perform_import(nil, headers:, user_data:)
        end

        expect(@test_mail_body).to include("Your import has been successfully completed")
        expect(test_user.reload.user_roles_with_scope(@secondary_ws.display_id).map { |r| r[:role_name] })
          .to include("IT Supervisor", "Workspace Admin")
        expect(
          test_user.workspace_privileges.find_by(workspace_id: @secondary_ws.display_id).leader
        ).to be true
      end
      it 'removing Supervisor role should depromate workspace manager to agent' do
        ws_info = build_multi_workspace_info([
                                               { workspace: @secondary_ws, role_names: [Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME, Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME] }
                                             ])
        test_user = add_test_esm_agent(@account, ws_info)

        headers = ['First Name', 'Occasional', 'Email', 'Roles and Scope']
        user_data = [
          Faker::Lorem.word,
          false,
          test_user.email,
          [{ role_name: Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME, assignment_scope: "entire_helpdesk", workspace_name: @secondary_ws.name }].to_json
        ]

        with_import_file do
          perform_import(nil, headers:, user_data:)
        end

        expect(@test_mail_body).to include("Your import has been successfully completed")
        expect(test_user.reload.user_roles_with_scope(@secondary_ws.display_id).map { |r| r[:role_name] })
          .to include("Workspace Admin")
        expect(
          test_user.workspace_privileges.find_by(workspace_id: @secondary_ws.display_id).leader
        ).to be false
      end
    end
  end

  def perform_import(workspace, headers:, user_data:)
    file_path, field_mapping = construct_workspace_payload(workspace, headers, user_data)
    stub_notify_agents_import
    Sidekiq::Testing.inline! do
      post :import_data, params: { fields: field_mapping }
    end
    file_path
  end

  def with_import_file(&block)
    file_path = yield
  ensure
    File.delete(file_path) if file_path && File.exist?(file_path)
  end
  def construct_workspace_payload(workspace, headers, user_data)
    file_path = Rails.root.join('spec', 'fixtures', 'files', 'agents_import', "#{Faker::Lorem.word}.csv")
    CSV.open(file_path, 'w') do |row|
      row << headers
      row << user_data
    end
    post :map_fields, params: { file: upload_file(file_path) }
    field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
      trans_key = HEADER_MAP[key.to_sym] || key.parameterize.underscore
      hash[trans_key] = index.to_s
    end
    return file_path, field_mapping
  end

  def populate_test_privileges(user, workspace, leader = false)
    priv = User.current.workspace_privileges.first.dup
    priv.privileges_adv = User.current.workspace_privileges.first.privileges_adv
    priv.user_id = user.id
    priv.workspace_id = workspace.display_id
    priv.leader = leader
    priv.save!(validate: false)
  end

  def upload_file(file_path)
    file = Rack::Test::UploadedFile.new(file_path, 'csv')
    class << file
        attr_reader :tempfile
    end
    file
  end

  def build_multi_workspace_info(workspaces_roles)
    workspace_info = workspaces_roles.map do |wr|
      roles = wr[:role_names].map do |role_name|
        role = Role.find_by(name: role_name)
        raise "Role not found: #{role_name}" unless role

        { role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }
      end

      {
        workspace_id: wr[:workspace].display_id,
        roles: roles
      }
    end

    { workspace_info: workspace_info }
  end

  def stub_privileged_workspaces_cache(workspace_ids)
    allow_any_instance_of(User).to receive(:privileged_workspaces_cache).and_return(workspace_ids)
  end

  def stub_notify_agents_import
    @test_attachment_content = nil
    @test_mail = nil
    @test_mail_body = nil

    allow(UserNotifier).to receive(:notify_agents_import).and_wrap_original do |original_method, *args|
      mail = original_method.call(*args)

      # Capture mail and attachment for test assertions
      @test_mail = mail

      if mail.multipart?
        @test_mail_body = mail.parts.find { |p| p.content_type.include?("text/plain") }&.body&.decoded
        @test_mail_html = mail.parts.find { |p| p.content_type.include?("text/html") }&.body&.decoded
      else
        @test_mail_body = mail.body.decoded
      end

      if mail.attachments.any?
        @test_attachment_filename = mail.attachments.first.filename
        @test_attachment_content = mail.attachments.first.body.decoded
      end

      mail
    end
  end

end
