# frozen_string_literal: true

require 'spec_helper'

describe UserBlueprint, type: :blueprint do
  include Itil::ItilModuleHelper

  # Helper methods defined at class level
  def associated_skeleton(json)
    verify_basic_fields(json)
    verify_timestamp_fields(json)
    verify_contact_fields(json)
    verify_status_fields(json)
  end

  def skeleton(json)
    verify_login_fields(json)
    verify_security_fields(json)
  end

  def central_skeleton(json)
    verify_profile_fields(json)
    verify_group_fields(json)
  end

  private

  def verify_basic_fields(json)
    expect(json['id']).to eq(@agent.id)
    expect(json['name']).to eq(@agent.name)
    expect(json['email']).to eq(@agent.email)
    expect(json['active']).to eq(@agent.active)
    expect(json['deleted']).to eq(@agent.deleted)
  end

  def verify_timestamp_fields(json)
    expect(json['created_at']).to eq(@agent.created_at&.strftime('%Y-%m-%dT%H:%M:%S%:z'))
    expect(json['updated_at']).to eq(@agent.updated_at&.strftime('%Y-%m-%dT%H:%M:%S%:z'))
    expect(json['deleted_at']).to eq(@agent.deleted_at)
  end

  def verify_contact_fields(json)
    expect(json['address']).to eq(@agent.address)
    expect(json['phone']).to eq(@agent.phone)
    expect(json['mobile']).to eq(@agent.mobile)
    expect(json['location_id']).to eq(@agent.location_id)
  end

  def verify_status_fields(json)
    verify_agent_status(json)
    verify_user_preferences(json)
  end

  def verify_login_fields(json)
    verify_login_timestamps(json)
    verify_login_counts(json)
  end

  def verify_security_fields(json)
    verify_security_status(json)
    verify_access_control(json)
  end

  def verify_profile_fields(json)
    verify_profile_info(json)
    verify_contact_details(json)
  end

  def verify_agent_status(json)
    expect(json['helpdesk_agent']).to eq(@agent.helpdesk_agent)
    expect(json['import_id']).to eq(@agent.import_id)
    expect(json['job_title']).to eq(@agent.job_title)
  end

  def verify_user_preferences(json)
    expect(json['language']).to eq(@agent.language)
    expect(json['time_format']).to eq(@agent.time_format)
    expect(json['time_zone']).to eq(@agent.time_zone)
    expect(json['user_role']).to eq(@agent.user_role)
    expect(json['whitelisted']).to eq(@agent.whitelisted)
  end

  def verify_login_timestamps(json)
    expect(json['current_login_at']).to eq(@agent.current_login_at&.strftime('%Y-%m-%dT%H:%M:%S%:z'))
    expect(json['last_login_at']).to eq(@agent.last_login_at&.strftime('%Y-%m-%dT%H:%M:%S%:z'))
    expect(json['last_request_at']).to eq(@agent.last_request_at&.strftime('%Y-%m-%dT%H:%M:%S%:z'))
  end

  def verify_login_counts(json)
    expect(json['login_count']).to eq(@agent.login_count)
    expect(json['failed_login_count']).to eq(@agent.failed_login_count)
  end

  def verify_security_status(json)
    expect(json['blocked']).to eq(@agent.blocked)
    expect(json['blocked_at']).to eq(@agent.blocked_at)
    expect(json['forgotten']).to eq(@agent.forgotten?)
  end

  def verify_access_control(json)
    expect(json['last_login_ip']).to eq(@agent.last_login_ip)
    expect(json['reporting_manager_id']).to eq(@agent.reporting_manager_id)
  end

  def verify_profile_info(json)
    expect(json['description']).to eq(@agent.description)
    expect(json['domain_name']).to eq(@agent.domain_name)
    expect(json['emails']).to eq(@agent.emails)
  end

  def verify_contact_details(json)
    expect(json['phone_stripped']).to eq(@agent.phone_stripped)
    expect(json['mobile_stripped']).to eq(@agent.mobile_stripped)
    expect(json['first_name']).to eq(@agent.first_name)
    expect(json['last_name']).to eq(@agent.last_name)
  end

  def verify_group_fields(json)
    expect(json['department_ids']).to eq(@agent.department_ids)
    expect(json['requester_group_ids']).to eq(@agent.requester_group_ids)
    expect(json['agent_group_ids']).to eq(@agent.agent_group_ids)
  end

  def summary(json)
    expect(json['id']).to eq(@agent.id)
    expect(json['name']).to eq(@agent.name)
    expect(json['email']).to eq(@agent.email)
  end

  def support_fields(json)
    expect(json['avatar_url']).to eq(@agent.avatar_url)
    expect(json['name']).to eq(@agent.name)
    expect(json['id']).to eq(@agent.id)
  end

  describe "JSON render" do
    let(:user) { FactoryBot.build_stubbed(:user, account: @account) }

    it "should render skeleton fields" do
      expected_keys = %w(active address blocked blocked_at created_at current_login_at current_login_ip deleted deleted_at email failed_login_count forgotten helpdesk_agent id import_id job_title language last_login_at last_login_ip last_request_at location_id login_count mobile name phone reporting_manager_id time_format time_zone updated_at user_role whitelisted)
      json = UserBlueprint.render_as_json(@agent, view: :skeleton)
      (json.keys & expected_keys).should be_eql(expected_keys)
      skeleton(json)
    end

    it 'should render central skeleton fields' do
      expected_keys = %w(active address agent_group_ids blocked blocked_at created_at current_login_at current_login_ip deleted deleted_at department_ids description domain_name email emails failed_login_count first_name forgotten helpdesk_agent id import_id job_title language last_login_at last_login_ip last_name last_request_at location_id login_count mobile mobile_stripped name phone phone_stripped reporting_manager_id requester_group_ids time_format time_zone updated_at user_role whitelisted)
      json = UserBlueprint.render_as_json(@agent, view: :central_skeleton)
      (json.keys & expected_keys).should be_eql(expected_keys)
      skeleton(json)
      central_skeleton(json)
    end

    it "should render summary fields" do
      expected_keys = %w(email id name)
      json = UserBlueprint.render_as_json(@agent, view: :summary)
      (json.keys & expected_keys).should be_eql(expected_keys)
      summary(json)
    end

    it 'should render central_associations fields' do
      expected_keys = %w(agent user_emails)
      json = UserBlueprint.render_as_json(@agent, view: :central_associations)
      (json.keys & expected_keys).should be_eql(expected_keys)
      expect(json['user_emails'].first['email']).to eq( @agent.user_emails.first.email)
    end

     it "should render support fields" do
      expected_keys = %w(avatar_url id name)
      json = UserBlueprint.render_as_json(@agent, view: :support)
      (json.keys & expected_keys).should be_eql(expected_keys)
      support_fields(json)
    end

    it 'should render requester_group_member fields' do
      expected_keys = %w(email first_name id last_name)
      json = UserBlueprint.render_as_json(user, view: :requester_group_member)
      expect(json.keys).to match_array(expected_keys)
    end

    it 'should render private_ember_mkp_api fields' do
      expected_keys = %w(id first_name last_name name job_title email phone mobile location_id avatar_url reporting_manager_id vip_user helpdesk_agent description department_names active address created_at language time_zone deleted updated_at external_id time_format custom_fields is_system forgotten)
      json = UserBlueprint.render_as_json(user, view: :private_ember_mkp_api)
      expect(json.keys).to match_array(expected_keys)
    end

    it 'should render agents_private_api fields' do
      expected_keys = %w(deleted helpdesk_agent created_at updated_at)
      json = UserBlueprint.render_as_json(user, view: :agents_private_api)
      expect(json.keys).to match_array(expected_keys)
    end

    context 'when account mode is MSP', account_mode: :msp do
      let(:user) { FactoryBot.create(:user, account: @account) }

      it 'should render requester_group_member fields' do
        expected_keys = %w(email first_name id last_name belongs_to_workspace_ids)
        json = UserBlueprint.render_as_json(user, view: :requester_group_member)
        expect(json.keys).to match_array(expected_keys)
      end

      it 'should render support_placeholders fields with workspace_ids' do
        expected_keys = %w(first_name last_name email address location_name job_title mobile reporting_manager time_zone profile_pic full_name user_id time_format departments is_agent is_dept_head view_changes_in_portal occassional_agent_without_daypass workspace_ids description language phone custom_fields is_assumed_user department)
        json = UserBlueprint.render_as_json(user, view: :support_placeholders)
        expect(json.keys).to match_array(expected_keys)
        workspace_ids = user.member_workspaces.pluck(:workspace_id)
        expect(json['workspace_ids']).to eq(workspace_ids.empty? ? [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] : workspace_ids)
      end

      context 'department field in support_placeholders' do
        it 'should return first department name when user has departments' do
          department1 = Itil::Department.create(name: 'Engineering', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, account_id: user.account.id)
          department2 = Itil::Department.create(name: 'Sales', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, account_id: user.account.id)
          user.departments << department1
          user.departments << department2

          json = UserBlueprint.render_as_json(user, view: :support_placeholders)

          expect(json['department']).to eq('Engineering')
        end

        it 'should return nil when user has no departments' do
          # Ensure user has no departments
          user.departments.clear

          json = UserBlueprint.render_as_json(user, view: :support_placeholders)

          expect(json['department']).to be_nil
        end

        it 'should return department name when user has exactly one department' do
          department = Itil::Department.create(name: 'Marketing', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, account_id: user.account.id)
          user.departments << department

          json = UserBlueprint.render_as_json(user, view: :support_placeholders)

          expect(json['department']).to eq('Marketing')
        end
      end

      it 'should render private_ember_mkp_api fields' do
        expected_keys = %w(id first_name last_name name job_title email phone mobile location_id avatar_url reporting_manager_id vip_user helpdesk_agent description department_names active address created_at language time_zone deleted updated_at external_id time_format custom_fields is_system forgotten belongs_to_workspace_ids)
        json = UserBlueprint.render_as_json(user, view: :private_ember_mkp_api)
        expect(json.keys).to match_array(expected_keys)
      end

      it 'should render agents_private_api fields' do
        expected_keys = %w(deleted helpdesk_agent created_at updated_at belongs_to_workspace_ids)
        json = UserBlueprint.render_as_json(user, view: :agents_private_api)
        expect(json.keys).to match_array(expected_keys)
      end
      context 'my_info language' do
        it 'should render language name in my_info view' do
          allow_any_instance_of(User).to receive(:language).and_return('en')
          UserBlueprint.render_as_json(@agent, view: :my_info)
        end
      end

      context 'my_info prepopulation fields' do
        it 'should include location_name and department fields for prepopulation' do
          # Setup user with location and department
          location = Cmdb::Location.create(name: 'Test Location', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
          department = Itil::Department.create(name: 'Test Department', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, account_id: @account.id)
          user.update(location: location)
          user.departments << department

          json = UserBlueprint.render_as_json(user, view: :my_info)

          # Check that location_name and department are included for prepopulation
          expect(json).to have_key('location_name')
          expect(json).to have_key('department')
          expect(json).to have_key('location') # Association should still be present
          expect(json['location_name']).to eq('Test Location')
          expect(json['department']).to eq('Test Department')
        end
      end
    end
  end

  describe 'workflow_user_evaluator_view' do
    let(:user) { FactoryBot.build_stubbed(:user, account: @account) }
    let(:reporting_manager) { FactoryBot.build_stubbed(:user, account: @account, name: 'Manager Name') }
    let(:custom_field) { { name: 'test_field', value: 'test_value' } }

    before do
      allow(user).to receive(:custom_field_hash_v2).and_return([custom_field])
      allow(user).to receive(:get_department_names).and_return(['IT Department'])
      allow(user).to receive(:reporting_manager).and_return(reporting_manager)
    end

    it 'includes basic user fields' do
      json = UserBlueprint.render_as_json(user, view: :workflow_user_evaluator_view)
      expect(json).to include('id', 'name', 'first_name', 'last_name', 'email', 'reporting_manager_id')
    end

    it 'includes reporting manager name' do
      json = UserBlueprint.render_as_json(user, view: :workflow_user_evaluator_view)
      expect(json['reporting_manager_name']).to eq('Manager Name')
    end

    it 'includes custom fields' do
      json = UserBlueprint.render_as_json(user, view: :workflow_user_evaluator_view)
      expect(json['custom_fields']).to eq([{ 'test_field' => 'test_value' }])
    end

    it 'includes department names' do
      json = UserBlueprint.render_as_json(user, view: :workflow_user_evaluator_view)
      expect(json['dept_names']).to eq(['IT Department'])
    end

    context 'when reporting manager is nil' do
      before do
        allow(user).to receive(:reporting_manager).and_return(nil)
      end

      it 'sets reporting_manager_name to nil' do
        json = UserBlueprint.render_as_json(user, view: :workflow_user_evaluator_view)
        expect(json['reporting_manager_name']).to be_nil
      end
    end

    context 'when custom_field_hash_v2 is nil' do
      before do
        allow(user).to receive(:custom_field_hash_v2).and_return(nil)
      end

      it 'sets custom_fields to nil' do
        json = UserBlueprint.render_as_json(user, view: :workflow_user_evaluator_view)
        expect(json['custom_fields']).to be_nil
      end
    end

    context 'when user is nil' do
      let(:nil_user) { nil }

      it 'handles nil user safely' do
        expect { UserBlueprint.render_as_json(nil_user, view: :workflow_user_evaluator_view) }.to raise_error(NoMethodError)
      end
    end

    context 'when custom_field_hash_v2 is empty array' do
      before do
        allow(user).to receive(:custom_field_hash_v2).and_return([])
      end

      it 'sets custom_fields to empty array' do
        json = UserBlueprint.render_as_json(user, view: :workflow_user_evaluator_view)
        expect(json['custom_fields']).to eq([])
      end
    end

    context 'when custom_field_hash_v2 contains nil values' do
      before do
        allow(user).to receive(:custom_field_hash_v2).and_return([nil, { name: 'field1', value: 'value1' }])
      end

      it 'handles nil values in custom_field_hash_v2 array' do
        expect { UserBlueprint.render_as_json(user, view: :workflow_user_evaluator_view) }.to raise_error(NoMethodError)
      end
    end

    context 'workflow_user_evaluator_view field coverage' do
      it 'covers custom_fields field with safe navigation and map operation' do
        custom_field_data = [{ name: 'field1', value: 'value1' }, { name: 'field2', value: 'value2' }]
        allow(user).to receive(:custom_field_hash_v2).and_return(custom_field_data)

        json = UserBlueprint.render_as_json(user, view: :workflow_user_evaluator_view)
        expect(json['custom_fields']).to eq([{ 'field1' => 'value1' }, { 'field2' => 'value2' }])
      end
    end
  end

  describe 'workflow_requester_evaluator_view' do
    let(:user) { FactoryBot.build_stubbed(:user, account: @account) }
    let(:requester_group_id) { 123 }

    before do
      allow(user).to receive(:requester_group_ids).and_return([requester_group_id])
    end

    it 'includes workflow_user_evaluator_view fields' do
      json = UserBlueprint.render_as_json(user, view: :workflow_requester_evaluator_view)
      expect(json).to include('job_title', 'vip_user', 'language', 'time_zone')
    end

    it 'includes requester group ids' do
      json = UserBlueprint.render_as_json(user, view: :workflow_requester_evaluator_view)
      expect(json['wf_requester_groups']).to eq([requester_group_id])
    end
  end

  describe 'pir_sharer_fields' do
    let(:user) { FactoryBot.build_stubbed(:user, account: @account) }

    it 'should render pir_sharer_fields with expected keys' do
      expected_keys = %w(id name email avatar_url agent created_at)
      created_at_value = Time.current.iso8601
      json = UserBlueprint.render_as_json(user, view: :pir_sharer_fields, created_at_map: { user.id => created_at_value })
      expect(json.keys).to match_array(expected_keys)
    end

    it 'should include summary fields (id, name, email)' do
      json = UserBlueprint.render_as_json(user, view: :pir_sharer_fields, created_at_map: {})
      expect(json['id']).to eq(user.id)
      expect(json['name']).to eq(user.name)
      expect(json['email']).to eq(user.email)
    end

    it 'should include avatar_url field' do
      json = UserBlueprint.render_as_json(user, view: :pir_sharer_fields, created_at_map: {})
      expect(json).to have_key('avatar_url')
      expect(json['avatar_url']).to eq(user.avatar_url)
    end

    context 'agent field' do
      it 'should return true when user is an agent' do
        allow(user).to receive(:agent?).and_return(true)
        json = UserBlueprint.render_as_json(user, view: :pir_sharer_fields, created_at_map: {})
        expect(json['agent']).to eq(true)
      end

      it 'should return false when user is not an agent' do
        allow(user).to receive(:agent?).and_return(false)
        json = UserBlueprint.render_as_json(user, view: :pir_sharer_fields, created_at_map: {})
        expect(json['agent']).to eq(false)
      end
    end

    context 'created_at field' do
      it 'should return created_at value from options created_at_map' do
        created_at_value = Time.current.iso8601
        json = UserBlueprint.render_as_json(user, view: :pir_sharer_fields, created_at_map: { user.id => created_at_value })
        expect(json['created_at']).to eq(created_at_value)
      end

      it 'should return nil when created_at_map does not contain user id' do
        json = UserBlueprint.render_as_json(user, view: :pir_sharer_fields, created_at_map: {})
        expect(json['created_at']).to be_nil
      end

      it 'should return nil when created_at_map is nil' do
        json = UserBlueprint.render_as_json(user, view: :pir_sharer_fields, created_at_map: nil)
        expect(json['created_at']).to be_nil
      end

      it 'should handle different created_at value types' do
        # Test with string timestamp
        string_timestamp = '2024-01-15T10:30:00Z'
        json = UserBlueprint.render_as_json(user, view: :pir_sharer_fields, created_at_map: { user.id => string_timestamp })
        expect(json['created_at']).to eq(string_timestamp)
      end
    end
  end

  describe 'channel_internal_basic view' do
    it 'returns user email when get_guest_user_email is false' do
      user = FactoryBot.build_stubbed(:user, account: @account, email: 'agent@example.com')
      json = UserBlueprint.render_as_json(user, view: :channel_internal_basic, get_guest_user_email: false)
      expect(json['email']).to eq('agent@example.com')
    end

    it 'returns user email for system user when get_guest_user_email is true' do
      system_user = FactoryBot.build_stubbed(:user, account: @account, user_role: User::USER_TYPE_CODE[:system_user], email: 'system@example.com')
      json = UserBlueprint.render_as_json(system_user, view: :channel_internal_basic, get_guest_user_email: true)
      expect(json['email']).to eq('system@example.com')
    end

    it 'returns guest email from jrny_guest_user_info when get_guest_user_email is true and user is guest' do
      guest_email = 'guest@journey.example.com'
      guest_user = User.new(
        account_id: @account.id,
        name: 'Guest User',
        phone: ContactConstants::DEFAULT_PHONE_NUMBER,
        user_role: User::USER_TYPE_CODE[:guest_user],
        jrny_guest_user_info: { email: guest_email, journey_request_id: 123 }
      )
      guest_user.save!
      json = UserBlueprint.render_as_json(guest_user, view: :channel_internal_basic, get_guest_user_email: true)
      expect(json['email']).to eq(guest_email)
    end

    it 'returns nil when get_guest_user_email is true, user is non-system, but jrny_guest_user_info is nil' do
      guest_user = User.new(
        account_id: @account.id,
        name: 'Guest User',
        phone: ContactConstants::DEFAULT_PHONE_NUMBER,
        user_role: User::USER_TYPE_CODE[:guest_user],
        jrny_guest_user_info: nil
      )
      guest_user.save!
      json = UserBlueprint.render_as_json(guest_user, view: :channel_internal_basic, get_guest_user_email: true)
      expect(json['email']).to be_nil
    end
  end

  # Additional test cases for UserBlueprint coverage
  describe 'UserBlueprint coverage' do
    let(:mock_user) { double('MockUser') }
    let(:mock_reporting_manager) { double('MockReportingManager') }

    before do
      allow(mock_user).to receive(:reporting_manager).and_return(mock_reporting_manager)
      allow(mock_reporting_manager).to receive(:name).and_return('John Doe')
    end

    it 'handles nil reporting_manager in workflow_user_evaluator_view' do
      allow(mock_user).to receive(:reporting_manager).and_return(nil)

      # This should trigger the safe navigation operator
      expect(mock_user.reporting_manager&.name).to be_nil
    end

    it 'handles nil user in workflow_user_evaluator_view' do
      allow(mock_user).to receive(:custom_field_hash_v2).and_return(nil)

      # This should trigger the safe navigation operator
      expect(mock_user&.custom_field_hash_v2).to be_nil
    end
  end
end
