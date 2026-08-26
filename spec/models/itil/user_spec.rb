require "spec_helper"

describe User do

  include Cmdb::CmdbTestHelper

  it "find by email if valid email format is passed" do
    @user = FactoryBot.build(:user, name: Faker::Name.name, email: Faker::Internet.email,
                              delta: 1)
    @user.save
    user = User.find_by_email_or_name(@user.email)
    expect(user.name).to eql @user.name
  end

  it "find by name if other than valid email format is passed" do
    @user = FactoryBot.build(:user, name: Faker::Name.name, email: Faker::Internet.email,
                              delta: 1)
    @user.save
    user = User.find_by_email_or_name(@user.name)
    expect(user.email).to eql @user.email
  end

  it "find by contact number" do
    mobile_number = Faker::PhoneNumber.cell_phone
    @user = FactoryBot.build(:user, name: Faker::Name.name, email: Faker::Internet.email, phone: Faker::PhoneNumber.phone_number,
            mobile: mobile_number, delta: 1)
    @user.save
    user = User.with_contact_number(mobile_number).first
    expect(user.email).to eql @user.email
  end

  it "name details should be returned based on user info" do
    user_mobile_number = Faker::PhoneNumber.cell_phone
    user_phone = Faker::PhoneNumber.phone_number
    user_email = Faker::Internet.email
    @user = FactoryBot.build(:user, name: Faker::Name.name, email: user_email, phone: user_phone, mobile: user_mobile_number, delta: 1)
    @user.save
    user = User.find_by(email: @user.email)
    expect(user.name_details).to eql "#{user.name} <#{user_email}>"
    user.update(email: nil)
    user.reload
    expect(user.name_details).to eql "#{user.name} (#{user_phone})"
    user.update(phone: nil)
    expect(user.name_details).to eql "#{user.name} (#{user_mobile_number})"
    user.update(mobile: nil)
    expect(user.name_details).to eql user.name
  end

  it "api assumable return true for helpdesk agent" do
    @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
    @assumed_user = add_agent(@account, {role_ids: ["#{@agent_role.id}"], privileges: (@agent_role.privileges) })
    expect(@assumed_user.api_assumable?).to be_truthy
    @user = FactoryBot.build(:user, name: Faker::Name.name, email: Faker::Internet.email,
                              delta: 1)
    expect(@user.api_assumable?).to be_falsey
  end

  it "exists in db or not" do
    @user = FactoryBot.build(:user, name: Faker::Name.name, email: Faker::Internet.email,
                              delta: 1)
    expect(@user.exist_in_db?).to be_falsey
    @user.save
    expect(@user.exist_in_db?).to be_truthy
  end

  it "failed login count should be updated on unsuccessful login" do
    @user = FactoryBot.build(:user, name: Faker::Name.name, email: Faker::Internet.email,
                              delta: 1)
    @user.save
    @user.update_failed_login_count(false, @user.email, nil)
    @user.update_failed_login_count(false, @user.email, nil)
    @user.failed_login_count.should eql 2
  end

  it "failed login count should be reset on successful login" do
    @user = FactoryBot.build(:user, name: Faker::Name.name, email: Faker::Internet.email,
                              delta: 1)
    @user.save
    @user.update_failed_login_count(true, @user.email, nil)
    @user.failed_login_count.should eql 0
  end

	it "name should split agent name with suffix" do
        @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
        @user = FactoryBot.build(:user, name: "John William Sr", email: Faker::Internet.email,
                                  delta: 1, user_roles_attributes: [{role_id: @agent_role.id, scope: 0, group_id: nil}])
        expect(@user.first_name).to eql "John"
        expect(@user.last_name).to eql "William Sr"
    end

    it "name should split agent name with suffix" do
      @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
      @user = FactoryBot.build(:user, name: "micheal jackson Jr.", email: Faker::Internet.email,
                                  delta: 1, user_roles_attributes: [{role_id: @agent_role.id, scope: 0, group_id: nil}])
        expect(@user.first_name).to eql "micheal jackson Jr."
        expect(@user.last_name).to be nil
    end

    it "name should split agent name with suffix" do
      @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
      @user = FactoryBot.build(:user, name: "Björk Guðmundsdóttir", email: Faker::Internet.email,
                                  delta: 1, user_roles_attributes: [{role_id: @agent_role.id, scope: 0, group_id: nil}])
        expect(@user.first_name).to eql "Björk"
        expect(@user.last_name).to eql "Guðmundsdóttir"
    end

    it "name should split agent name with suffix" do
      @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
      @user = FactoryBot.build(:user, name: "Mrs. FemaleName", email: Faker::Internet.email,
                                  delta: 1, user_roles_attributes: [{role_id: @agent_role.id, scope: 0, group_id: nil}])
        expect(@user.first_name).to eql "Mrs. FemaleName"
        expect(@user.last_name).to eql nil
    end

    context "Freshid V2 Unit Test cases" do

      before_all do
        RSpec::Mocks.with_temporary_scope do
          @temp = @account
          @freshid_v2_account = @account
          allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
          @freshid_agent_role = @freshid_v2_account.roles.find_by(name: SpecConstants::AGENT)
          @freshid_v2_account.make_current
          allow_any_instance_of(Account).to receive(:current).and_return(@freshid_v2_account)
        end
      end

      after(:all) do
        RSpec::Mocks.with_temporary_scope do
          allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).and_return(true)
          @account = @temp
          User.reset_current
          @account.make_current
        end
      end

        it "deactive agent should remove user from freshid" do
          admin_role_id = @freshid_v2_account.roles.find_by(name: 'Account Admin').id
          user = add_agent(@freshid_v2_account, role_ids: [admin_role_id])
          user.deactivate_agent!
          user.reload
          expect(user.freshid_authorization).to be_nil
          expect(user.freshid_user_id).to be_nil
        end

        it "deactive agent with project feature should remove user from freshid" do
          @freshid_v2_account.features.project.create
          admin_role_id = @freshid_v2_account.roles.find_by(name: 'Account Admin').id
          user = add_agent(@freshid_v2_account, role_ids: [admin_role_id])
          service_obj = ServiceObjects::User::AgentDeactivation.new({ user_id: user.id})
          service_obj.execute_deactivation_process
          user.deactivate_agent!
          user.reload
          @freshid_v2_account.features.project.destroy
          expect(user.freshid_authorization).to be_nil
          expect(user.freshid_user_id).to be_nil
        end

        it "should proceed delete user if user is missing in ORG" do
          admin_role_id = @freshid_v2_account.roles.find_by(name: 'Account Admin').id
          user = add_agent(@freshid_v2_account, role_ids: [admin_role_id])
          user.build_freshid_authorization(uid: '2121331214121213412')
          user.save
          Freshid::V2::Models::User.new(id: user.freshid_user_id, domain: @freshid_v2_account.full_domain).destroy
          user.forget
          user.reload
          expect(user.forgot?).to be_truthy
        end

        it "Test user type update worker" do
          admin_role_id = @freshid_v2_account.roles.find_by(name: 'Account Admin').id
          user = add_agent(@freshid_v2_account, role_ids: [admin_role_id])
          user.build_freshid_authorization(uid: '2121331214121213412')
          user.save
          Sidekiq::Testing.inline! do
            Freshid::V2::UserTypeUpdate.perform_async(update_user_id: user.id)
          end
        end

        it "Test user type update worker - Exception scenario" do
          admin_role_id = @freshid_v2_account.roles.find_by(name: 'Account Admin').id
          user = add_agent(@freshid_v2_account, role_ids: [admin_role_id])
          user.build_freshid_authorization(uid: '2121331214121213412')
          user.save
          allow_any_instance_of(Account).to receive(:get_org_admin_user).and_raise(StandardError)
          Sidekiq::Testing.inline! do
            Freshid::V2::UserTypeUpdate.perform_async(update_user_id: user.id)
          end
        end
    end

  describe '#ai_agent?' do
    it 'returns true when user_role is system_user and agent_type is ai_agent' do
      agent = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: 1, role: 1 })
      agent.update!(agent_type: :ai_agent)
      agent.user.update!(user_role: User::USER_TYPE_CODE[:system_user])
      expect(agent.user.ai_agent?).to be true
    end

    it 'returns false when user_role is system_user but agent_type is default' do
      agent = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: 1, role: 1 })
      agent.user.update!(user_role: User::USER_TYPE_CODE[:system_user])
      expect(agent.user.ai_agent?).to be false
    end

    it 'returns false for a regular agent' do
      agent = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: 1, role: 1 })
      expect(agent.user.ai_agent?).to be false
    end

    it 'returns false when user_role is not system_user even if agent_type is ai_agent' do
      agent = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: 1, role: 1 })
      agent.update!(agent_type: :ai_agent)
      agent.user.update_column(:user_role, nil)
      expect(agent.user.ai_agent?).to be false
    end

    it 'returns false when user_role is system_user but agent is nil' do
      agent = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: 1, role: 1 })
      agent.user.update!(user_role: User::USER_TYPE_CODE[:system_user])
      allow(agent.user).to receive(:agent).and_return(nil)
      expect(agent.user.ai_agent?).to be false
    end
  end

  describe '.ai_agents' do
    it 'returns only users with system_user role and ai_agent agent_type' do
      ai_agent = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: 1, role: 1 })
      ai_agent.update!(agent_type: :ai_agent)
      ai_agent.user.update!(user_role: User::USER_TYPE_CODE[:system_user])

      regular_agent = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: 1, role: 1 })

      # Account#users applies User.users scope, which excludes system_user rows; ai_agents must be queried without that scope.
      result = User.where(account_id: @account.id).ai_agents
      expect(result).to include(ai_agent.user)
      expect(result).not_to include(regular_agent.user)
    end
  end

  context "Analytics User deletion scenarios" do
    it "deactivate agent should transfer all reports and then remove user from analytics when to_user_id chosen" do
      admin_role_id = @account.roles.find_by(name: 'Account Admin').id
      agent1 = add_agent(@account, role_ids: [admin_role_id])
      agent1.save
      agent2 = add_agent(@account, role_ids: [admin_role_id])
      agent2.save
      Sidekiq::Testing.fake! do
        agent1.set_report_transfer_options({to_user_id: agent2.id, report_count_failed: false})
        agent1.deactivate_agent!
        expect(Itil::AnalyticReports::ReportsTransferAndUserDeletion.jobs.size).to be_eql(1)
        expect(agent1.deleted?).to be_truthy
      end
    end

    it "deactivate agent should restrict analytics reports transfer and user deletion when report count api failed" do
      admin_role_id = @account.roles.find_by(name: 'Account Admin').id
      agent1 = add_agent(@account, role_ids: [admin_role_id])
      agent1.save
      agent2 = add_agent(@account, role_ids: [admin_role_id])
      agent2.save
      Sidekiq::Testing.fake! do
        agent1.set_report_transfer_options({to_user_id: nil, report_count_failed: true})
        agent1.deactivate_agent!
        expect(Itil::AnalyticReports::ReportsTransferAndUserDeletion.jobs.size).to be_eql(0)
        expect(Itil::AnalyticReports::UserDeletion.jobs.size).to be_eql(0)
        expect(agent1.deleted?).to be_truthy
      end
    end

    it "deactive agent should only remove user from analytics when to_user_id is not chosen" do
      admin_role_id = @account.roles.find_by(name: 'Account Admin').id
      agent = add_agent(@account, role_ids: [admin_role_id])
      agent.save
      Sidekiq::Testing.fake! do
        agent.deactivate_agent!
        expect(Itil::AnalyticReports::UserDeletion.jobs.size).to be_eql(1)
        expect(agent.deleted?).to be_truthy
      end
    end

    it "Not deactivated user should not be deleted from analytics" do
      admin_role_id = @account.roles.find_by(name: 'Account Admin').id
      agent = add_agent(@account, role_ids: [admin_role_id])
      agent.save
      Sidekiq::Testing.fake! do
        allow(agent).to receive(:deleted?).and_return(false)
        agent.deactivate_agent!
        expect(Itil::AnalyticReports::UserDeletion.jobs.size).to be_eql(0)
      end
    end
  end

  context 'Update associated asset indices on user update' do

    it 'should enqueue job to update user asset indices when observed attributes of requester is changed' do
      test_user = add_new_user(@account)
      create_config_item({user_id: test_user.id, ci_type_id: Cmdb::CiType.services.id})
      Sidekiq::Testing.fake! do
        test_user.update(name: "updated_name_#{Time.zone.now.to_i}", email: 'test123@outlook.com')
        expect(UpdateAssociatedEsDocs.jobs.size).to be_eql(1)
        job_args = UpdateAssociatedEsDocs.jobs.last['args'][0].except('current_user_id')
        expect(job_args).to eq({'base_class_name' => 'User', 'base_object_id' => test_user.id, 'associations' => %w(config_items managed_config_items)})
      end
    end

    it 'should enqueue job to update managed asset indices when observed attributes of agent is changed' do
      test_agent = add_agent(@account, role_ids: [@account.roles.find_by(name: 'Account Admin').id])
      create_config_item({agent_id: test_agent.id, ci_type_id: Cmdb::CiType.services.id})
      Sidekiq::Testing.fake! do
        test_agent.update(string_uc02: "updated_last_name_#{Time.zone.now.to_i}")
        expect(UpdateAssociatedEsDocs.jobs.size).to be_eql(1)
        job_args = UpdateAssociatedEsDocs.jobs.last['args'][0].except('current_user_id')
        expect(job_args).to eq({'base_class_name' => 'User', 'base_object_id' => test_agent.id, 'associations' => %w(config_items managed_config_items)})
      end
    end

    it 'should not enqueue update asset indices job when observed attributes of user is not changed' do
      test_user = add_new_user(@account)
      Sidekiq::Testing.fake! do
        test_user.update(job_title: 'manager')
        expect(UpdateAssociatedEsDocs.jobs.size).to be_eql(0)
      end
    end

  end
end
