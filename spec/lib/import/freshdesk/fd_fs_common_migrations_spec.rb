# frozen_string_literal: true
require 'spec_helper'

describe Import::Freshdesk::FdFsCommonMigrations do
  include WorkspaceHelper
  include RolesHelper
  include UsersHelper

  setup :activate_authlogic

  context "Freshdesk" do
    before(:each) do
      @account.reload
      @account.make_current
      login_admin
      @agent.make_current
      @base_dir = " "
      admin_agent = create_admin_user(@account)
      @params1 = {freshdesk: {}, admin_user_id: admin_agent.id}
    end
    it "should run import in primary workspace - ESM enabled accounts" do

      allow_any_instance_of(Import::Freshdesk::FdFsCommonMigrations).to receive(:handle_migration).and_return(true)
      Import::Freshdesk::FdFsCommonMigrations.new(@params1, :freshdesk, @base_dir).run_import
    end

    it "should throw an error while import - ESM enabled accounts" do

      allow_any_instance_of(Import::Freshdesk::FdFsCommonMigrations).to receive(:handle_error).and_return(true)
      allow_any_instance_of(Import::Freshdesk::FdFsCommonMigrations).to receive(:handle_migration).and_raise(StandardError)
      Import::Freshdesk::FdFsCommonMigrations.new(@params1, :freshdesk, @base_dir).run_import
    end
  end

  context 'Freshservice Import' do
    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      @primary_workspace = @account.workspaces.find_by(primary: true).make_current
      @admin_user = create_admin_user(@account)
      @esm_base_dir = Dir.mktmpdir
      @esm_params = { source: 'freshservice', admin_user_id: @admin_user.id, freshservice: {}, workspace_name: @primary_workspace.name}
      @import_record = Admin::DataImport.create({status: Admin::DataImport::ZEN_IMPORT_STATUS[:started], source: Admin::DataImport::IMPORT_TYPE[:freshservice], account_id: @account.id})
    end
    after(:all) do
      FileUtils.remove_dir(@esm_base_dir, true)
    end
    before(:each) do
      FileUtils.mkdir_p @esm_base_dir unless File.exist?(@esm_base_dir)
    end
    it 'should import departments' do
      department_xml = '<?xml version="1.0" encoding="UTF-8"?>
          <departments type="array">
            <department>
              <name>' + Faker::Lorem.characters(number: 10) + '</name>
              <description>' + Faker::Lorem.characters(number: 10) + '</description>
            </department>
            <department>
              <name>' + Faker::Lorem.characters(number: 10) + '</name>
              <description>' + Faker::Lorem.characters(number: 10) + '</description>
            </department></departments>'
      File.open(File.join(@esm_base_dir, 'Departments_0.xml'), 'w+') { |f| f.write(department_xml) }
      test_instance = Import::Freshdesk::FdFsCommonMigrations.new(@esm_params, :freshservice, @esm_base_dir)
      expect(test_instance.run_import).to be_eql(true)
    ensure
      FileUtils.rm_f(File.join(@esm_base_dir, 'Departments_0.xml'))
    end

    it 'should import groups and users' do
      user_email1 = Faker::Internet.email
      user_email2 = Faker::Internet.email
      group_xml = '<?xml version="1.0" encoding="UTF-8"?>
      <groups type="array">
        <group>
          <name>' + Faker::Lorem.characters(number: 10) + '</name>
          <description>' + Faker::Lorem.characters(number: 10) + '</description>
          <ticket-assign-type type="integer">0</ticket-assign-type>
          <agents type="array">
            <agent type="User">
              <id type="integer">107454</id>
            </agent>
          </agents>
        </group>
      </groups>'
      user_xml = '<?xml version="1.0" encoding="UTF-8"?>
      <users type="array">
        <user>
          <id type="integer">107454</id>
          <name>' + Faker::Lorem.characters(number: 10) + '</name>
          <email>' + user_email1 + '</email>
          <active type="boolean">true</active>
          <time-zone>Eastern Time (US &amp; Canada)</time-zone>
          <deleted type="boolean">false</deleted>
          <language>en</language>
          <helpdesk-agent type="boolean">true</helpdesk-agent>
          <time-format>12h</time-format>
          <vip-user type="boolean">false</vip-user>
        </user>
        <user>
          <id type="integer">10741211</id>
          <name>' + Faker::Lorem.characters(number: 10) + '</name>
          <email>' + user_email2 + '</email>
          <active type="boolean">true</active>
          <time-zone>Eastern Time (US &amp; Canada)</time-zone>
          <deleted type="boolean">false</deleted>
          <language>en</language>
          <helpdesk-agent type="boolean">true</helpdesk-agent>
          <time-format>12h</time-format>
          <vip-user type="boolean">false</vip-user>
          <workspaces type="array">
            <workspace><name>' + @primary_workspace.name + '</name></workspace>
            <workspace><name>Global</name></workspace>
            <workspace><name>Testing Not Found</name></workspace>
          </workspaces>
        </user>
      </users>'
      admin_role = create_role({ name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, account_id: @account.id})
      File.open(File.join(@esm_base_dir, 'Users_0.xml'), 'w+') { |f| f.write(user_xml) }
      File.open(File.join(@esm_base_dir, 'Groups_0.xml'), 'w+') { |f| f.write(group_xml) }
      test_instance = Import::Freshdesk::FdFsCommonMigrations.new(@esm_params, :freshservice, @esm_base_dir)
      expect(test_instance.run_import).to be_eql(true)
      test_instance = Import::Freshdesk::FdFsCommonMigrations.new(@esm_params.merge({workspace_name: ''}), :freshservice, @esm_base_dir)
      expect(test_instance.run_import).to be_eql(true)
    ensure
      RoleDeleteService.new({role_obj: admin_role}).call
      FileUtils.rm_f(File.join(@esm_base_dir, 'Users_0.xml'))
      FileUtils.rm_f(File.join(@esm_base_dir, 'Groups_0.xml'))
    end

    it 'should import existing agents' do
      user1 = add_test_agent(@account)
      user2 = add_new_user(@account)
      admin_role = create_role({ name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, account_id: @account.id})
      test_instance = Import::Freshdesk::FdFsCommonMigrations.new(@esm_params, :freshservice, @esm_base_dir)
      test_instance.instance_variable_set(:@current_account, @account)
      result1 = test_instance.save_user(user1.to_xml, {}, admin_role.id, 10)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      result2 = test_instance.save_user(user2.to_xml, {}, admin_role.id, 10)
      test_instance.fs_esm_enabled?('freshdesk')
      expect(result1[1]).to be_eql(user1.id)
      expect(result2[1]).to be_eql(user2.id)
    ensure
      test_instance.remove_instance_variable(:@current_account)
      @account.users.where(email: [user1.email, user2.email]).destroy_all
    end

    it 'should import existing users' do
      user = add_new_user(@account)
      user.helpdesk_agent = true
      admin_role = create_role({ name: Itil::RolesConstants::IT_AGENT_ROLE_NAME, account_id: @account.id})
      test_instance = Import::Freshdesk::FdFsCommonMigrations.new(@esm_params, :freshservice, @esm_base_dir)
      test_instance.instance_variable_set(:@current_account, @account)
      test_instance.fs_esm_enabled?(nil)
      result = test_instance.save_user(user.to_xml, {}, admin_role.id, 10)
      expect(result[1]).to be_eql(user.id)
    ensure
      test_instance.remove_instance_variable(:@current_account)
      @account.users.find_by(email: user.email).destroy!
    end

    it 'should import solutions' do
      sol_cat_name = Faker::Lorem.characters(number: 10)
      solution_xml = '<?xml version="1.0" encoding="UTF-8"?>
      <solution-categories type="array">
        <solution-category>
          <id type="integer">10</id>
          <name>' + sol_cat_name + '</name>
          <description>' + Faker::Lorem.characters(number: 10) + '</description>
          <folders type="array">
            <solution-folder>
              <id type="integer">11</id>
              <name>' + Faker::Lorem.characters(number: 10) + '</name>
              <description>' + Faker::Lorem.characters(number: 10) + '</description>
              <category-id type="integer">10</category-id>
              <visibility type="integer">3</visibility>
              <position type="integer">1</position>
              <is-default type="boolean">true</is-default>
              <articles type="array">
                <solution-article>
                  <title>' + Faker::Lorem.characters(number: 10) + '</title>
                  <description>' + Faker::Lorem.characters(number: 10) + '</description>
                  <folder-id type="integer">11</folder-id>
                  <status type="integer">1</status>
                  <art-type type="integer">1</art-type>
                  <position type="integer">1</position>
                  <id type="integer">=3</id>
                  <created-at type="datetime">' + Time.now.getlocal.to_s + '</created-at>
                  <updated-at type="datetime">' + Time.now.getlocal.to_s + '</updated-at>
                  <user-id type="integer">' + @agent.id.to_s + '</user-id>
                  <thumbs-up type="integer">0</thumbs-up>
                  <thumbs-down type="integer">0</thumbs-down>
                  <desc-un-html>' + Faker::Lorem.characters(number: 10) + '</desc-un-html>
                  <attachments type="array"/>
                </solution-article>
              </articles>
            </solution-folder>
          </folders>
        </solution-category>
      </solution-categories>'
      @agent.import_id = @agent.id
      @agent.save!
      File.open(File.join(@esm_base_dir, 'Solutions.xml'), 'w+') { |f| f.write(solution_xml) }
      allow_any_instance_of(Workspace).to receive(:draft?).and_return(true)
      test_instance = Import::Freshdesk::FdFsCommonMigrations.new(@esm_params.merge({workspace_name: @agent.workspaces&.first.name}), :freshservice, @esm_base_dir)
      expect(test_instance.run_import).to be_eql(true)
      expect(@account.solution_categories.find_by(name: sol_cat_name)).to_not be_nil
      # non esm case

      @account.solution_articles&.destroy_all
      test_instance = Import::Freshdesk::FdFsCommonMigrations.new(@esm_params.merge({workspace_name: ''}), :freshservice, @esm_base_dir)
      expect(test_instance.run_import).to be_eql(true)
    ensure
      FileUtils.rm_f(File.join(@esm_base_dir, 'Solutions.xml'))
    end

    it 'should read ticket xml' do
      ticket_xml = '<?xml version="1.0" encoding="UTF-8"?>
      <helpdesk-tickets type="array">
        <helpdesk-ticket>
          <status type="integer">2</status>
          <source type="integer">2</source>
         </helpdesk-ticket>
        <helpdesk-ticket>
          <status type="integer">2</status>
          <source type="integer">2</source>
          <spam type="boolean">false</spam>
          <deleted type="boolean">false</deleted>
        </helpdesk-ticket>
      </helpdesk-tickets>'
      File.open(File.join(@esm_base_dir, 'Tickets.xml'), 'w+') { |f| f.write(ticket_xml) }
      test_instance = Import::Freshdesk::FdFsCommonMigrations.new(@esm_params, :freshservice, @esm_base_dir)
      stub_const("#{Import::Freshdesk::FdFsCommonMigrations}::TICKET_SPLIT_COUNTER", 2)
      expect(test_instance.run_import).to be_eql(true)
    ensure
      CloudAdapter::Storage.delete("migrations/#{@account.id}/#{@primary_workspace.name}/0_Tickets.xml", S3_CONFIG[:itil_bucket])
      CloudAdapter::Storage.delete("migrations/#{@account.id}/#{@primary_workspace.name}", S3_CONFIG[:itil_bucket])
      CloudAdapter::Storage.delete("migrations/#{@account.id}", S3_CONFIG[:itil_bucket])
      FileUtils.rm_f(File.join(@esm_base_dir, 'Tickets.xml'))
    end

    # Ticket for exclude this case - https://freshworks.freshrelease.com/ws/FS/tasks/FS-169492
  end
end
