# frozen_string_literal: true
require 'spec_helper'

describe Import::Freshdesk::User, type: :unit do
  include WorkspaceHelper
  include RolesHelper
  include UsersHelper
  include DepartmentsTestHelper

  setup :activate_authlogic

  describe '#save_user' do
    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      @primary_workspace = @account.workspaces.find_by(primary: true).make_current
      @admin_user = create_admin_user(@account)
      @esm_base_dir = Dir.mktmpdir
      @esm_params = { source: 'freshservice', admin_user_id: @admin_user.id, freshservice: {}, workspace_name: @primary_workspace.name}
    end

    after(:all) do
      FileUtils.remove_dir(@esm_base_dir, true) if @esm_base_dir
      @admin_user&.destroy!
    end

    before(:each) do
      @account.make_current
      # Use the seed helper to ensure department form is properly set up
      # The seed helper uses Account.current, so make_current must be called first
      if @account.department_forms.size < 1
        Seeds::Account::DepartmentForms.new.seed
        @account.reload
      end
      # Clear cache to ensure fresh load
      @account.clear_department_form_from_cache

      @admin_role = @account.roles.find_by(name: Itil::RolesConstants::IT_AGENT_ROLE_NAME)
      @test_instance = Import::Freshdesk::FdFsCommonMigrations.new(@esm_params, :freshservice, @esm_base_dir)
      @test_instance.instance_variable_set(:@current_account, @account)
      @test_instance.instance_variable_set(:@current_context, @primary_workspace)
      @test_instance.instance_variable_set(:@full_time_agents_count, @account.full_time_agents.count)
    end

    after(:each) do
      @test_instance&.remove_instance_variable(:@current_account) if @test_instance&.instance_variable_defined?(:@current_account)
      @account.users.where(email: @user_email).destroy_all if defined?(@user_email) && @user_email
    end

    def build_msp_user_xml(email:, company_names: nil, name: 'Test User', active: true, deleted: false, helpdesk_agent: false)
      company_names_xml = if company_names.nil? || (company_names.is_a?(Array) && company_names.empty?)
        '<company-names type="array"/>'
      elsif company_names.is_a?(Array)
        "<company-names type=\"array\">\n            #{company_names.map { |cn| "<company-name>#{cn}</company-name>" }.join("\n            ")}\n          </company-names>"
      else
        "<company-names type=\"array\">\n            <company-name>#{company_names}</company-name>\n          </company-names>"
      end

      <<~XML
        <?xml version="1.0" encoding="UTF-8"?>
        <user>
          <id type="integer">#{SecureRandom.random_number(100000)}</id>
          <name>#{name}</name>
          <email>#{email}</email>
          <active type="boolean">#{active}</active>
          <deleted type="boolean">#{deleted}</deleted>
          <helpdesk-agent type="boolean">#{helpdesk_agent}</helpdesk-agent>
          #{company_names_xml}
        </user>
      XML
    end

    def build_itsm_user_xml(email:, department_name: nil, name: 'Test User', active: true, deleted: false, helpdesk_agent: false)
      department_name_xml = department_name ? "<department-name>#{department_name}</department-name>" : ''

      <<~XML
        <?xml version="1.0" encoding="UTF-8"?>
        <user>
          <id type="integer">#{SecureRandom.random_number(100000)}</id>
          <name>#{name}</name>
          <email>#{email}</email>
          <active type="boolean">#{active}</active>
          <deleted type="boolean">#{deleted}</deleted>
          <helpdesk-agent type="boolean">#{helpdesk_agent}</helpdesk-agent>
          #{department_name_xml}
        </user>
      XML
    end

    context 'MSP account export with company-names' do
      before(:each) do
        @user_email = Faker::Internet.email
        @company_name = Faker::Company.name
        @user_xml = build_msp_user_xml(email: @user_email, company_names: @company_name)
        @user_prop = Import::Freshdesk::User::UserProp.parse(@user_xml)
      end

      it 'should parse and process company-names from MSP account export', testID: 'TC-61809710' do
        expect(@user_prop.company_names).to include(@company_name)

        result = @test_instance.save_user(@user_xml, {}, @admin_role.id, 10)

        expect(result[0]).to_not be_nil
        expect(result[1]).to_not be_nil

        user = @account.users.find_by(id: result[1])
        expect(user).to_not be_nil
      end
    end

    context 'MSP account export with multiple company-names' do
      before(:each) do
        @user_email = Faker::Internet.email
        @company_name1 = Faker::Company.name
        @company_name2 = Faker::Company.name
        @user_xml = build_msp_user_xml(email: @user_email, company_names: [@company_name1, @company_name2])
        @user_prop = Import::Freshdesk::User::UserProp.parse(@user_xml)
      end

      it 'should parse and process multiple company-names from MSP account export', testID: 'TC-61809749' do
        expect(@user_prop.company_names).to include(@company_name1, @company_name2)

        result = @test_instance.save_user(@user_xml, {}, @admin_role.id, 10)
        expect(result[1]).to_not be_nil

        user = @account.users.find_by(id: result[1])
        expect(user).to_not be_nil
      end
    end

    context 'ITSM account export with department-name' do
      before(:each) do
        @user_email = Faker::Internet.email
        @department_name = Faker::Company.name
        @user_xml = build_itsm_user_xml(email: @user_email, department_name: @department_name)
        @user_prop = Import::Freshdesk::User::UserProp.parse(@user_xml)
      end

      it 'should parse and process department-name from ITSM account export', testID: 'TC-61809711' do
        expect(@user_prop.department_names).to include(@department_name)
        expect(@user_prop.company_names).to be_empty

        result = @test_instance.save_user(@user_xml, {}, @admin_role.id, 10)
        expect(result[0]).to_not be_nil
        expect(result[1]).to_not be_nil

        user = @account.users.find_by(id: result[1])
        expect(user).to_not be_nil
      end
    end

    context 'MSP account export with empty company-names' do
      before(:each) do
        @user_email = Faker::Internet.email
        @user_xml = build_msp_user_xml(email: @user_email, company_names: [])
      end

      it 'should handle empty company-names array' do
        result = @test_instance.save_user(@user_xml, {}, @admin_role.id, 10)

        expect(result[1]).to_not be_nil

        user = @account.users.find_by(id: result[1])
        expect(user).to_not be_nil
        expect(user.department_users.count).to eq(0)
      end
    end

    context 'user creation failure scenarios' do
      before(:each) do
        @user_email = Faker::Internet.email
        @company_name = Faker::Company.name
        @user_xml = build_msp_user_xml(email: @user_email, company_names: @company_name)
        @user_prop = Import::Freshdesk::User::UserProp.parse(@user_xml)
        allow(FsLogger).to receive(:import)
        allow_any_instance_of(User).to receive(:signup!).and_return(nil)
      end

      it 'should handle user creation failure when signup! returns nil or user without id' do
        expect(FsLogger).to receive(:import).with(/User creation failed - signup! returned nil for #{@user_email}.*import_id.*Errors: Unknown error.*Check UserServiceObject logs for details/)

        result = @test_instance.save_user(@user_xml, {}, @admin_role.id, 10)

        expect(result[0]).to eq(@user_prop.import_id)
        expect(result[1]).to be_nil
      end

      context 'when signup! returns user without id' do
        before(:each) do
          failed_user = @account.users.new
          failed_user.email = @user_email
          allow(failed_user).to receive(:id).and_return(nil)
          errors = double('errors')
          allow(errors).to receive(:full_messages).and_return(['Email is invalid'])
          allow(failed_user).to receive(:errors).and_return(errors)
          allow_any_instance_of(User).to receive(:signup!).and_return(failed_user)
        end

        it 'should handle user creation failure when signup! returns user without id' do
          expect(FsLogger).to receive(:import).with(/User creation failed - signup! returned user without id for #{@user_email}.*import_id.*Errors: Email is invalid.*Check UserServiceObject logs for details/)

          result = @test_instance.save_user(@user_xml, {}, @admin_role.id, 10)

          expect(result[0]).to eq(@user_prop.import_id)
          expect(result[1]).to be_nil
        end
      end
    end

    context 'updating existing user' do
      before(:each) do
        @user_email = Faker::Internet.email
        @company_name = Faker::Company.name

        # Create a user first with import_id
        @existing_user = @account.users.create!(
          email: @user_email,
          name: 'Existing User',
          import_id: 12345,
          helpdesk_agent: false
        )

        @user_xml = build_msp_user_xml(email: @user_email, company_names: @company_name, name: 'Updated User')
        @user_xml = @user_xml.gsub(%r{<id type="integer">\d+</id>}, "<id type=\"integer\">#{@existing_user.import_id}</id>")
        @user_prop = Import::Freshdesk::User::UserProp.parse(@user_xml)
      end

      it 'should update existing user and return user id' do
        result = @test_instance.save_user(@user_xml, {}, @admin_role.id, 10)

        expect(result[0]).to eq(@user_prop.import_id)
        expect(result[1]).to eq(@existing_user.id) # Should return the existing user's id

        # Verify user was updated
        @existing_user.reload
        expect(@existing_user.name).to eq('Updated User')
      end
    end

  end
end
