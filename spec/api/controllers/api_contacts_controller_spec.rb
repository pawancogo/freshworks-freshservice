require 'spec_helper'
require_relative("../../../spec/spec_helper")
RSpec.describe ApiContactsController, type: :controller, v2_controller: true do
  include UsersTestHelper
  include ControllerTestHelper
  include JsonPattern
  include DepartmentsTestHelper
  include WorkloadHelper
  include ContactFieldsHelper
  include ApiUsersTestHelper
  include ClientHelper
  include WorkspaceHelper

  before do
    setup
  end
  before_all do
    @account.reload
    @account.save
  end
  def wrap_cname(params)
    { :api_contact => params }
  end
  def get_user
    @account.all_contacts.where(:deleted => false, :blocked => false, :delta => true).first
  end
  def get_user_with_email
    @account.all_contacts.where("email is not null and deleted is false and blocked is false and delta is true").first
  end
  def get_user_with_other_emails
    @account.user_emails.group(:user_id).having("count(user_id) > 1").first.user
  end
  def get_user_with_single_email
    @account.user_emails.group(:user_id).having("count(user_id) = 1").last.user
  end

  context 'view_agents cases' do
    it 'show without view_agents privilege' do
      login_as(get_admin)
      test_user = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      allow_any_instance_of(User).to receive(:privilege?).with(:view_agents).and_return(false)
      get(:show, params: construct_params({ id: test_user.id })[:params])
      assert_response(403)
    end

    it 'index without view_agents privilege' do
      login_as(get_admin)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:view_agents).and_return(false)
      get(:index, params: controller_params(include_agents: true)[:params])
      assert_response(403)
    end

    it 'show with view_agents privilege' do
      login_as(get_admin)
      test_user = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      get(:show, params: construct_params({ id: test_user.id })[:params])
      assert_response(200)
    end
  end

  it "update throw validation error when secondary emails format is incorrect" do
    sample_user = get_user_with_email
    put(:update, construct_params({ :id => sample_user.id }, :secondary_emails => [[{}]]))
    assert_response(400)
    match_json([bad_request_error_pattern_with_nested_field('secondary_emails', '[0]', "It should be in the 'valid email address' format", code: :invalid_format)])
  end

  it "update contact with email and other emails" do
    sample_user = get_user
    params_hash = { :email => nil, :phone => "1234567890" }
    sample_user.update(params_hash)
    sample_user.user_emails = []
    email = (("sample_b_" + Time.zone.now.to_i.to_s) + "@sampledomain.com")
    email_array = [Faker::Internet.email, Faker::Internet.email, Faker::Internet.email, Faker::Internet.email]
    put(:update, construct_params({ :id => sample_user.id }, :primary_email => email, :secondary_emails => email_array))
    assert_response(200)
    sample_user.reload
    expect((sample_user.email = email)).to be_truthy
    expect((sample_user.primary_email.email = email)).to be_truthy
    expect((email_array.sort == other_emails_for_test(sample_user).sort)).to be_truthy
  end

  it "update contact with other emails" do
    add_new_user(@account, :name => Faker::Lorem.characters(number: 15), :email => (("sample_a_" + Time.zone.now.to_i.to_s) + "@sampledomain.com"))
    sample_user = User.last
    email_array = [Faker::Internet.email, Faker::Internet.email, Faker::Internet.email, Faker::Internet.email]
    put(:update, construct_params({ :id => sample_user.id }, :secondary_emails => email_array))
    assert_response(200)
    expect((email_array.sort == other_emails_for_test(sample_user).sort)).to be_truthy
  end

  it "update contact with other emails without primary email" do
    sample_user = add_new_user(@account, :name => Faker::Lorem.characters(number: 15), :phone => "9948592049")
    sample_user.update(:email => nil)
    email_array = [Faker::Internet.email, Faker::Internet.email, Faker::Internet.email, Faker::Internet.email]
    put(:update, construct_params({ :id => sample_user.id }, :secondary_emails => email_array))
    assert_response(400)
    match_json([bad_request_error_pattern("primary_email", :conditional_not_blank, :child => "secondary_emails")])
  end

  it "update contact with primary and other emails with new set of primary and other emails" do
    add_new_user(@account, :name => Faker::Lorem.characters(number: 15), :email => (("sample_b_" + Time.zone.now.to_i.to_s) + "@sampledomain.com"))
    sample_user = User.last
    email = Faker::Internet.email
    email_array = [Faker::Internet.email, Faker::Internet.email]
    put(:update, construct_params({ :id => sample_user.id }, :primary_email => email, :secondary_emails => email_array))
    assert_response(200)
    expect((sample_user.reload.email == email)).to be_truthy
    expect((email_array.sort == other_emails_for_test(sample_user).sort)).to be_truthy
  end

  it "update contact with primary and other emails with new set of other emails" do
    add_new_user(@account, :name => Faker::Lorem.characters(number: 15), :email => (("sample_c_" + Time.zone.now.to_i.to_s) + "@sampledomain.com"))
    sample_user = User.last
    email_array = [Faker::Internet.email, Faker::Internet.email]
    put(:update, construct_params({ :id => sample_user.id }, :secondary_emails => email_array))
    assert_response(200)
    expect((email_array.sort == other_emails_for_test(sample_user).sort)).to be_truthy
  end

  it "update contact with new primary email and secondary email as current primary" do
    primary_email = (("sample_c_" + Time.zone.now.to_i.to_s) + "@sampledomain.com")
    add_new_user(@account, :name => Faker::Lorem.characters(number: 15), :email => primary_email)
    sample_user = User.last
    new_primary_email = (("updated_sample" + Time.zone.now.to_i.to_s) + "@sampledomain.com")
    email_array = [primary_email]
    put(:update, construct_params({ :id => sample_user.id }, :primary_email => new_primary_email, :secondary_emails => email_array))
    sample_user.reload
    assert_response(200)
    expect((email_array.sort == other_emails_for_test(sample_user).sort)).to be_truthy
    expect((new_primary_email == sample_user.primary_email.email)).to be_truthy
    expect((new_primary_email == sample_user.email)).to be_truthy
  end

  it "update contact with primary and other emails by selecting new primary email from other emails case 1" do
    add_new_user(@account, :name => Faker::Lorem.characters(number: 15), :email => (("sample_d_" + Time.zone.now.to_i.to_s) + "@sampledomain.com"))
    sample_user = User.last
    email_e = (("sample_e_" + Time.zone.now.to_i.to_s) + "@sampledomain.com")
    email_f = (("sample_f_" + Time.zone.now.to_i.to_s) + "@sampledomain.com")
    add_user_email(sample_user, email_e)
    add_user_email(sample_user, email_f)
    email_array = [email_f]
    put(:update, construct_params({ :id => sample_user.id }, :primary_email => email_e, :secondary_emails => email_array))
    sample_user.reload
    assert_response(200)
    expect(sample_user.email == email_e).to be_truthy
    expect((sample_user.secondary_emails.split(", ") == email_array)).to be_truthy
    expect(sample_user.primary_email.email == email_e).to be_truthy
  end
  it "update contact with primary and other emails by selecting new primary email from other emails case 2" do
    sample_user = add_new_user(@account, :name => Faker::Name.name, :email => (("sample_f1_" + Time.zone.now.to_i.to_s) + "@sampledomain.com"))
    email_g = (("sample_g_" + Time.zone.now.to_i.to_s) + "@sampledomain.com")
    add_user_email(sample_user, email_g)
    put(:update, construct_params({ :id => sample_user.id }, :primary_email => email_g, :secondary_emails => ([])))
    assert_response(200)
    sample_user.reload
    expect(sample_user.email == email_g).to be_truthy
    expect(sample_user.primary_email.email == email_g).to be_truthy
    expect(sample_user.secondary_emails.split(", ") == []).to be_truthy
  end

  it "update delete other emails from contact having primary and other emails" do
    add_new_user(@account, :name => Faker::Lorem.characters(number: 15), :email => (("sample_h_" + Time.zone.now.to_i.to_s) + "@sampledomain.com"))
    sample_user = User.last
    email_i = (("sample_i_" + Time.zone.now.to_i.to_s) + "@sampledomain.com")
    add_user_email(sample_user, email_i)
    sample_user.reload
    put(:update, construct_params({ :id => sample_user.id }, :secondary_emails => ([])))
    assert_response(200)
    expect(other_emails_for_test(sample_user).blank?).to(eq(true))
  end
  context 'API validation for sandbox' do
    it 'should render 403 for forbidden actions in sandbox' do
      current_instance = Account.current.current_instance || FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed' })
      user = add_new_user(@account, name: Faker::Name.name,
                                    email: "sample_rm_p1_#{Time.zone.now.to_i.to_s}@sampledomain.com")
      # sandbox account
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(true)
      delete(:destroy, params: construct_params({ id: user.id })[:params])
      expect(response.status).to eq(403)

      # im cloned account
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
      allow_any_instance_of(Account).to receive(:current_instance).and_return(current_instance)
      allow(current_instance).to receive(:cloned?).and_return(true)
      delete(:destroy, params: construct_params({ id: user.id })[:params])
      expect(response.status).to eq(403)

      # Prod account without cloned instance entry
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
      allow_any_instance_of(Account).to receive(:current_instance).and_return(nil)
      delete(:destroy, params: construct_params({ id: user.id })[:params])
      expect(response.status).to eq(204)
    end

    it 'should perform action in prod account' do
      user = add_new_user(@account, name: Faker::Name.name,
                                     email: "sample_rm_p1_#{Time.zone.now.to_i.to_s}@sampledomain.com")
      delete(:destroy, params: construct_params({ id: user.id })[:params])
      expect(response.status).to eq(204)
    end
  end

  it 'create user with department' do
    test_dept = (@account.departments.first or create_department)
    department_ids = [ test_dept.id ]
    params_hash = { first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email, department_ids: department_ids }
    post :create, params: construct_params({}, params_hash)[:params]
    expect((User.last.reload.department_ids == department_ids)).to be_truthy
    assert_response(201)
  end

  it 'create user with department' do
    allow_any_instance_of(described_class).to receive(:is_allowed_to_assume?).and_return(true)
    allow_any_instance_of(described_class).to receive(:is_assumed_user?).and_return(true)
    test_dept = (@account.departments.first or create_department)
    department_ids = [ test_dept.id ]
    params_hash = { first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email, department_ids: department_ids }
    post :create, params: construct_params({}, params_hash)[:params]
    expect((User.last.reload.department_ids == department_ids)).to be_truthy
    assert_response(201)
  end

  it 'create user without department' do
    params_hash = { first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email}
    post :create, params: construct_params({}, params_hash)[:params]
    assert_response(201)
  end

  it 'creates user with er_rbac_platform_integration flag enabled when user already mapped' do
    allow_any_instance_of(Account).to(receive(:er_rbac_platform_integration?).and_return(true))
    allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
    allow_any_instance_of(User).to(receive(:user_already_mapped_in_org?).and_return(true))

    freshid_user_mock = double('FreshidUser',
      id: 'freshid-123',
      uuid: 'freshid-uuid-123',
      email: 'test@example.com',
      first_name: 'Test',
      last_name: 'User',
      phone: nil,
      mobile: nil,
      time_zone: nil,
      timezone: nil,
      language: nil,
      locale: nil,
      job_title: nil,
      active?: true
    )
    allow(Freshid::V2::Models::User).to(receive(:find_by_email).and_return(freshid_user_mock))

    params_hash = { first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email}
    post :create, params: construct_params({}, params_hash)[:params]
    assert_response(201)
  end

  it 'should update user with department for an user with validating aliases' do
    test_dept = (@account.departments.first or create_department)
    department_ids = [ test_dept.id ]
    sample_user = User.where(helpdesk_agent: false).last
    allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
    allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
    allow_any_instance_of(User).to(receive(:update_freshid_user).and_return(true))
    allow_any_instance_of(User).to(receive(:validate_aliases).and_return(true))
    params_hash = { department_ids: department_ids, can_see_all_tickets_from_associated_departments: false }
    put :update, params: construct_params({ id: sample_user.id }, params_hash)[:params]
    expect((sample_user.reload.department_ids == department_ids)).to be_truthy
    assert_response(200)
  end

  it 'should update user with department for an user without alias flag' do
    test_dept = (@account.departments.first or create_department)
    department_ids = [ test_dept.id ]
    sample_user = User.where(helpdesk_agent: false).last
    sample_user.email = nil
    sample_user.save!(validate: false)
    allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
    allow_any_instance_of(User).to(receive(:update_freshid_user).and_return(false))
    allow_any_instance_of(User).to(receive(:update).and_return(true))
    params_hash = { department_ids: department_ids, can_see_all_tickets_from_associated_departments: false }
    put :update, params: construct_params({ id: sample_user.id }, params_hash)[:params]
    expect(sample_user.email).to be_nil
  end

  context 'Private fields access' do
    before_all do
      @account.reload
      @account.make_current
      @admin_user = get_admin
      admin_role = @admin_user.roles.where(role_type: Role::ROLE_TYPES[:admin]).first
      @accessible_field_group = UserFieldGroup.create!(label: 'accessible private group', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [admin_role.id], edit_access_role_ids: [admin_role.id])
      create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'requesters_accessible_field', editable_in_signup: 'true', user_field_group_id: @accessible_field_group.id))
      user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
      user_field_group2 = UserFieldGroup.create!(label: 'test fg public', visibility: UserFieldGroup::visibilities[:all_admins], view_access_role_ids: [], edit_access_role_ids: [])
      create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'requesters_index_private_field', editable_in_signup: 'true', user_field_group_id: user_field_group1.id))
      create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'requesters_index_public_field', editable_in_signup: 'true', user_field_group_id: user_field_group2.id))
    end

    def update_workspace_privileges(user)
      privilege_scope = {
        PRIVILEGES[:view_field_groups].to_s => [@accessible_field_group.id],
        PRIVILEGES[:edit_field_groups].to_s => [@accessible_field_group.id]
      }

      # Simulate workspace_privileges.privilege_scope entry to allow access to given field groups. In reality, this update happens via workers when user field group is updated
      global_ws_privilege = user.workspace_privileges.find_by(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      global_ws_privilege.privilege_scope = privilege_scope
      global_ws_privilege.save
    end

    it 'should return all field groups include private groups that the admin has access to' do
      update_workspace_privileges(@admin_user)
      field_groups = @account.user_field_groups.permissible(@admin_user)
      expect(field_groups.ids).to include(@accessible_field_group.id)
    end

    it 'should exclude non-viewable fields in requesters index when admin doesnt have neccessary role' do
      login_as(@admin_user)
      get(:index, params: controller_params[:params])
      assert_response(200)
      response_body = JSON.parse(response.body)['requesters']
      response_body.each do |item|
        expect(item['custom_fields'].key?('requesters_index_private_field')).to(eq(false))
        expect(item['custom_fields'].key?('requesters_index_public_field')).to(eq(true))
      end
    end

    it 'should get viewable contact fields of all requesters' do
      login_as(@admin_user)
      update_workspace_privileges(@admin_user)

      get(:index, params: controller_params[:params])
      assert_response(200)
      response_body = JSON.parse(response.body)['requesters']
      response_body.each do |item|
        expect(item['custom_fields'].key?('requesters_accessible_field')).to(eq(true))
      end
    end

    it 'should validate non-editable contact fields during requester create' do
      login_as(@admin_user)
      params = { first_name: Faker::Lorem.characters(number: 15), primary_email: Faker::Internet.email, language: 'en', custom_fields: ({ requesters_index_private_field: 'some_text' }) }
      post(:create, params: construct_params({}, params)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern('requesters_index_private_field', :invalid_field)])
    end

    it 'should successfully create new requester with values for editable contact fields' do
      login_as(@admin_user)
      update_workspace_privileges(@admin_user)
      allow_any_instance_of(ApiContactsController).to receive(:skip_mandatory_fields_validation?).and_return(true)
      params = { first_name: Faker::Lorem.characters(number: 15), primary_email: Faker::Internet.email, language: 'en', custom_fields: ({ requesters_accessible_field: 'some_text' }) }
      post(:create, params: construct_params({}, params)[:params])
      assert_response(201)
    end

    it 'should successfully create new requester with values for editable contact fields with skip_mandatory_fields_validation? as false' do
      login_as(@admin_user)
      update_workspace_privileges(@admin_user)
      allow_any_instance_of(ApiContactsController).to receive(:skip_mandatory_fields_validation?).and_return(false)
      params = { first_name: Faker::Lorem.characters(number: 15), primary_email: Faker::Internet.email, language: 'en', custom_fields: ({ requesters_accessible_field: 'some_text' }) }
      post(:create, params: construct_params({}, params)[:params])
      assert_response(201)
    end

    it 'should validate non-editable contact fields during requester update' do
      login_as(@admin_user)
      sample_user = get_user
      params_hash = { custom_fields: { requesters_index_private_field: 'some_text' } }
      put(:update, params: construct_params({ id: sample_user.id }, params_hash)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern('requesters_index_private_field', :invalid_field)])
    end

    it 'should successfully update requester with values for editable contact fields' do
      login_as(@admin_user)
      update_workspace_privileges(@admin_user)
      sample_user = get_user
      params_hash = { custom_fields: { requesters_accessible_field: 'some_text' } }
      put(:update, params: construct_params({ id: sample_user.id }, params_hash)[:params])
      assert_response(200)
      expect(sample_user.reload.cf_requesters_accessible_field).to eq('some_text')
    end

    context 'User CRUD ops with service object' do
      it 'create contact' do
        allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
        post :create, params: construct_params({}, first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email)[:params]
        assert_response(201)
        pattern = contact_pattern(User.last)
        pattern_changed = {}
        pattern_changed['requester'] = pattern
        match_json(pattern_changed)
      end

      it 'create contact without name' do
        post :create, params: construct_params({}, primary_email: Faker::Internet.email)[:params]
        match_json([bad_request_error_pattern('first_name', :missing_field, code: :missing_field)])
        assert_response(400)
      end

      it 'create contact without any contact detail' do
        post :create, params: construct_params({}, first_name: Faker::Lorem.characters(number: 10))[:params]
        match_json([bad_request_error_pattern('primary_email', :fill_a_mandatory_field, field_names: 'primary_email, work_phone_number, mobile_phone_number')])
        assert_response(400)
      end

      it 'create contact with existing email' do
        email = Faker::Internet.email
        add_new_user(@account, name: Faker::Lorem.characters(number: 15), email: email)
        post :create, params: construct_params({}, first_name: Faker::Lorem.characters(number: 15), primary_email: email)[:params]
        match_json([bad_request_error_pattern('primary_email', 'Email has already been taken')])
        assert_response(409)
      end

      it 'create contact with prohibited email' do
        allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
        post :create, params: construct_params({}, first_name: Faker::Name.name, primary_email: 'mailer-daemon@gmail.com')[:params]
        assert_response(201)
        pattern = contact_pattern(User.last)
        pattern_changed = {}
        pattern_changed['requester'] = pattern
        match_json(pattern_changed)
        expect(User.last.deleted).to be_truthy
      end

      it 'create contact with invalid language and timezone' do
        post :create, params: construct_params({}, first_name: Faker::Lorem.characters(number: 15), primary_email: Faker::Internet.email, language: Faker::Lorem.characters(number: 5), time_zone: Faker::Lorem.characters(number: 5))[:params]
        match_json([
                     bad_request_error_pattern('language', :not_included, list: I18n.available_locales.map(&:to_s).join(',')),
                     bad_request_error_pattern('time_zone', :not_included, list: ActiveSupport::TimeZone.all.map(&:name).join(','))
                   ])
        assert_response(400)
      end

      it 'create contact with dept associated changes privilege' do
        dept1 = @account.departments.first.id
        params = { first_name: Faker::Lorem.characters(number: 15), primary_email: Faker::Internet.email, department_ids: [dept1], can_see_all_changes_from_associated_departments: true, language: 'en' }
        post :create, params: construct_params({}, params)[:params]
        assert_response(201)
        sample_user = User.last
        expect(gl: Role.privileges_mask([:change_department_head]), all_g: '0', spec_g: '0', res: '0').to eq(sample_user.privileges_adv)
      end

      it 'create contact with custom fields' do
        allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
        create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'Department', editable_in_signup: 'true'))
        create_contact_field(cf_params(type: 'boolean', field_type: 'custom_checkbox', label: 'Sample check box', editable_in_signup: 'true'))
        create_contact_field(cf_params(type: 'boolean', field_type: 'custom_checkbox', label: 'Another check box', editable_in_signup: 'true'))
        create_contact_field(cf_params(type: 'date', field_type: 'custom_date', label: 'sample_date', editable_in_signup: 'true'))
        create_contact_field(cf_params(type: 'text', field_type: 'custom_dropdown', label: 'sample_dropdown', editable_in_signup: 'true'))
        created_dd_field = @account.contact_form.fields.find_by(name: 'cf_sample_dropdown')
        (1..3).each do |val|
          choice_val = created_dd_field.custom_field_choices.new(value: "Choice #{val}", position: val)
          choice_val.account_id = @account.id
          choice_val.save
        end
        post :create, params: construct_params({}, first_name: Faker::Lorem.characters(number: 15), primary_email: Faker::Internet.email, language: 'en', custom_fields: { 'department' => 'Sample Dept', 'sample_check_box' => true, 'another_check_box' => false, 'sample_date' => '2010-11-01', 'sample_dropdown' => 'Choice 1' })[:params]
        assert_response(201)
        expect(User.last.custom_field['cf_sample_check_box']).to be_truthy
        expect(User.last.custom_field['cf_another_check_box']).to be_falsey
        expect(User.last.custom_field['cf_department']).to eq('Sample Dept')
        expect(User.last.custom_field['cf_sample_date'].to_date).to eq(Date.parse('2010-11-01'))
        expect(User.last.custom_field['cf_sample_dropdown']).to eq('Choice 1')
        pattern = contact_pattern(User.last)
        pattern_changed = {}
        pattern_changed['requester'] = pattern
        match_json(pattern_changed)
      end

      it 'create contact with external id' do
        allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
        params = { first_name: Faker::Lorem.characters(number: 20), job_title: Faker::Lorem.characters(number: 20), primary_email: "#{Faker::Lorem.characters(number: 23)}@#{Faker::Lorem.characters(number: 20)}.com", external_id: Faker::Lorem.characters(number: 10) }
        post :create, params: construct_params({}, params)[:params]
        pattern = contact_pattern(User.last)
        pattern_changed = {}
        pattern_changed['requester'] = pattern
        match_json(pattern_changed)
        assert_response(201)
      end

      it 'create contact with invalid external id' do
        params = { first_name: Faker::Lorem.characters(number: 20), job_title: Faker::Lorem.characters(number: 20), primary_email: "#{Faker::Lorem.characters(number: 23)}@#{Faker::Lorem.characters(number: 20)}.com", external_id: [Faker::Lorem.characters(number: 10)] }
        post :create, params: construct_params({}, params)[:params]
        match_json([bad_request_error_pattern(:external_id, :datatype_mismatch, expected_data_type: 'String', prepend_msg: :input_received, given_data_type: Array)])
        assert_response(400)
      end

      it 'create contact with empty data' do
        allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
        email = Faker::Internet.email
        post :create, params: construct_params({}, first_name: Faker::Lorem.characters(number: 10), primary_email: email, last_name: '', job_title: '', work_phone_number: '', mobile_phone_number: '', background_information: '', address: '')[:params]
        pattern = contact_pattern(User.last)
        pattern_changed = {}
        pattern_changed['requester'] = pattern
        match_json(pattern_changed)
        assert_response(201)
      end

      it 'create user with new department names' do
        department_names = ['cs-1']
        params_hash = { first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email, department_names: department_names }
        post :create, params: construct_params({}, params_hash)[:params]
        expect(User.last.reload.department_names).to eq(department_names)
        assert_response(201)
      end

      it 'create user with existing department names' do
        test_dept = @account.departments.first || create_department
        department_names = [test_dept.name]
        params_hash = { first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email, department_names: department_names, can_see_all_tickets_from_associated_departments: true }
        post :create, params: construct_params({}, params_hash)[:params]
        expect(User.last.reload.department_names).to eq(department_names)
        assert_response(201)
      end

      it 'create user with existing department ids' do
        test_dept = @account.departments.first || create_department
        department_ids = [test_dept.id]
        params_hash = { first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email, department_ids: department_ids, can_see_all_tickets_from_associated_departments: true }
        post :create, params: construct_params({}, params_hash)[:params]
        expect(User.last.reload.department_ids).to eq(department_ids)
        assert_response(201)
      end

      it 'update user with new department names' do
        department_names = ['cs-2']
        sample_user = User.where(helpdesk_agent: false).last
        params_hash = { department_names: department_names, can_see_all_tickets_from_associated_departments: true }
        put :update, params: construct_params({ id: sample_user.id }, params_hash)[:params]
        expect(sample_user.reload.department_names).to eq(department_names)
        assert_response(200)
      end

      it 'update user with existing department names' do
        test_dept = @account.departments.first || create_department
        department_names = [test_dept.name]
        sample_user = User.where(helpdesk_agent: false).last
        params_hash = { department_names: department_names }
        put :update, params: construct_params({ id: sample_user.id }, params_hash)[:params]
        expect(sample_user.reload.department_names).to eq(department_names)
        assert_response(200)
      end

      it 'update user with existing department ids' do
        test_dept = @account.departments.first || create_department
        department_ids = [test_dept.id]
        sample_user = User.where(helpdesk_agent: false).last
        params_hash = { department_ids: department_ids }
        put :update, params: construct_params({ id: sample_user.id }, params_hash)[:params]
        expect(sample_user.reload.department_ids).to eq(department_ids)
        assert_response(200)
      end

      it 'create user with empty department names' do
        department_names = []
        params_hash = { first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email, department_names: department_names }
        post :create, params: construct_params({}, params_hash)[:params]
        expect(User.last.reload.department_names).to eq(department_names)
        assert_response(201)
      end

      it 'create with other emails without primary email' do
        email_array = [Faker::Internet.email, Faker::Internet.email, Faker::Internet.email, Faker::Internet.email]
        post :create, params: construct_params({}, first_name: Faker::Lorem.characters(number: 10), secondary_emails: email_array)[:params]
        assert_response(400)
        match_json([bad_request_error_pattern('primary_email', :fill_a_mandatory_field, field_names: 'primary_email, work_phone_number, mobile_phone_number')])
      end

      it 'create contact without primary email' do
        post :create, params: construct_params({}, first_name: Faker::Lorem.characters(number: 10), work_phone_number: Faker::Lorem.characters(number: 10))[:params]
        assert_response(201)
      end

      it 'create contact should fail' do
        user_create_instance2 = instance_double(ServiceObjects::User::UserCreate)
        phone_num = Faker::Lorem.characters(number: 10)
        first_name = Faker::Lorem.characters(number: 10)
        user_params = ActionController::Parameters.new(first_name: first_name, phone: phone_num).permit!
        test_user = User.new(first_name: first_name, phone: phone_num)
        allow(ServiceObjects::User::UserCreate).to receive(:new)
                                                     .with(hash_including(user_params: user_params))
                                                     .and_return(user_create_instance2)
        allow(user_create_instance2).to receive(:call).and_return(nil)
        allow(user_create_instance2).to receive(:user).and_return(test_user)
        post :create, params: construct_params({}, first_name: first_name , work_phone_number: phone_num )[:params]
        assert_response(500)
      end

      it 'update user email' do
        sample_user = get_user
        email = Faker::Internet.email
        params_hash = { first_name: 'NewName', primary_email: email }
        put :update, params: construct_params({ id: sample_user.id }, params_hash)[:params]
        assert_response(200)
      end

      it 'update deleted user' do
        sample_user = get_user
        params_hash = { deleted: 1 }
        sample_user.update(params_hash)
        put :update, params: construct_params({ id: sample_user.id }, { first_name: 'deleted user' })[:params]
        assert_response(200)
      end

      it 'update with other emails with mixedcase duplicates' do
        test_primary_email = Faker::Internet.email
        test_secondary_email = Faker::Internet.email
        contact = FactoryBot.build(:user, account: @account, user_role: SpecConstants::CUSTOM_ROLE, user_emails_attributes: {
          '0': { 'email': test_primary_email, '_destroy': '', 'primary_role': '1'},
          '1': { 'email': test_secondary_email, 'primary_role': '0'}
        })
        contact.save
        test_phone_no = Faker::PhoneNumber.phone_number
        params = {
          primary_email: test_primary_email,
          secondary_emails: [test_secondary_email, test_secondary_email],
          work_phone_number: test_phone_no
        }
        put :update, params: construct_params({ id: contact.id }, params)[:params]
        assert_response(200)
      end

      it 'update with primary and other emails with mixedcase duplicates' do
        test_primary_email = Faker::Internet.email
        test_secondary_email = Faker::Internet.email
        contact = FactoryBot.build(:user, account: @account, user_role: SpecConstants::CUSTOM_ROLE, user_emails_attributes: {
          '0': { 'email': test_primary_email, '_destroy': '', 'primary_role': '1'},
          '1': { 'email': test_secondary_email, 'primary_role': '0'}
        })
        contact.save
        test_phone_no = Faker::PhoneNumber.phone_number
        params = {
          primary_email: Faker::Internet.email,
          secondary_emails: [test_secondary_email, test_secondary_email],
          work_phone_number: test_phone_no
        }
        put :update, params: construct_params({ id: contact.id }, params)[:params]
        assert_response(200)
      end

      it 'show a contact private' do
        begin
          login_as(get_admin)
          stub_private_api
          sample_user = get_user
          get :show, params: construct_params(id: sample_user.id)[:params]
          assert_response(200)
        ensure
          stub_public_api
        end
      end

      it 'should update user with department for an user with aliases' do
        test_primary_email = Faker::Internet.email
        test_secondary_email = Faker::Internet.email
        test_dept = (@account.departments.first or create_department)
        department_ids = [ test_dept.id ]
        sample_user = FactoryBot.build(:user, account: @account, user_role: SpecConstants::CUSTOM_ROLE, user_emails_attributes: {
          '0': { 'email': test_primary_email, '_destroy': '', 'primary_role': '1'},
          '1': { 'email': test_secondary_email, 'primary_role': '0'}
        })
        sample_user.save
        allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
        allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
        allow_any_instance_of(User).to(receive(:update_freshid_user).and_return(true))
        allow_any_instance_of(User).to(receive(:validate_aliases).and_return(true))
        params_hash = { department_ids: department_ids, can_see_all_tickets_from_associated_departments: false }
        put :update, params: construct_params({ id: sample_user.id }, params_hash)[:params]
        expect((sample_user.reload.department_ids == department_ids)).to be_truthy
        expect(sample_user.secondary_emails.split(', ') == [test_secondary_email]).to be_truthy
        assert_response(200)
      end
    end
  end

  describe 'Mysql upgrade handling - statement invalid' do

    context 'when read-only' do
      it 'bad_gateway when MYSQL_VERSION_UPGRADE is true' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::FS_MYSQL_UPGRD_IN_PRGS).and_return(true)
        allow(BaseRedis).to receive(:key_exists?).with('SET_CURRENT_PORTAL').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with('USR_IDX_OFST_RESTR').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: @account.id }).and_call_original
        allow_any_instance_of(Account).to receive(:associated_users).and_raise(ActiveRecord::StatementInvalid.new('The MySQL server is running with the --read-only option'))
        get(:index, params: controller_params[:params])
        assert_response(502)
      end

      it 'internal_error when MYSQL_VERSION_UPGRADE is false' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::FS_MYSQL_UPGRD_IN_PRGS).and_return(false)
        allow(BaseRedis).to receive(:key_exists?).with('SET_CURRENT_PORTAL').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with('USR_IDX_OFST_RESTR').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: @account.id }).and_call_original
        allow_any_instance_of(Account).to receive(:associated_users).and_raise(ActiveRecord::StatementInvalid.new('The MySQL server is running with the --read-only option'))
        get(:index, params: controller_params[:params])
        assert_response(500)
      end
    end

    context 'when connection error' do
      it 'bad_gateway when MYSQL_VERSION_UPGRADE is true' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::FS_MYSQL_UPGRD_IN_PRGS).and_return(true)
        allow(BaseRedis).to receive(:key_exists?).with('SET_CURRENT_PORTAL').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with('USR_IDX_OFST_RESTR').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: @account.id }).and_call_original
        allow_any_instance_of(Account).to receive(:associated_users).and_raise(ActiveRecord::StatementInvalid.new('Lost connection to MySQL server during query'))
        get(:index, params: controller_params[:params])
        assert_response(502)
      end

      it 'internal_error when MYSQL_VERSION_UPGRADE is false' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::FS_MYSQL_UPGRD_IN_PRGS).and_return(false)
        allow(BaseRedis).to receive(:key_exists?).with('SET_CURRENT_PORTAL').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with('USR_IDX_OFST_RESTR').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: @account.id }).and_call_original
        allow_any_instance_of(Account).to receive(:associated_users).and_raise(ActiveRecord::StatementInvalid.new('Lost connection to MySQL server during query'))
        get(:index, params: controller_params[:params])
        assert_response(500)
      end
    end
  end

  describe 'Mysql upgrade handling - connection error' do
    context 'when connection error' do
      it 'bad_gateway when MYSQL_VERSION_UPGRADE is true' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::FS_MYSQL_UPGRD_IN_PRGS).and_return(true)
        allow(BaseRedis).to receive(:key_exists?).with('SET_CURRENT_PORTAL').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with('USR_IDX_OFST_RESTR').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: @account.id }).and_call_original
        allow_any_instance_of(Account).to receive(:associated_users).and_raise(Mysql2::Error::ConnectionError.new('Lost connection to MySQL server during query'))
        get(:index, params: controller_params[:params])
        assert_response(502)
      end

      it 'internal_error when MYSQL_VERSION_UPGRADE is false' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::FS_MYSQL_UPGRD_IN_PRGS).and_return(false)
        allow(BaseRedis).to receive(:key_exists?).with('SET_CURRENT_PORTAL').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with('USR_IDX_OFST_RESTR').and_call_original
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: @account.id }).and_call_original
        allow_any_instance_of(Account).to receive(:associated_users).and_raise(Mysql2::Error::ConnectionError.new('Lost connection to MySQL server during query'))
        expect { get(:index, params: controller_params[:params]) }.to raise_error(Mysql2::Error::ConnectionError)
      end
    end
  end

  describe 'Handling Merged User' do
    context 'Forget merged(child) user' do
      it 'return 204 when forget merged(child) user' do
        add_new_user(@account, name: Faker::Lorem.characters(number: 15), email: (('parent_requester' + Time.zone.now.to_i.to_s) + '@sampledomain.com'))
        parent_user = User.last
        add_new_user(@account, name: Faker::Lorem.characters(number: 15), email: (('merged_requester' + Time.zone.now.to_i.to_s) + '@sampledomain.com'))
        merged_user = User.last
        merged_user.update(parent_id: parent_user.id)
        delete(:forget, params: { id: merged_user.id })
        assert_response(204)
      end
      it 'return 404 when convert_to_agent merged(child) user' do
        add_new_user(@account, name: Faker::Lorem.characters(number: 15), email: (('parent_requester' + Time.zone.now.to_i.to_s) + '@sampledomain.com'))
        parent_user = User.last
        add_new_user(@account, name: Faker::Lorem.characters(number: 15), email: (('merged_requester' + Time.zone.now.to_i.to_s) + '@sampledomain.com'))
        merged_user = User.last
        merged_user.update(parent_id: parent_user.id)
        put(:convert_to_agent, params: { id: merged_user.id })
        assert_response(404)
      end
    end
  end

  describe 'MSP Contacts' do

    before(:each) do
      stub_private_api
    end

    let(:agent) { add_agent(@account) }
    let(:requester) { add_new_user(@account) }
    let(:vip_user) { add_new_user(@account) }
    let(:verified) { add_new_user(@account, { active: true }) }
    let(:unverified) { add_new_user(@account, { active: false }) }
    let(:deleted) { add_new_user(@account, { deleted: true }) }
    let(:blocked) { add_new_user(@account, { blocked: true, blocked_at: Time.zone.now.to_fs(:db) }) }
    let(:tags) { Array.new(5) { Faker::Lorem.word } }

    context 'when account mode is itsm' do
      context 'when msp_client_contacts? flag is false' do

        it 'creates a requester in itsm' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], last_name: Faker::Name.name.split(' ')[1], primary_email: Faker::Internet.email }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(201)
        end

        it 'shows the email already taken error, if existing email in the portal is given' do
          params_hash = { first_name:  Faker::Name.name.split(' ')[0], last_name:  Faker::Name.name.split(' ')[1], primary_email: requester.email }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(409)
          expect(JSON.parse(response.body)['errors']).to eq([{'field' => 'primary_email', 'message' => 'A user with this email address already exists.', 'code' => 'duplicate_value'}])
        end

        it 'does not permit the tags param' do
          params_hash = { first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email, tags: tags }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response).to have_http_status(:bad_request)
          match_json([bad_request_error_pattern(:tags, :invalid_field)])
        end

        it 'lists the requesters in itsm' do
          get :index, params: controller_params(state: 'all')[:params]
          assert_response(200)
        end

        it 'return an empty array without paginated info' do
          allow_any_instance_of(Account).to receive(:user_api_offset_restriction?).and_return(true)
          allow(BaseRedis::SpamWatcher).to receive(:get_key).with(Redis::RedisKeys.key(:account_user_counter, current_account.id)).and_return(10)
          get :index, params: controller_params(state: 'all', per_page: 1, page: 500)[:params]
          expect(JSON.parse(response.body)['requesters']).to be_empty
        end

        it 'should not lists the requesters in itsm if wrong state is passed' do
          get :index, params: controller_params(state: 'test')[:params]
          assert_response(400)
        end

        it 'get details of a requester in itsm' do
          get :show, params: controller_params(id: requester.id)[:params]
          assert_response(200)
          expect(JSON.parse(response.body)['requester']['primary_email']).to match("#{requester.email}")
        end

        it 'should not get details of a requester in itsm if given requester id does not exist' do
          get :show, params: controller_params(id: 0)[:params]
          assert_response(404)
        end

        it 'updates a requester in itsm' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], last_name: Faker::Name.name.split(' ')[1], primary_email: Faker::Internet.email }
          post :update, params: construct_params({id: requester.id}, params_hash)[:params]
          expect(response.status).to eq(200)
        end

        it 'does not permit the tags param' do
          params_hash = { first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email, tags: tags }
          post :update, params: construct_params({id: requester.id}, params_hash)[:params]
          expect(response).to have_http_status(:bad_request)
          match_json([bad_request_error_pattern(:tags, :invalid_field)])
        end

        it 'should not updates a requester in itsm if given requester id does not exist' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], last_name: Faker::Name.name.split(' ')[1], primary_email: Faker::Internet.email }
          post :update, params: construct_params({id: 0}, params_hash)[:params]
          expect(response.status).to eq(404)
        end

        it 'deletes a requester in itsm' do
          delete :destroy, params: construct_params({ id: requester.id })[:params]
          expect(response.status).to eq(204)
          user = @account.all_contacts.find_by(email: requester.email)
          expect(user.deleted).to be_truthy
        end

        it 'should show the requesters tab count' do
          get :get_tab_count, params: construct_params({})[:params]
          expect(response.status).to eq(200)
        end
      end

      context 'when msp_client_contacts? flag is true' do

        it 'creates a requester in itsm' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], last_name: Faker::Name.name.split(' ')[1], primary_email: Faker::Internet.email }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(201)
          requester = Account.current.users.find(parse_response(response.body)['requester']['id'])
          # map agent to global workspace in itsm
          expect(requester.tagged_workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        end

        it 'sanitizes text, paragraph and phone_number custom fields values on contact create in itsm' do
          create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'XSS Field', editable_in_signup: 'true'))
          create_contact_field(cf_params(type: 'paragraph', field_type: 'custom_paragraph', label: 'XSS Paragraph Field', editable_in_signup: 'true'))
          create_contact_field(cf_params(type: 'phone_number', field_type: 'custom_phone_number', label: 'XSS Phone Field', editable_in_signup: 'true'))

          text_custom_field = @account.contact_form.fields.find_by(label: 'XSS Field')
          paragraph_custom_field = @account.contact_form.fields.find_by(label: 'XSS Paragraph Field')
          phone_custom_field = @account.contact_form.fields.find_by(label: 'XSS Phone Field')

          malicious_text_value = %(<script>alert("I am alert");</script>)
          expected_text_value = %(alert("I am alert");)

          malicious_paragraph_value = %(<script>This is a paragraph</script>)
          expected_paragraph_value = %(This is a paragraph)

          malicious_phone_value = %(<script>1234567890</script>)
          expected_phone_value = %(1234567890)

          params_hash = {
            first_name: Faker::Name.first_name,
            last_name: Faker::Name.last_name,
            primary_email: Faker::Internet.email,
            custom_fields: {
              text_custom_field.api_name => malicious_text_value,
              paragraph_custom_field.api_name => malicious_paragraph_value,
              phone_custom_field.api_name => malicious_phone_value
            }
          }

          post :create, params: construct_params({}, params_hash)[:params]

          expect(response.status).to eq(201)
          requester = parse_response(response.body)['requester']
          expect(requester['custom_fields']["#{text_custom_field.api_name}"]).to eq(expected_text_value)
          expect(requester['custom_fields']["#{paragraph_custom_field.api_name}"]).to eq(expected_paragraph_value)
          expect(requester['custom_fields']["#{phone_custom_field.api_name}"]).to eq(expected_phone_value)
          expect(requester['custom_fields']["#{text_custom_field.api_name}"]).not_to include('<script>')
          expect(requester['custom_fields']["#{paragraph_custom_field.api_name}"]).not_to include('<script>')
          expect(requester['custom_fields']["#{phone_custom_field.api_name}"]).not_to include('<script>')
        end

        it 'does not permit the tags param' do
          params_hash = { first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email, tags: tags }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response).to have_http_status(:bad_request)
          match_json([bad_request_error_pattern(:tags, :invalid_field)])
        end

        it 'lists the requesters in itsm' do
          get :index, params: controller_params(state: 'all')[:params]
          assert_response(200)
        end

        it 'lists the requesters public api' do
          stub_public_api
          get :index, params: controller_params(state: 'all')[:params]
          assert_response(200)
        end

        it 'return an empty array with paginated info' do
          allow_any_instance_of(Account).to receive(:user_api_offset_restriction?).and_return(true)
          allow(BaseRedis::SpamWatcher).to receive(:get_key).with(Redis::RedisKeys.key(:account_user_counter, current_account.id)).and_return(10)
          get :index, params: controller_params(state: 'all', per_page: 1, page: 500)[:params]
          res = parse_response(response.body)
          expect(res['requesters']).to be_empty
          expect(res['meta']['total_items']).to eq(0)
          expect(res['meta']['total_pages']).to eq(1)
          expect(res['meta']['current_page']).to eq(500)
        end

        it 'get details of a requester in itsm' do
          get :show, params: controller_params(id: requester.id)[:params]
          assert_response(200)
          expect(JSON.parse(response.body)['requester']['primary_email']).to match("#{requester.email}")
        end

        it 'should not get details of a requester in itsm if given requester id does not exist' do
          get :show, params: controller_params(id: 0)[:params]
          assert_response(404)
        end

        it 'updates a requester in itsm' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], last_name: Faker::Name.name.split(' ')[1], primary_email: Faker::Internet.email }
          post :update, params: construct_params({id: requester.id}, params_hash)[:params]
          expect(response.status).to eq(200)
        end

        it 'sanitizes text, paragraph and phone_number custom fields values on contact update in itsm' do
          create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'XSS Update Field', editable_in_signup: 'true'))
          create_contact_field(cf_params(type: 'paragraph', field_type: 'custom_paragraph', label: 'XSS Update Paragraph Field', editable_in_signup: 'true'))
          create_contact_field(cf_params(type: 'phone_number', field_type: 'custom_phone_number', label: 'XSS Update Phone Field', editable_in_signup: 'true'))

          text_custom_field = @account.contact_form.fields.find_by(label: 'XSS Update Field')
          paragraph_custom_field = @account.contact_form.fields.find_by(label: 'XSS Update Paragraph Field')
          phone_custom_field = @account.contact_form.fields.find_by(label: 'XSS Update Phone Field')

          malicious_text_value = %(<script>alert("Updated alert");</script>)
          expected_text_value = %(alert("Updated alert");)

          malicious_paragraph_value = %(<script>Updated paragraph</script>)
          expected_paragraph_value = %(Updated paragraph)

          malicious_phone_value = %(<script>9876543210</script>)
          expected_phone_value = %(9876543210)

          params_hash = {
            first_name: Faker::Name.first_name,
            last_name: Faker::Name.last_name,
            primary_email: Faker::Internet.email,
            custom_fields: {
              text_custom_field.api_name => malicious_text_value,
              paragraph_custom_field.api_name => malicious_paragraph_value,
              phone_custom_field.api_name => malicious_phone_value
            }
          }

          post :update, params: construct_params({id: requester.id}, params_hash)[:params]

          expect(response.status).to eq(200)
          requester_response = parse_response(response.body)['requester']
          expect(requester_response['custom_fields']["#{text_custom_field.api_name}"]).to eq(expected_text_value)
          expect(requester_response['custom_fields']["#{paragraph_custom_field.api_name}"]).to eq(expected_paragraph_value)
          expect(requester_response['custom_fields']["#{phone_custom_field.api_name}"]).to eq(expected_phone_value)
          expect(requester_response['custom_fields']["#{text_custom_field.api_name}"]).not_to include('<script>')
          expect(requester_response['custom_fields']["#{paragraph_custom_field.api_name}"]).not_to include('<script>')
          expect(requester_response['custom_fields']["#{phone_custom_field.api_name}"]).not_to include('<script>')
        end

        it 'does not permit the tags param' do
          params_hash = { first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email, tags: tags }
          post :update, params: construct_params({id: requester.id}, params_hash)[:params]
          expect(response).to have_http_status(:bad_request)
          match_json([bad_request_error_pattern(:tags, :invalid_field)])
        end

        it 'doesnt update privileges if global workspace is missing' do
          allow_any_instance_of(ActiveRecord::Associations::CollectionProxy).to receive(:find_by).with(display_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).and_return(nil)
          test_dept = (@account.departments.first or create_department)
          department_ids = [ test_dept.id ]
          params_hash = { department_ids: department_ids, can_see_all_tickets_from_associated_departments: true }
          post :update, params: construct_params({id: requester.id}, params_hash)[:params]
          expect(response.status).to eq(200)
          expect(requester.reload.can_see_all_tickets_from_associated_departments).to be_falsey
        end

        it 'deletes a requester in itsm' do
          delete :destroy, params: construct_params({ id: requester.id })[:params]
          expect(response.status).to eq(204)
          user = @account.all_contacts.find_by(email: requester.email)
          expect(user.deleted).to be_truthy
        end

        it 'should show the requesters tab count' do
          get :get_tab_count, params: construct_params({})[:params]
          expect(response.status).to eq(200)
        end
      end
    end

    context 'when account mode is msp', account_mode: :msp do
      context 'when msp_client_contacts? flag is true - client specifc' do

        it 'creates a contact in msp, belongs_to_workspace_ids param is required' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(201)
          res = JSON.parse(response.body)['requester']
          expect(res['belongs_to_workspace_ids']).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
        end

        it 'sanitizes text, paragraph and phone_number custom fields values on contact create in msp' do
          create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'MSP XSS Field', editable_in_signup: 'true'))
          create_contact_field(cf_params(type: 'paragraph', field_type: 'custom_paragraph', label: 'MSP XSS Paragraph Field', editable_in_signup: 'true'))
          create_contact_field(cf_params(type: 'phone_number', field_type: 'custom_phone_number', label: 'MSP XSS Phone Field', editable_in_signup: 'true'))

          text_custom_field = @account.contact_form.fields.find_by(label: 'MSP XSS Field')
          paragraph_custom_field = @account.contact_form.fields.find_by(label: 'MSP XSS Paragraph Field')
          phone_custom_field = @account.contact_form.fields.find_by(label: 'MSP XSS Phone Field')

          malicious_text_value = %(<script>alert("I am msp alert");</script>)
          expected_text_value = %(alert("I am msp alert");)

          malicious_paragraph_value = %(<script>This is an msp paragraph</script>)
          expected_paragraph_value = %(This is an msp paragraph)

          malicious_phone_value = %(<script>1234509876</script>)
          expected_phone_value = %(1234509876)

          params_hash = {
            first_name: Faker::Name.first_name,
            primary_email: Faker::Internet.email,
            belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID],
            custom_fields: {
              text_custom_field.api_name => malicious_text_value,
              paragraph_custom_field.api_name => malicious_paragraph_value,
              phone_custom_field.api_name => malicious_phone_value
            }
          }

          post :create, params: construct_params({}, params_hash)[:params]

          expect(response.status).to eq(201)
          requester = parse_response(response.body)['requester']
          expect(requester['custom_fields']["#{text_custom_field.api_name}"]).to eq(expected_text_value)
          expect(requester['custom_fields']["#{paragraph_custom_field.api_name}"]).to eq(expected_paragraph_value)
          expect(requester['custom_fields']["#{phone_custom_field.api_name}"]).to eq(expected_phone_value)
          expect(requester['custom_fields']["#{text_custom_field.api_name}"]).not_to include('<script>')
          expect(requester['custom_fields']["#{paragraph_custom_field.api_name}"]).not_to include('<script>')
          expect(requester['custom_fields']["#{phone_custom_field.api_name}"]).not_to include('<script>')
        end

        it 'creates a contact in msp, belongs_to_workspace_ids param is passed and can_see_all_tickets_from_associated_workspace_ids is passed' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], can_see_all_tickets_from_associated_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(201)
          res = JSON.parse(response.body)['requester']
          expect(res['belongs_to_workspace_ids']).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
        end

        it 'sets current workspace id cookie when belongs_to_workspace_ids param is passed' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response).to have_http_status(:created)
          expect(cookies['current_workspace_id']).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        end

        it 'creates a contact in msp, belongs_to_workspace_ids param is passed and can_see_all_tickets_from_associated_workspaces boolean flag is passed' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], can_see_all_tickets_from_associated_workspaces: true }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(201)
          res = JSON.parse(response.body)['requester']
          expect(res['belongs_to_workspace_ids']).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
        end

        it 'creates a contact in msp, belongs_to_workspace_ids param is passed and can_see_all_tickets_from_associated_workspaces boolean flag is passed' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], can_see_all_tickets_from_associated_workspaces: true }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(201)
          res = JSON.parse(response.body)['requester']
          expect(res['belongs_to_workspace_ids']).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
        end

        it 'creates and updates contact in msp, belongs_to_workspace_ids, can_see_all_tickets_from_associated_workspaces can_see_all_tickets_from_associated_departments boolean flag are passed' do
          dep_params = { name: Faker::Company.name, workspace_id: @account.workspaces.primary_workspace.display_id }
          dept = @account.departments.create!(dep_params)
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], can_see_all_tickets_from_associated_workspaces: true, can_see_all_tickets_from_associated_departments: true, department_ids: [dept.id] }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(201)
          res = JSON.parse(response.body)['requester']
          expect(res['belongs_to_workspace_ids']).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
          expect(res['department_ids']).to eq([dept.id])
        end

        it 'shows the email already taken error, if existing email in the portal is given' do
          params_hash = { first_name:  Faker::Name.name.split(' ')[0], primary_email: requester.email, belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(409)
          res = JSON.parse(response.body)['errors']
          expect(res).to eq([{'field' => 'primary_email', 'message' => 'A user with this email address already exists.', 'code' => 'duplicate_value'}])
        end

        it 'shows the belongs_to_workspace_ids should not be blank error, contact should be created under atleast one client' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(400)
          res = JSON.parse(response.body)['errors']
          expect(res).to eq([{'field' => 'belongs_to_workspace_ids', 'message' => 'Client IDs cannot be blank', 'code' => 'invalid_value'}])
        end

        it 'validates if the incoming workspace id in the parameter is valid' do
          belongs_to_ws_ids = [1000]
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: belongs_to_ws_ids }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(400)
        end

        it 'shows the belongs_to_workspace_ids has workspace_ids provided which is not active, user should be created or assigned only to active client' do
          belongs_to_ws_ids = [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: belongs_to_ws_ids }
          Account.current.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).update!(state: Workspace::WORKSPACE_STATE[:draft])
          post :create, params: construct_params({}, params_hash)[:params]
          Account.current.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).update!(state: Workspace::WORKSPACE_STATE[:active])
          expect(response.status).to eq(400)
          res = JSON.parse(response.body)['errors']
          expect(res).to eq([{'field' => 'belongs_to_workspace_ids', 'message' => "One or more Clients are inactive: #{belongs_to_ws_ids}", 'code' => 'invalid_value'}])
        end

        it 'shows the belongs_to_workspace_ids - more than one client association is not supported error in contact create' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [1, 2] }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(400)
          res = JSON.parse(response.body)['errors']
          expect(res).to eq([{'field' => 'belongs_to_workspace_ids', 'message' => 'Multiple Client ID associations are not supported at this moment', 'code' => 'invalid_value'}])
        end

        it 'shows the belongs_to_workspace_ids - contact should not be allowed to create in Global Client in MSP mode in contact create' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [1] }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(400)
          res = JSON.parse(response.body)['errors']
          expect(res).to eq([{'field' => 'belongs_to_workspace_ids', 'message' => 'Contact should not be allowed to create in Global Client in MSP mode', 'code' => 'invalid_value'}])
        end

        it 'does not show primary_email mandatory - proceeds to create or edit contact if skip_mandatory_fields check is true' do
          set_authorization_nil
          params_hash = { first_name: Faker::Lorem.characters(number: 10), work_phone_number: Faker::Lorem.characters(number: 10), skip_mandatory_fields: true, belongs_to_workspace_ids: [2] }
          post :create, params: construct_params({}, params_hash)[:params]
          assert_response(201)
        end

        it 'shows the primary_email - contact should not be blank as this is a mandatory field in contact create if skip_mandatory_fields check is false' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], work_phone_number: Faker::Lorem.characters(number: 10), belongs_to_workspace_ids: [2] }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(400)
          res = JSON.parse(response.body)['errors']
          expect(res).to eq([{'field' => 'primary_email', 'message' => 'It should not be blank as this is a mandatory field', 'code' => 'invalid_value'}])
        end

        it 'shows the can_see_all_tickets_from_associated_workspace_ids - contact should not be allowed to get privileges for more than one client' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [2], can_see_all_tickets_from_associated_workspace_ids: [1, 2] }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(400)
          res = JSON.parse(response.body)['errors']
          expect(res).to eq([{'field' => 'can_see_all_tickets_from_associated_workspace_ids', 'message' => 'More than one workspace is not supported for the privilege', 'code' => 'invalid_value'}])
        end

        it 'shows the can_see_all_tickets_from_associated_workspace_ids - don`t allow invalid input for the ids ' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [2], can_see_all_tickets_from_associated_workspace_ids: 'invalid_id' }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(400)
          res = JSON.parse(response.body)['errors']
          expect(res).to eq([{'field' => 'can_see_all_tickets_from_associated_workspace_ids', 'message' => 'Invalid workspaces are assigned for the privilege: invalid_id', 'code' => 'invalid_value'}])
        end

        it 'shows the can_see_all_tickets_from_associated_workspace_ids - don`t allow invalid input for the ids as an array value' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [2], can_see_all_tickets_from_associated_workspace_ids: ['invalid_id'] }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(400)
          res = JSON.parse(response.body)['errors']
          expect(res).to eq([{'field' => 'can_see_all_tickets_from_associated_workspace_ids', 'message' => "Invalid workspaces are assigned for the privilege: #{["invalid_id"]}", 'code' => 'invalid_value'}])
        end

        it 'shows the can_see_all_tickets_from_associated_workspace_ids - don`t allow invalid input for the ids that is different from workspaces input' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [2], can_see_all_tickets_from_associated_workspace_ids: [4] }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(400)
          res = JSON.parse(response.body)['errors']
          expect(res).to eq([{'field' => 'can_see_all_tickets_from_associated_workspace_ids', 'message' => "Invalid workspaces are assigned for the privilege: #{[4]}", 'code' => 'invalid_value'}])
        end

        it 'shows the can_see_all_tickets_from_associated_workspaces - don`t allow invalid input for a boolean flag' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [2], can_see_all_tickets_from_associated_workspaces: [2] }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(400)
          res = JSON.parse(response.body)['errors']
          expect(res).to eq([{'field' => 'can_see_all_tickets_from_associated_workspaces', 'message' => 'Invalid value passed for a boolean flag', 'code' => 'invalid_value'}])
        end

        it 'shows the department_ids - more than one department association is not supported error in contact create' do
          dept1, dept2 = create_department, create_department
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [2], department_ids: [dept1.id, dept2.id] }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(400)
          res = JSON.parse(response.body)['errors']
          expect(res).to eq([{'field' => 'department_ids', 'message' => "Multiple departments can't be assigned in MSP mode. Only one is allowed", 'code' => 'invalid_value'}])
        end

        it 'shows the department_ids - departments should only be assignable to contacts within the same client validation error in contact create' do
          dept1 = create_department
          workspace = create_workspaces(display_id: 3)
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [workspace.display_id], department_ids: [dept1.id] }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(400)
          res = JSON.parse(response.body)['errors']
          expect(res).to eq([{'field' => 'department_ids', 'message' => 'Departments should only be assignable to contacts within the same client', 'code' => 'invalid_value'}])
        end

        it 'shows the reporting_manager_id - reporting manager should only be assignable to contacts within the same client validation error in contact create' do
          reporting_manager = add_new_user(@account, {workspace_id: Client::MSP_CLIENT_DISPLAY_ID})
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [2], reporting_manager_id: reporting_manager.id }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(400)
          res = JSON.parse(response.body)['errors']
          expect(res).to eq([{'field' => 'reporting_manager_id', 'message' => 'Reporting Manager should only be assignable to contacts within the same client', 'code' => 'invalid_value'}])
        end

        it 'does not show validation error when reporting_manager belongs to one of the selected workspaces' do
          reporting_manager = add_new_user(@account, {workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID})
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [2], reporting_manager_id: reporting_manager.id }
          post :create, params: construct_params({}, params_hash)[:params]
          res = JSON.parse(response.body)
          expect(response.status).to eq(201)
          expect(res['errors']).to be_nil
        end

        it 'adds error when reporting_manager_id is present but reporting manager is not found' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, reporting_manager_id: -999, belongs_to_workspace_ids: [2] }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(400)
        end

        it 'shows the location_id - location should only be assignable to contacts within the same client validation error in contact create' do
          location = Cmdb::Location.first
          workspace = create_workspaces(display_id: 3)
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [workspace.display_id], location_id: location.id }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(400)
          res = JSON.parse(response.body)['errors']
          expect(res).to eq([{'field' => 'location_id', 'message' => 'Locations should only be assignable to contacts within the same client', 'code' => 'invalid_value'}])
        end

        it 'does not add error when location belongs to one of the selected workspaces' do
          location = Cmdb::Location.first
          workspace = create_workspaces(display_id: 2)
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [workspace.display_id], location_id: location.id }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(201)
          expect(JSON.parse(response.body)['errors']).to be_nil
        end

        it 'adds error when location_id is present but location is not found' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, location_id: -999, belongs_to_workspace_ids: [2] }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response.status).to eq(400)
        end

        it 'create a contact with tags' do
          params_hash = { first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email, belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], tags: tags }
          post :create, params: construct_params({}, params_hash)[:params]
          expect(response).to have_http_status(:created)
          expect(parsed_response['requester']['tags']).to eq(tags.uniq)
        end

        context 'when tags are passed as a string' do
          it 'return validational error' do
            params_hash = { first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email, belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], tags: tags.join(',') }
            post :create, params: construct_params({}, params_hash)[:params]
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern('tags', :datatype_mismatch, expected_data_type: Array, prepend_msg: :input_received, given_data_type: String)])
          end
        end

        it 'lists the contacts in msp with workspace_id as param' do
          get :index, params: controller_params(state: 'all', workspace_id: '2')[:params]
          assert_response(200)
        end

        it 'lists the contacts in msp with belongs_to_workspace_id as param' do
          get :index, params: controller_params(state: 'all', belongs_to_workspace_id: '2')[:params]
          assert_response(200)
        end

        it 'should not lists the contacts in msp if wrong state is passed' do
          get :index, params: controller_params(state: 'test', workspace_id: '2')[:params]
          assert_response(400)
        end

        it 'get details of a contact in msp' do
          get :show, params: controller_params(id: requester.id, workspace_id: '2')[:params]
          assert_response(200)
          res = JSON.parse(response.body)['requester']
          expect(res['primary_email']).to eq("#{requester.email}")
          expect(res['belongs_to_workspace_ids']).to eq(requester.workspace_users.pluck(:workspace_id))
          expect(res).to have_key('total_assigned_tickets')
        end

        it 'should not get details of a contact in msp if given contact id does not exist' do
          get :show, params: controller_params(id: 0, workspace_id: '2')[:params]
          assert_response(404)
        end

        it 'updates a contact in msp' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] }
          post :update, params: construct_params({id: requester.id}, params_hash)[:params]
          expect(response.status).to eq(200)
        end

        it 'sanitizes text, paragraph and phone_number custom fields values on contact update in msp' do
          create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'MSP XSS Update Field', editable_in_signup: 'true'))
          create_contact_field(cf_params(type: 'paragraph', field_type: 'custom_paragraph', label: 'MSP XSS Update Paragraph Field', editable_in_signup: 'true'))
          create_contact_field(cf_params(type: 'phone_number', field_type: 'custom_phone_number', label: 'MSP XSS Update Phone Field', editable_in_signup: 'true'))

          text_custom_field = @account.contact_form.fields.find_by(label: 'MSP XSS Update Field')
          paragraph_custom_field = @account.contact_form.fields.find_by(label: 'MSP XSS Update Paragraph Field')
          phone_custom_field = @account.contact_form.fields.find_by(label: 'MSP XSS Update Phone Field')

          malicious_text_value = %(<script>alert("Updated msp alert");</script>)
          expected_text_value = %(alert("Updated msp alert");)

          malicious_paragraph_value = %(<script>Updated msp paragraph</script>)
          expected_paragraph_value = %(Updated msp paragraph)

          malicious_phone_value = %(<script>1029384756</script>)
          expected_phone_value = %(1029384756)

          params_hash = {
            first_name: Faker::Name.first_name,
            primary_email: Faker::Internet.email,
            belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID],
            custom_fields: {
              text_custom_field.api_name => malicious_text_value,
              paragraph_custom_field.api_name => malicious_paragraph_value,
              phone_custom_field.api_name => malicious_phone_value
            }
          }

          post :update, params: construct_params({id: requester.id}, params_hash)[:params]

          expect(response.status).to eq(200)
          requester_response = parse_response(response.body)['requester']
          expect(requester_response['custom_fields']["#{text_custom_field.api_name}"]).to eq(expected_text_value)
          expect(requester_response['custom_fields']["#{paragraph_custom_field.api_name}"]).to eq(expected_paragraph_value)
          expect(requester_response['custom_fields']["#{phone_custom_field.api_name}"]).to eq(expected_phone_value)
          expect(requester_response['custom_fields']["#{text_custom_field.api_name}"]).not_to include('<script>')
          expect(requester_response['custom_fields']["#{paragraph_custom_field.api_name}"]).not_to include('<script>')
          expect(requester_response['custom_fields']["#{phone_custom_field.api_name}"]).not_to include('<script>')
        end

        it 'updates a contact in msp with can_see_all_tickets_from_associated_workspaces and can_see_all_tickets_from_associated_departments' do
          dep_params = { name: Faker::Company.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
          dept = @account.departments.create!(dep_params)

          params_hash = { belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], can_see_all_tickets_from_associated_departments: false, can_see_all_tickets_from_associated_workspaces: true, department_ids: [dept.id] }
          post :update, params: construct_params({id: requester.id}, params_hash)[:params]
          expect(response.status).to eq(200)
          res = JSON.parse(response.body)['requester']
          expect(res['can_see_all_tickets_from_associated_departments']).to be_falsey
          expect(res['can_see_all_tickets_from_associated_workspaces']).to be_truthy
          expect(res['department_ids']).to eq([dept.id])
        end

        it 'updates a contact in msp and sets privilege flags' do
          dep_params = { name: Faker::Company.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
          dept = @account.departments.create!(dep_params)

          params_hash = { belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], can_see_all_tickets_from_associated_departments: true, can_see_all_tickets_from_associated_workspaces: true, department_ids: [dept.id] }
          post :update, params: construct_params({id: requester.id}, params_hash)[:params]
          expect(response.status).to eq(200)
          res = JSON.parse(response.body)['requester']
          expect(res['can_see_all_tickets_from_associated_departments']).to be_truthy
          expect(res['can_see_all_tickets_from_associated_workspaces']).to be_truthy
          expect(res['department_ids']).to eq([dept.id])

          params_hash = { belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], can_see_all_tickets_from_associated_departments: false }
          post :update, params: construct_params({id: requester.id}, params_hash)[:params]
          expect(response.status).to eq(200)
          res = JSON.parse(response.body)['requester']
          expect(res['can_see_all_tickets_from_associated_departments']).to be_falsey
          expect(res['can_see_all_tickets_from_associated_workspaces']).to be_truthy
          expect(res['department_ids']).to eq([dept.id])
        end

        it 'doesnt update anything when same values are passed again' do
          params_hash = { belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] }
          post :update, params: construct_params({id: requester.id}, params_hash)[:params]
          expect(response.status).to eq(200)
          res = JSON.parse(response.body)['requester']
          expect(res['can_see_all_tickets_from_associated_departments']).to be_falsey
          expect(res['can_see_all_tickets_from_associated_workspaces']).to be_falsey
        end

        it 'update a contact with tags' do
          params_hash = { first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email, belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], tags: tags }
          post :update, params: construct_params({id: requester.id}, params_hash)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['requester']['tags']).to eq(tags.uniq)
        end

        context 'when tags are passed as a string' do
          it 'return validational error' do
            params_hash = { first_name: Faker::Lorem.characters(number: 10), primary_email: Faker::Internet.email, belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], tags: tags.join(',') }
            post :update, params: construct_params({id: requester.id}, params_hash)[:params]
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern('tags', :datatype_mismatch, expected_data_type: Array, prepend_msg: :input_received, given_data_type: String)])
          end
        end

        it 'should not updates a contact in msp if given contact id does not exist' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] }
          post :update, params: construct_params({id: 0}, params_hash)[:params]
          expect(response.status).to eq(404)
        end

        it 'return 400, if belongs_to_workspace_ids is not present in the request body' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email }
          post :update, params: construct_params({id: requester.id}, params_hash)[:params]
          expect(response.status).to eq(400)
        end

        it 'shows the belongs_to_workspace_ids - more than one client association is not supported error in contact update' do
          params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: Faker::Internet.email, belongs_to_workspace_ids: [2, 1] }
          post :update, params: construct_params({id: requester.id}, params_hash)[:params]
          expect(response.status).to eq(400)
          res = JSON.parse(response.body)['errors']
          expect(res).to eq([{'field' => 'belongs_to_workspace_ids', 'message' => 'Multiple Client ID associations are not supported at this moment', 'code' => 'invalid_value'}])
        end

        it 'deletes a contact in msp' do
          delete :destroy, params: construct_params({ id: requester.id, workspace_id: '2' })[:params]
          expect(response.status).to eq(204)
          user = @account.all_contacts.find_by(email: requester.email)
          expect(user.deleted).to be_truthy
        end

        it 'should not delete a contact in msp if given contact is not exist' do
          delete :destroy, params: construct_params({ id: 0, workspace_id: '2' })[:params]
          expect(response.status).to eq(404)
          user = @account.all_contacts.find_by(email: requester.email)
          expect(user.deleted).to be_falsey
        end

        it 'should show the contacts tab count for a specific client' do
          @client = create_client(@account)
          add_new_user(@account, {workspace_id: @client.display_id})
          get :get_tab_count, params: construct_params({workspace_id: @client.display_id})[:params]
          expect(response.status).to eq(200)
          expect(JSON.parse(response.body)['all']).to eq(1)
        end

        it 'returns :associated_users scope' do
          expect(controller.send(:mod)).to eq(:associated_users)
        end

        it 'when ws_users_attributes is blank, without workspace mapping execution will return early' do
          expect(requester.workspace_users_attributes = nil).to be_nil
        end

        it 'marks removed workspace associations for destruction' do
          expect(requester.workspace_users.pluck(:workspace_id)).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
          requester.workspace_users_attributes = { workspace_id: '1' }
          requester.save!
          expect(requester.workspace_users.pluck(:workspace_id)).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
        end

        it 'to_esv2_json method builds the payload including our attributes. which is consumed by search' do
          esv2_json = requester.to_esv2_json
          res = JSON.parse(esv2_json)
          expect(res['belongs_to_workspace_ids']).to eq([2])
          expect(res['location_name']).to be_nil
        end

        it 'returns the sort order based on order_by and order_type' do
          allow(controller).to receive(:params).and_return({ order_by: 'name', order_type: 'asc' })
          expect(controller.send(:get_sort_order)).to eq("#{ContactConstants::ORDER_BY_MAPPINGS['NAME']} asc, string_uc02 asc")
        end

        it 'returns the sort order based on order_by and order_type' do
          allow(controller).to receive(:params).and_return({ order_by: 'email', order_type: 'asc' })
          expect(controller.send(:get_sort_order)).to eq("#{ContactConstants::ORDER_BY_MAPPINGS['EMAIL']} asc")
        end
      end

      context 'merge contacts', account_mode: :msp do
        before do
          workspace_form_setup(@account)
          @workspace = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
          @primary_user = add_new_user(@account, workspace_id: @workspace.display_id)
          @secondary_user = add_new_user(@account, workspace_id: @workspace.display_id)
          @other_workspace = create_client(@account)
        end

        it 'merges contacts when both users belong to same client workspace' do
          post :merge, params: construct_params({
                                                  id: @primary_user.id,
                                                  secondary_requesters: @secondary_user.id.to_s,
                                                  workspace_id: @workspace.display_id
                                                })[:params]

          expect(response.status).to eq(200)
          result = JSON.parse(response.body)['requester']
          expect(result['id']).to eq(@primary_user.id)
          expect(@secondary_user.reload.parent_id).to eq(@primary_user.id)
        end

        it 'fails to merge when users belong to different client workspaces' do
          primary_user = add_new_user(@account, workspace_id: @workspace.display_id)
          secondary_user = add_new_user(@account, workspace_id: @other_workspace.display_id)

          post :merge, params: construct_params({
                                                  id: primary_user.id,
                                                  secondary_requesters: secondary_user.id.to_s,
                                                  workspace_id: @workspace.display_id
                                                })[:params]

          expect(response.status).to eq(400)
        end

        it 'should use primary users workspace when workspace_id is not provided' do
          post :merge, params: construct_params({
                                                  id: @primary_user.id,
                                                  secondary_requesters: @secondary_user.id.to_s
                                                })[:params]

          expect(response.status).to eq(200)
          result = JSON.parse(response.body)['requester']
          expect(result['id']).to eq(@primary_user.id)
          expect(@secondary_user.reload.parent_id).to eq(@primary_user.id)
        end
      end

      context 'unblock_multiple', account_mode: :msp do
        before do
          stub_private_api
          workspace_form_setup(@account)
          @workspace = @account.workspaces.primary_workspace
          @user1 = add_new_user(@account, name: 'User 1', email: Faker::Internet.email, workspace_id: @workspace.display_id)
          @user2 = add_new_user(@account, name: 'User 2', email: Faker::Internet.email, workspace_id: @workspace.display_id)
          @valid_ids = "#{@user1.id},#{@user2.id}"
          @invalid_id = '9999999'
          @too_many_ids = (1..31).map(&:to_s).join(',')
        end

        it 'unblocks valid requesters' do
          @user1.blocked_at = Time.zone.now + 4.days
          @user1.blocked = true
          @user1.save!
          @user2.blocked_at = Time.zone.now + 7.days
          @user1.blocked = true
          @user2.save!
          post(:unblock_multiple, params: construct_params({ ids: @valid_ids, workspace_id: @workspace.display_id })[:params])
          expect(response.status).to eq(202)
          expect(JSON.parse(response.body)['success']).to eq(["#{@user1.id}"])
          expect(JSON.parse(response.body)['failure']).to eq(["#{@user2.id}"])
        end

        it 'unblocks deleted requesters' do
          @user1.blocked_at = Time.zone.now + 4.days
          @user1.blocked = true
          @user1.save!
          @user2.deleted_at = Time.zone.now + 3.days
          @user2.deleted = true
          @user2.save!
          post(:unblock_multiple, params: construct_params({ ids: @valid_ids, workspace_id: @workspace.display_id })[:params])
          expect(response.status).to eq(202)
          expect(JSON.parse(response.body)['success']).to eq(["#{@user1.id}", "#{@user2.id}"])
        end

        it 'fails to unblock invalid users' do
          @user1.blocked_at = Time.zone.now + 7.days
          @user1.blocked = true
          @user1.save!
          @user2.deleted_at = Time.zone.now + 7.days
          @user2.deleted = true
          @user2.save!
          post(:unblock_multiple, params: construct_params({ ids: @valid_ids, workspace_id: @workspace.display_id })[:params])
          expect(response.status).to eq(202)
          expect(JSON.parse(response.body)['failure']).to eq(["#{@user1.id}", "#{@user2.id}"])
        end

        it 'handles exceptions gracefully' do
          allow_any_instance_of(Account).to receive(:all_contacts).and_raise(StandardError.new('Unable to obtain users'))
          post(:unblock_multiple, params: construct_params({ ids: @valid_ids, workspace_id: @workspace.display_id, belongs_to_workspace_ids: [] })[:params])
          expect(response.status).to eq(202)
          expect(JSON.parse(response.body)['failure']).to eq(%W[#{@user1.id} #{@user2.id}])
        end

        it 'handles active users' do
          post(:unblock_multiple, params: construct_params({ ids: @valid_ids, workspace_id: @workspace.display_id, belongs_to_workspace_ids: [@workspace.display_id] })[:params])
          expect(response.status).to eq(202)
          expect(JSON.parse(response.body)['failure']).to eq(%W[#{@user1.id} #{@user2.id}])
        end

        it 'returns 400 when ids parameter is missing' do
          expect { post(:unblock_multiple, params: construct_params({})[:params]) }.to raise_error(ActionController::ParameterMissing)
        end

        it 'returns 400 when too many ids are provided' do
          post(:unblock_multiple, params: construct_params({ ids: @too_many_ids })[:params])
          expect(response.status).to eq(400)
        end

        it 'returns 400 when at least one id is invalid' do
          post(:unblock_multiple, params: construct_params({ ids: "#{@invalid_id},#{@user1.id}"} )[:params])
          expect(response.status).to eq(400)
        end
      end

      context 'invite_multiple', account_mode: :msp do
        before do
          stub_private_api
          workspace_form_setup(@account)
          @workspace = @account.workspaces.primary_workspace
          @user1 = add_new_user(@account, name: 'User 1', email: Faker::Internet.email, workspace_id: @workspace.display_id)
          @user2 = add_new_user(@account, name: 'User 2', email: Faker::Internet.email, workspace_id: @workspace.display_id)
          @valid_ids = "#{@user1.id},#{@user2.id}"
          @invalid_id = '9999999'
          @too_many_ids = (1..31).map(&:to_s).join(',')
        end

        it 'returns 400 when ids parameter is missing' do
          expect { post(:invite_multiple, params: construct_params({})[:params]) }.to raise_error(ActionController::ParameterMissing)
        end

        it 'returns 400 when too many ids are provided' do
          post(:invite_multiple, params: construct_params({ ids: @too_many_ids })[:params])
          expect(response.status).to eq(400)
        end

        it 'skip inviting active or their primary email is missing for users' do
          allow(@user1).to(receive(:active?).and_return(true))
          allow(@user2).to(receive(:primary_email).and_return(nil))
          post(:invite_multiple, params: construct_params({ ids: "#{@user1.id},#{@user2.id},#{@invalid_id}" })[:params])
          expect(@user1).not_to(receive(:enqueue_activation_email))
          expect(@user2).not_to(receive(:enqueue_activation_email))
        end

        it 'skip inviting deleted or system users' do
          allow(@user1).to(receive(:deleted?).and_return(true))
          allow(@user2).to(receive(:system_user?).and_return(true))
          post(:invite_multiple, params: construct_params({ ids: "#{@user1.id},#{@user2.id}" })[:params])
          expect(@user1).not_to(receive(:enqueue_activation_email))
          expect(@user2).not_to(receive(:enqueue_activation_email))
        end

        it 'invite users with default portal if workspace isnt mapped' do
          @user2.active = false
          @user2.save!
          allow_any_instance_of(User).to(receive(:member_workspaces).and_return([]))
          post(:invite_multiple, params: construct_params({ ids: "#{@user2.id}" })[:params])
          expect(response.status).to eq(202)
        end

        it 'handle exception' do
          @user2.active = false
          @user2.save!
          allow_any_instance_of(User).to(receive(:member_workspaces).and_return([]))
          allow_any_instance_of(User).to(receive(:enqueue_activation_email).and_raise(StandardError.new('Unable to fetch data')))
          post(:invite_multiple, params: construct_params({ ids: "#{@user2.id}" })[:params])
          expect(@user2).not_to(receive(:enqueue_activation_email))
        end

        it 'returns 400 when too many ids are provided' do
          post(:invite_multiple, params: construct_params({ ids: @too_many_ids })[:params])
          expect(response.status).to eq(400)
        end

        it 'returns 400 when at least one id is invalid' do
          post(:invite_multiple, params: construct_params({ ids: "#{@invalid_id},#{@user1.id}" })[:params])
          expect(response.status).to eq(400)
        end

        it 'only processes valid users for invitations' do
          @user2.active = false
          @user2.save!
          active_user = add_new_user(@account, name: 'Active User', email: Faker::Internet.email, active: true, workspace_id: @workspace.display_id)
          deleted_user = add_new_user(@account, name: 'Deleted User', email: Faker::Internet.email, deleted: true, workspace_id: @workspace.display_id)

          allow_any_instance_of(User).to receive(:enqueue_activation_email).and_return(true)
          allow_any_instance_of(User).to receive(:member_workspaces).and_return([@workspace])

          post(:invite_multiple, params: construct_params({ ids: "#{@valid_ids},#{active_user.id},#{deleted_user.id}" })[:params])
          expect(response.status).to eq(202)
        end
      end

      context 'restore_multiple', account_mode: :msp do
        before do
          stub_private_api
          workspace_form_setup(@account)
          @workspace = @account.workspaces.primary_workspace
          @user1 = add_new_user(@account, name: 'User 1', email: Faker::Internet.email, workspace_id: @workspace.display_id)
          @user2 = add_new_user(@account, name: 'User 2', email: Faker::Internet.email, workspace_id: @workspace.display_id)
          @valid_ids = "#{@user1.id},#{@user2.id}"
          @invalid_id = '9999999'
          @too_many_ids = (1..31).map(&:to_s).join(',')
          allow_any_instance_of(ContactBulkActionConcern).to receive(:unblock_users).and_return({success: true, count: 2})
        end

        it 'restores multiple requesters' do
          post(:restore_multiple, params: construct_params({ ids: @valid_ids })[:params])
          expect(response.status).to eq(202)
          expect(JSON.parse(response.body)).to have_key('success')
          expect(JSON.parse(response.body)['success']).to eq([@user1.id, @user2.id])
        end

        it 'restores multiple requesters without existing email' do
          allow_any_instance_of(User).to receive(:user_emails).and_return([])
          allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
          post(:restore_multiple, params: construct_params({ ids: @valid_ids })[:params])
          expect(response.status).to eq(202)
          expect(JSON.parse(response.body)).to have_key('success')
          expect(JSON.parse(response.body)['success']).to eq([@user1.id, @user2.id])
        end

        it 'returns 400 when ids parameter is missing' do
          expect { post(:restore_multiple, params: construct_params({})[:params]) }.to raise_error(ActionController::ParameterMissing)
        end

        it 'returns 400 when too many ids are provided' do
          post(:restore_multiple, params: construct_params({ ids: @too_many_ids })[:params])
          expect(response.status).to eq(400)
        end

        it 'returns 400 when at least one id is invalid' do
          post(:restore_multiple, params: construct_params({ ids: "#{@invalid_id},#{@user1.id}" })[:params])
          expect(response.status).to eq(400)
        end

        context 'when account is in MSP mode', account_mode: :msp do
          context 'when client is inactive' do
            let(:workspace) { create_workspaces({name: 'Inactive client', state: Workspace::WORKSPACE_STATE[:inactive]}).make_current }
            let(:user) { add_new_user(@account, { deleted: true, blocked: false, active: false, workspace_id: workspace.display_id }) }
            before do
              controller.instance_variable_set(:@current_workspace, workspace)
            end

            it 'returns 400' do
              post(:restore_multiple, params: construct_params({ ids: [user.id.to_s] })[:params])
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['code']).to eq('reactivate_contact_inactive_client')
            end
          end
        end
      end

      describe '#restore' do
        context 'when contact is already active' do
          it 'returns 400 with contact_already_active error' do
            requester = add_new_user(@account, { deleted: false, blocked: false, active: true })
            stub_private_api
            put(:restore, params: construct_params({ id: requester.id })[:params])
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['code']).to eq('contact_already_active')
            expect(parsed_response['message']).to eq('Contact is already active and cannot be restored.')
          end
        end

        context 'when contact is blocked' do
          it 'returns 400 with contact_blocked error' do
            requester = add_new_user(@account, { deleted: true, blocked: true, active: false })
            stub_private_api
            put(:restore, params: construct_params({ id: requester.id })[:params])
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['code']).to eq('contact_blocked')
            expect(parsed_response['message']).to eq('Blocked contacts cannot be restored.')
          end
        end

        context 'when contact is merged (has parent_id)' do
          it 'returns 400 with merged_contact_cannot_restore error' do
            parent_contact = add_new_user(@account, { deleted: false, blocked: false, active: true })
            merged_contact = add_new_user(@account, { deleted: true, blocked: false, active: false })
            # Avoid update_column; set parent_id via assignment and save
            merged_contact.parent_id = parent_contact.id
            merged_contact.save!(validate: false)
            stub_private_api
            put(:restore, params: construct_params({ id: merged_contact.id })[:params])
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['code']).to eq('merged_contact_cannot_restore')
            expect(parsed_response['message']).to eq('Merged contacts cannot be restored.')
          end
        end

        context 'when contact can be restored successfully' do
          it 'returns 200 and restores the contact' do
            allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
            allow_any_instance_of(Account).to(receive(:freshid_phase3_enabled?).and_return(true))
            allow_any_instance_of(User).to(receive(:create_freshid_v2_user).and_return(true))
            requester = add_new_user(@account, { deleted: true, blocked: false, active: false })
            stub_private_api
            put(:restore, params: construct_params({ id: requester.id })[:params])
            expect(response).to have_http_status(:ok)
            requester.reload
            expect(requester.deleted).to be_falsey
            # Note: active remains false until user activates via email link
            expect(requester.active).to be_falsey
          end
        end

      end
    end
  end

  describe 'contacts search' do
    let(:page) { 1 }
    let(:per_page) { 30 }
    let(:search_params) { { q: 'Joe', workspace_id: 2, order_by: 'name', order_type: 'asc', page: page, per_page: per_page} }  # Add necessary params
    let(:requester) { add_new_user(@account) }
    let(:user_results) { [requester].paginate(page: 1, per_page: 30) }
    let(:scope) { double('User') }

    context 'when search is successful' do
      it 'returns contacts from search, with q' do
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(user_results)
        get(:es_search, params: controller_params(search_params)[:params])
        expect(response).to have_http_status(:ok)
      end

      context 'when account mode is MSP', account_mode: :msp do
        it 'calls the search method with correct parameters and belongs_to_workspace_id from params' do
          expect(Search::V2::QueryHandler).to receive(:new).with(hash_including(es_params: hash_including(freshquery: include("~@all: '#{search_params[:q]}' AND helpdesk_agent:false AND belongs_to_workspace_ids:#{search_params[:workspace_id]}")))).and_call_original
          allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(user_results)
          get(:es_search, params: controller_params(search_params)[:params])
          expect(response).to have_http_status(:ok)
        end
      end

      it 'returns contacts from search, with q and page 2' do
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([].paginate(page: 2, per_page: 30))
        get(:es_search, params: controller_params(search_params.merge(page: 2))[:params])
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when search raises an exception' do
      it 'fallback to database' do
        stub_private_api
        allow_any_instance_of(Search::V2::AbstractController).to receive(:search).and_raise(StandardError, 'Elasticsearch error')
        get(:es_search, params: controller_params(search_params)[:params])
        assert_response(200)
      end
    end
  end

  describe '#move_workspace', account_mode: :msp do
    let(:requester) { add_new_user(@account) }
    let(:contact) { add_new_user(@account, { deleted: false, blocked: false, active: true }) }
    let(:inactive_contact) { add_new_user(@account, { deleted: false, blocked: false, active: false }) }
    let(:blocked_contact) { add_new_user(@account, { deleted: false, blocked: true, active: true }) }
    let(:target_workspace) { create_workspaces({ name: Faker::Name.name, state: Workspace::WORKSPACE_STATE[:active] }) }
    let(:test_workspace) { create_workspaces({ name: Faker::Name.name, state: Workspace::WORKSPACE_STATE[:active] }) }
    let(:target_workspace_inactive) { create_workspaces({ name: Faker::Name.name, state: Workspace::WORKSPACE_STATE[:inactive] }) }

    it 'should be able to reassign contact to another workspace' do
      stub_private_api
      put(:move_workspace, params: construct_params({ id: contact.id, 'belongs_to_workspace_ids': [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], 'target_workspace_id': target_workspace.display_id })[:params])
      assert_response(200)
      response_data = JSON.parse(response.body)['requester']
      expect(response_data['belongs_to_workspace_ids']).to eq([target_workspace.display_id])
    end

    it 'should be able to reassign contact to another workspace when tickets are not assigned to contact' do
      stub_private_api
      allow(contact).to receive(:tickets).and_return(nil)
      put(:move_workspace, params: construct_params({ id: contact.id, 'belongs_to_workspace_ids': [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], 'target_workspace_id': target_workspace.display_id })[:params])
      assert_response(200)
      response_data = JSON.parse(response.body)['requester']
      expect(response_data['belongs_to_workspace_ids']).to eq([target_workspace.display_id])
    end

    it 'should fail when reassigning from any other client' do
      contact.workspace_users.create(workspace_id: test_workspace.display_id)
      put(:move_workspace, params: construct_params({ id: contact.id, 'belongs_to_workspace_ids': [test_workspace.display_id], 'target_workspace_id': target_workspace.display_id })[:params])
      assert_response(400)
    end

    it 'should fail when reassign contact to inactive workspace' do
      put(:move_workspace, params: construct_params({ id: contact.id, 'belongs_to_workspace_ids': [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], 'target_workspace_id': target_workspace_inactive.display_id })[:params])
      assert_response(400)
    end

    it 'should fail when reassign contact to invalid workspace' do
      put(:move_workspace, params: construct_params({ id: contact.id, 'belongs_to_workspace_ids': [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], 'target_workspace_id': 9999 })[:params])
      assert_response(400)
    end

    # it 'should fail when contact has tickets assigned' do
    #   FactoryBot.create(:ticket, account_id: @account.id, subject: Faker::Name.name, ticket_type: 'Service Request', requester_id: contact.id)
    #   contact.workspace_users.create(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    #   put(:move_workspace, params: construct_params({ id: contact.id, 'belongs_to_workspace_ids': [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], 'target_workspace_id': target_workspace.display_id })[:params])
    #   assert_response(400)
    # end
  end

  it 'should return a matching records if query containing single qoute and asterisk' do
    query = "\"first_name:'Arihant's * Kumar * Jain'\""
    add_new_user(@account, email: 'testuser@fw.com', name: "Arihant's * Kumar * Jain")
    expect_any_instance_of(SearchService::Client).to receive(:query) do |_args1, args2, _args3|
      @parsed_query = JSON.parse(args2)['freshquery']
    end
    get :index, params: controller_params(query: query)[:params]
    assert_response(200)
    expect(@parsed_query).to include("first_name: 'Arihant\\'s * Kumar * Jain'")
    expect(parsed_response['requesters'].size).to(eq(1))
    expect(parsed_response['requesters'].first['first_name']).to(eq("Arihant's * Kumar * Jain"))
  end

  describe 'Convert to agent' do
    let(:msp_client) { create_workspaces(display_id: 3) }
    let(:contact) { add_new_user(@account, { deleted: false, blocked: false, active: true }) }
    let(:deleted) { add_new_user(@account, { deleted: true, blocked: false, active: false }) }
    let(:blocked) { add_new_user(@account, { deleted: false, blocked: true, active: false }) }
    let(:contact_workspace_user) { contact.workspace_users.create(workspace_id: msp_client.display_id) }
    let(:contact_msp) { add_new_user(@account, { deleted: false, blocked: false, active: true, workspace_id: '3' }) }

    context 'should not convert to agent' do
      it 'when it is a deleted agent' do
        put(:convert_to_agent, params: construct_params(id: deleted.id)[:params])
        expect(response.status).to eq(404)
      end

      it 'when it is a blocked agent' do
        put(:convert_to_agent, params: construct_params(id: blocked.id)[:params])
        expect(response.status).to eq(404)
      end
    end

    context 'MSP', account_mode: :msp do
      context 'should not convert' do

        # it 'agent does not belongs to workspace_id 3' do
        #   put(:convert_to_agent, params: construct_params(id: contact.id)[:params])
        #   expect(response.status).to eq(400)
        #   expect(JSON.parse(response.body)['code']).to eq('convert_to_agent_invalid_client')
        # end
      end

      context 'should convert to agent' do
        # it 'occasional agent if belongs to workspace_id 3' do
        #   put(:convert_to_agent, params: construct_params(id: contact_workspace_user.user_id, occasional: true)[:params])
        #   assert_response(200)
        #   expect(JSON.parse(response.body).dig('agent', 'occasional')).to be true
        # end
        #
        # it 'full time agent if belongs to workspace_id 3' do
        #   put(:convert_to_agent, params: construct_params(id: contact_workspace_user.user_id, occasional: false)[:params])
        #   assert_response(200)
        #   expect(JSON.parse(response.body).dig('agent', 'occasional')).to be false
        # end
        it 'should convert to agent private api' do
          stub_private_api
          put(:convert_to_agent, params: construct_params(id: contact_msp.id)[:params])
          expect(response.status).to eq(200)
          expect(JSON.parse(response.body).dig('agent', 'agent_id')).to be_present
        end

        it 'should cleanup non-global workspace privileges when converting to agent' do
          # Create contact with workspace_privileges for multiple workspaces
          contact_with_privs = add_new_user(@account, { deleted: false, blocked: false, active: true, workspace_id: 3 })

          # Create additional workspace
          additional_workspace = @account.workspaces.create({
            display_id: 4,
            name: Faker::Name.name,
            state: Workspace::WORKSPACE_STATE[:active],
            template_type: Workspace::TEMPLATE_TYPE[:hr]
          })

          # Create workspace_privileges for different workspaces (including non-global)
          contact_with_privs.workspace_privileges.create!(workspace_id: additional_workspace.display_id)

          # Verify initial state - contact should have multiple workspace_privileges
          expect(contact_with_privs.workspace_privileges.count).to eq(1)

          # Convert to agent
          stub_private_api
          put(:convert_to_agent, params: construct_params(id: contact_with_privs.id)[:params])

          # Verify response
          expect(response.status).to eq(200)
          expect(JSON.parse(response.body).dig('agent', 'agent_id')).to be_present

          # Reload and verify workspace_privileges
          contact_with_privs.reload

          # Verify only global workspace privilege exists
          expect(contact_with_privs.workspace_privileges.count).to eq(1)
          expect(contact_with_privs.workspace_privileges.first.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          expect(contact_with_privs.workspace_privileges.where.not(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).exists?).to be false
        end
      end
    end

    context 'ITSM', account_mode: :itsm do
      context 'should convert to agent' do
        it 'should not allow occasional param' do
          put(:convert_to_agent, params: construct_params(id: contact.id, occasional: true)[:params])
          expect(response.status).to eq(400)
          response_body = JSON.parse(response.body)
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors'].first.slice('field', 'code')).to eq({
            'field' => 'occasional',
            'code' => 'invalid_field'
          })
        end

        it 'should convert to agent - Occasional' do
          put(:convert_to_agent, params: construct_params(id: contact.id)[:params])
          expect(response.status).to eq(200)
          expect(JSON.parse(response.body).dig('agent', 'occasional')).to be true
        end
      end

      context 'load configs' do
        it 'should create load configs' do
          stub_public_api
          allow(Users::WorkloadConfigUtility).to receive(:seed_default_workload_config?).and_return(true)
          allow_any_instance_of(User).to receive(:safe_send).and_return(true)
          allow(Account.current).to receive(:route_iq_enabled?).and_return(true)
          put(:convert_to_agent, params: construct_params(id: contact.id)[:params])
          expect(response.status).to eq(200)
          contact.reload
          expect(contact.workload_configs).to be_present
        end

        it 'should not create load configs when add_load_configs? returns false' do
          stub_public_api
          allow(Users::WorkloadConfigUtility).to receive(:seed_default_workload_config?).and_return(false)
          put(:convert_to_agent, params: construct_params(id: contact.id)[:params])
          expect(response.status).to eq(200)
          user = account.users.find_by(id: contact.id)
          expect(user.workload_configs).to be_empty
        end
      end

      context 'workspace privileges' do
        it 'should create global workspace privilege when converting to agent' do
          # Create contact without global workspace privilege
          contact_with_privs = add_new_user(@account, { deleted: false, blocked: false, active: true })

          # Create additional workspace
          additional_workspace = @account.workspaces.create({
            display_id: 5,
            name: Faker::Name.name,
            state: Workspace::WORKSPACE_STATE[:active],
            template_type: Workspace::TEMPLATE_TYPE[:it]
          })

          # Create workspace_privileges for different workspaces (but not global)
          contact_with_privs.workspace_privileges.create!(workspace_id: additional_workspace.display_id)
          contact_with_privs.workspace_privileges.create!(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          # Verify initial state - contact should have workspace_privileges but no global one
          initial_count = contact_with_privs.workspace_privileges.count
          expect(initial_count).to be > 0
          expect(contact_with_privs.workspace_privileges.where(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).exists?).to be false

          # Convert to agent
          put(:convert_to_agent, params: construct_params(id: contact_with_privs.id)[:params])

          # Verify response
          expect(response.status).to eq(200)
          expect(JSON.parse(response.body).dig('agent', 'id')).to be_present

          # Reload and verify workspace_privileges
          contact_with_privs.reload

          # For ITSM, verify that global workspace privilege is created
          # Note: ITSM creates global workspace privilege but doesn't explicitly cleanup non-global ones
          expect(contact_with_privs.workspace_privileges.where(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).exists?).to be true
          # Other workspace privileges may still exist (ITSM doesn't cleanup non-global ones)
          expect(contact_with_privs.workspace_privileges.count).to be >= 1
        end
      end
    end
  end

  describe 'Reactivate user' do
    let(:user) { add_new_user(@account, { deleted: true, blocked: false, active: false }) }
    let(:active_user) { add_new_user(@account, { deleted: false, blocked: false, active: true }) }
    let(:workspace) { create_workspaces({name: 'Inactive client', state: Workspace::WORKSPACE_STATE[:inactive]}).make_current }
    let(:contact_workspace_user) { user.workspace_users.create(workspace_id: workspace.display_id) }

    context 'when reactivating a user msp mode', account_mode: :msp do
      # it 'should reactivate the user' do
      #   put(:restore, params: construct_params({ id: user.id })[:params])
      #   expect(response.status).to eq(200)
      #   expect(JSON.parse(response.body)['requester']['active']).to be true
      # end

      it 'should not reactivate a user of inactive client' do
        controller.instance_variable_set(:@current_workspace, workspace)
        allow_any_instance_of(ApiContactsController).to(receive(:fetch_current_workspace).and_return(workspace))
        put(:restore, params: construct_params({ id: contact_workspace_user.user_id })[:params])
        expect(response.status).to eq(400)
        expect(JSON.parse(response.body)['code']).to eq('reactivate_contact_inactive_client')
      end
    end

    it 'should not reactivate a non-deleted user' do
      put(:restore, params: construct_params({ id: active_user.id })[:params])
      expect(response.status).to eq(400)
    end

    it 'should not reactivate a non-existent user' do
      put(:restore, params: construct_params({ id: 0 })[:params])
      expect(response.status).to eq(404)
    end
  end

  describe 'Contact Export' do
    let(:active_user) { add_new_user(@account, { active: true, deleted: false }) }
    let(:deactivated_user) { add_new_user(@account, { active: false, deleted: true }) }
    let(:valid_itsm_export_params) do
      { all_contacts: true, export_fields: { 'first_name': 'First Name', 'last_name': 'Last Name', 'job_title': 'Title' },
        custom_fields: {}, data_hash: [{ 'condition': 'workspace_state', 'operator': 'is', 'value': 1, 'type': 'default' }] }
    end
    let(:invalid_itsm_export_params) do
      { all_contacts: true, export_fields: { 'first_name': 'First Name', 'last_name': 'Last Name', 'field_xxx': 'xxxx' },
        custom_fields: {}, data_hash: [{ 'condition': 'workspace_state', 'operator': 'is', 'value': 1, 'type': 'default' }] }
    end
    let(:valid_msp_export_params) do
      { all_contacts: true, export_fields: { 'workspace_id': 'Client ID', 'workspace_name': 'Client Name', 'first_name': 'First Name', 'last_name': 'Last Name', 'job_title': 'Title' },
        custom_fields: {}, data_hash: [{ 'condition': 'workspace_state', 'operator': 'is', 'value': 1, 'type': 'default' }] }
    end
    let(:invalid_msp_export_params) do
      { all_contacts: true, export_fields: { 'workspace_id': 'Client ID', 'workspace_name': 'Client Name', 'first_name': 'First Name', 'last_name': 'Last Name', 'field_xxx': 'xxxx' },
        custom_fields: {}, data_hash: [{ 'condition': 'workspace_state', 'operator': 'is', 'value': 1, 'type': 'default' }] }
    end

    describe 'GET #configure_export' do
      before do
        stub_private_api
        allow(controller).to receive(:current_user).and_return(get_admin)
      end

      context 'when account mode is ITSM' do
        it 'renders a JSON response with allowed ITSM export fields' do
          get :configure_export, params: construct_params({})[:params]
          expect(response).to have_http_status(:ok)
          json_response = JSON.parse(response.body)
          expect(json_response['export_fields']).to be_present
          expect(json_response['export_fields'][0]).to eq({'default_field' => true, 'label' => 'Active', 'value' => 'deleted'})
          expect(json_response['export_fields'][1]).to eq({'default_field' => true, 'label' => 'First Name', 'value' => 'first_name'})
          expect(json_response['export_fields'][2]).to eq({'default_field' => true, 'label' => 'Last Name', 'value' => 'last_name'})
        end
      end

      context 'when account mode is MSP', account_mode: :msp do
        it 'renders a JSON response with allowed MSP export fields' do
          get :configure_export, params: construct_params({})[:params]
          expect(response).to have_http_status(:ok)
          json_response = JSON.parse(response.body)
          expect(json_response['export_fields']).to be_present
          expect(json_response['export_fields'][0]).to eq({'default_field' => true, 'label' => 'Client ID', 'value' => 'workspace_id'})
          expect(json_response['export_fields'][1]).to eq({'default_field' => true, 'label' => 'Client Name', 'value' => 'workspace_name'})
          expect(json_response['export_fields'][2]).to eq({'default_field' => true, 'label' => 'Active', 'value' => 'deleted'})
        end
      end

      context 'when locale is other than en' do
        before do
          allow_any_instance_of(User).to receive(:language) .and_return('fr')
        end

        it 'should return the localized department export fields in response' do
          get(:configure_export, params: controller_params({})[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response['export_fields']).to include(hash_including('label' => 'Actif'))
        end
      end
    end

    describe 'POST #export' do
      context 'when user has export privilege' do
        before do
          stub_private_api
          allow(controller).to receive(:current_user).and_return(get_admin)
          allow(User).to receive(:current).and_return(get_admin)
        end

        it 'enqueues export job for valid params' do
          post :export, params: construct_params({}, valid_itsm_export_params)[:params]
          expect(response).to have_http_status(:accepted)
        end

        it 'returns an error for invalid export fields' do
          post :export, params: construct_params({}, invalid_itsm_export_params)[:params]
          expect(response.status).to eq(400)
          json_response = JSON.parse(response.body)
          expect(json_response['errors'].first['message']).to match(%r{Unexpected/invalid field in request})
        end

        it 'should not validate export params when old_sandbox flag is true' do
          allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
          post :export, params: construct_params({}, invalid_itsm_export_params)[:params]
          expect(response).to have_http_status(:accepted)
        end
      end

      context 'when user has export privilege and account mode is MSP', account_mode: :msp do
        before do
          stub_private_api
          allow(controller).to receive(:current_user).and_return(get_admin)
          allow(User).to receive(:current).and_return(get_admin)
        end

        it 'enqueues export job for valid params' do
          msp_export_params = { all_contacts: true, export_fields: { 'workspace_id': 'Client ID', 'workspace_name': 'Client Name', 'first_name': 'First Name',
                                                                     'last_name': 'Last Name', 'job_title': 'Title' }, custom_fields: {}, data_hash: [] }
          add_new_user(@account, { deleted: false, helpdesk_agent: false, user_role: nil, workspace_id: 2 })
          Sidekiq::Testing.inline! do
            post :export, params: construct_params({}, msp_export_params)[:params]
          end
          expect(response).to have_http_status(:accepted)
        end

        it 'enqueues export job for valid params but respond_to? returns false' do
          user = add_new_user(@account, deleted: false, helpdesk_agent: false, user_role: nil, workspace_id: 2)

          export_fields = {
            'workspace_id': 'Client ID',
            'workspace_name': 'Client Name',
            'first_names': 'First Name',
            'last_name': 'Last Name',
            'job_title': 'Title'
          }

          customer_export = ::Export::Customer.new(export_fields.to_h.invert, current_account.host, 'contact')

          # Set internal instance variables required for build_csv_string
          customer_export.instance_variable_set(:@csv_hash, export_fields.to_h.invert)
          customer_export.instance_variable_set(:@headers, export_fields.values)

          # Optionally stub fetch_users to yield a controlled record
          allow(customer_export).to receive_message_chain(:fetch_users, :find_each).and_yield(user)
          allow(user).to receive(:respond_to?).with('first_names').and_return(false)
          allow(user).to receive(:respond_to?).and_call_original

          Sidekiq::Testing.inline! do
            csv_string = customer_export.send(:build_csv_string)
            expect(csv_string).to include('First Name')
          end
        end

        it 'raises an error when Account.current.all_contacts returns nil' do
          msp_export_params = { all_contacts: true, export_fields: { 'workspace_id': 'Client ID', 'workspace_name': 'Client Name', 'first_name': 'First Name',
                                                                     'last_name': 'Last Name', 'job_title': 'Title' }, custom_fields: {}, data_hash: [] }
          add_new_user(@account, { deleted: false, helpdesk_agent: false, user_role: nil, workspace_id: 2 })
          allow_any_instance_of(Account).to receive(:all_contacts).and_return(nil)
          expect do
            Sidekiq::Testing.inline! do
              post :export, params: construct_params({}, msp_export_params)[:params]
            end
          end.to raise_error(NoMethodError)
        end

        it 'enqueues export job if all_contacts is false' do
          msp_export_params = { all_contacts: false, export_fields: { 'workspace_id': 'Client ID', 'workspace_name': 'Client Name', 'first_name': 'First Name',
                                                                     'last_name': 'Last Name', 'job_title': 'Title' }, custom_fields: {}, data_hash: [] }
          add_new_user(@account, { deleted: false, helpdesk_agent: false, user_role: nil, workspace_id: 2 })
          Sidekiq::Testing.inline! do
            post :export, params: construct_params({}, msp_export_params)[:params]
          end
          expect(response).to have_http_status(:accepted)
        end

        it 'returns an error for invalid export fields' do
          post :export, params: construct_params({}, invalid_msp_export_params)[:params]
          expect(response.status).to eq(400)
          json_response = JSON.parse(response.body)
          expect(json_response['errors'].first['message']).to match(%r{Unexpected/invalid field in request})
        end
      end

      context 'when user lacks export privilege' do
        it 'returns a 403 error' do
          allow_any_instance_of(User).to receive(:privilege?).with(:export_contacts, options: { check_for_any_workspace: true }).and_return(false)
          post :export, params: construct_params({}, valid_itsm_export_params)[:params]
          expect(response).to have_http_status(:forbidden)
          json_response = JSON.parse(response.body)
          expect(json_response['code']).to eq('access_denied')
        end
      end
    end
  end

  describe '#toggle_opt_out_of_analytics' do
    let(:contact) { add_new_user(@account) }

    it 'disables analytics tracking for the user and logs the activity' do
      post :toggle_opt_out_of_analytics, params: { id: contact.id }, as: :json
      expect(@account.activities.last.description).to be_eql('user.privacy.activities.opt_out_of_analytics.long')
      analytics_disabled = contact.reload.analytics_disabled?
      expect(analytics_disabled).to be_truthy
      expect(response).to have_http_status(:ok)
      expect(parsed_response['analytics_opt_in']).to be_falsey
    end

    context 'when user is already opted out of analytics' do
      before do
        contact.toggle_opt_out_of_analytics
      end

      it 'enables analytics tracking for the user and logs the activity' do
        post :toggle_opt_out_of_analytics, params: { id: contact.id }, as: :json
        expect(@account.activities.last.description).to be_eql('user.privacy.activities.opt_in_for_analytics.long')
        analytics = contact.reload.analytics_disabled?
        expect(analytics).to be_eql(false)
        expect(response).to have_http_status(:ok)
        expect(parsed_response['analytics_opt_in']).to be_truthy
      end
    end

    it 'returns an error message when opting out of analytics fails' do
      allow_any_instance_of(User).to receive(:toggle_opt_out_of_analytics).and_return(false)
      post :toggle_opt_out_of_analytics, params: { id: contact.id }, as: :json
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['code']).to eq('opt_out_of_analytics_failed')
    end
  end

  describe '#validate_contact_email_domain' do
    context 'when account mode is MSP', account_mode: :msp do
      before do
        @amazon_ws = create_workspaces(name: "amazon@#{Time.now.to_i}", primary: false)
        @flipkart_ws = create_workspaces(name: "flipkart@#{Time.now.to_i}", primary: false)
        create_permissible_domain(ws_id: @amazon_ws.display_id, domains: ['amazon.com'])
        create_permissible_domain(ws_id: @flipkart_ws.display_id, domains: ['flipkart.com'])
      end

      it "create contact - If the domain mapping belongs to the client which is same as contact's client, it's allowed to create a contact" do
        params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: 'contact@amazon.com', belongs_to_workspace_ids: [@amazon_ws.display_id] }
        post :create, params: construct_params({}, params_hash)[:params]
        expect(response.status).to eq(201)
      end

      it "create contact - If the domain is not mapped to any client, it's allowed" do
        params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: 'contact@tcs.com', belongs_to_workspace_ids: [@amazon_ws.display_id] }
        post :create, params: construct_params({}, params_hash)[:params]
        expect(response.status).to eq(201)
      end

      it 'create contact - If the domain mapping belongs to another client – throw validation error - private api' do
        allow(Current).to receive(:private_api?).and_return(true)
        params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: 'contact@flipkart.com', belongs_to_workspace_ids: [@amazon_ws.display_id] }
        post :create, params: construct_params({}, params_hash)[:params]
        expect(response.status).to eq(400)
        expect(parse_response(response.body)['errors'].first['message']).to eq("Cannot create a contact with email domain belonging to another Client (#{@flipkart_ws.name})")
      end

      it 'create contact - If the domain mapping belongs to another client – throw validation error - public api' do
        allow(Current).to receive(:private_api?).and_return(false)
        params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: 'contact@flipkart.com', belongs_to_workspace_ids: [@amazon_ws.display_id] }
        post :create, params: construct_params({}, params_hash)[:params]
        expect(response.status).to eq(400)
        expect(parse_response(response.body)['errors'].first['message']).to eq("Cannot create a contact with email domain belonging to another Client with workspace_id=#{@flipkart_ws.display_id}")
      end

      it 'update contact - If the domain mapping belongs to another client – throw validation error - private api' do
        allow(Current).to receive(:private_api?).and_return(true)
        contact = add_new_user(@account, { email: 'contact@amazon.com', workspace_id: @amazon_ws.display_id })
        params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: 'contact@flipkart.com', belongs_to_workspace_ids: [@amazon_ws.display_id] }
        put :update, params: construct_params({id: contact.id}, params_hash)[:params]
        expect(response.status).to eq(400)
        expect(parse_response(response.body)['errors'].first['message']).to eq("Cannot update email as this email domain belongs to another Client (#{@flipkart_ws.name})")
      end

      it 'update contact - If the domain mapping belongs to another client – throw validation error - public api' do
        allow(Current).to receive(:private_api?).and_return(false)
        contact = add_new_user(@account, { email: 'contact@amazon.com', workspace_id: @amazon_ws.display_id })
        params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: 'contact@flipkart.com', belongs_to_workspace_ids: [@amazon_ws.display_id] }
        put :update, params: construct_params({id: contact.id}, params_hash)[:params]
        expect(response.status).to eq(400)
        expect(parse_response(response.body)['errors'].first['message']).to eq("Cannot update email as this email domain belongs to another Client with workspace_id=#{@flipkart_ws.display_id}")
      end

      it 'change client of contact - If the domain mapping belongs to another client – throw validation error - private api' do
        allow(Current).to receive(:private_api?).and_return(true)
        contact = add_new_user(@account, { email: 'contact@flipkart1.com', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        # domain flipkart1.com is now added to flipkart client
        create_permissible_domain(ws_id: @flipkart_ws.display_id, domains: ['flipkart1.com'])
        put(:move_workspace, params: construct_params({ id: contact.id, 'belongs_to_workspace_ids': [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], 'target_workspace_id': @amazon_ws.display_id })[:params])
        expect(response.status).to eq(400)
        expect(parse_response(response.body)['errors'].first['message']).to eq("Cannot change the client to #{@amazon_ws.name} as the contact's email domain is mapped to another client (#{@flipkart_ws.name})")
      end

      it 'change client of contact - If the domain mapping belongs to another client – throw validation error - public api' do
        allow(Current).to receive(:private_api?).and_return(false)
        contact = add_new_user(@account, { email: 'contact@flipkart1.com', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        # domain flipkart1.com is now added to flipkart client
        create_permissible_domain(ws_id: @flipkart_ws.display_id, domains: ['flipkart1.com'])
        put(:move_workspace, params: construct_params({ id: contact.id, 'belongs_to_workspace_ids': [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], 'target_workspace_id': @amazon_ws.display_id })[:params])
        expect(response.status).to eq(400)
        expect(parse_response(response.body)['errors'].first['message']).to eq("Cannot change the client id to #{@amazon_ws.display_id} as the contact's email domain is mapped to another Client with workspace_id=#{@flipkart_ws.display_id}")
      end

      it 'change client of contact - If the domain workspace and target workspace is same should not throw validation error - private api' do
        allow(Current).to receive(:private_api?).and_return(true)
        contact = add_new_user(@account, { email: 'contact@flipkart1.com', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        put(:move_workspace, params: construct_params({ id: contact.id, 'belongs_to_workspace_ids': [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], 'target_workspace_id': Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })[:params])
        expect(response.status).to eq(200)
      end

      it 'change client of contact - If the domain workspace and target workspace is same should not throw validation error - public api' do
        allow(Current).to receive(:private_api?).and_return(false)
        contact = add_new_user(@account, { email: 'contact@flipkart1.com', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        put(:move_workspace, params: construct_params({ id: contact.id, 'belongs_to_workspace_ids': [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], 'target_workspace_id': Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })[:params])
        expect(response.status).to eq(200)
      end

      it '#workspace_changed? returns false if last workspace_user is nil' do
        contact = add_new_user(@account, { email: 'contact@amazon.com', workspace_id: @amazon_ws.display_id })
        allow(contact.workspace_users).to receive(:last).and_return(nil)
        expect { contact.workspace_changed? }.not_to raise_error
        expect(contact.workspace_changed?).to be false
      end
    end
  end

  describe '#validate_contact_emails_domain' do

    let(:amazon_ws) { create_workspaces(name: "amazon@#{Time.now.to_i}", primary: false) }
    let(:flipkart_ws) { create_workspaces(name: "flipkart@#{Time.now.to_i}", primary: false) }

    context 'when account mode is MSP', account_mode: :msp do
      before do
        create_permissible_domain(ws_id: amazon_ws.display_id, domains: ['amazon.com'])
        create_permissible_domain(ws_id: flipkart_ws.display_id, domains: ['flipkart.com'])
      end

      describe '#create' do
        context "when secondary email domain belongs to the contact's client" do
          it 'creates the contact' do
            params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: 'contact@tcs.com', secondary_emails: ['secondary@amazon.com'], belongs_to_workspace_ids: [amazon_ws.display_id] }
            post :create, params: construct_params({}, params_hash)[:params]
            expect(response).to have_http_status(:created)
          end
        end

        context 'when secondary email domain is not mapped to any client' do
          it 'creates the contact' do
            params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: 'contact@tcs.com', secondary_emails: ['secondary@unknown.com'], belongs_to_workspace_ids: [amazon_ws.display_id] }
            post :create, params: construct_params({}, params_hash)[:params]
            expect(response).to have_http_status(:created)
          end
        end

        context 'when secondary email domain belongs to another client' do
          context 'private api' do
            it 'throws a validation error' do
              stub_private_api
              params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: 'contact@tcs.com', secondary_emails: ['secondary@flipkart.com'], belongs_to_workspace_ids: [amazon_ws.display_id] }
              post :create, params: construct_params({}, params_hash)[:params]
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors'].first['message']).to eq("Cannot create a contact with secondary email's domain belonging to another Client (#{flipkart_ws.name})")
            end
          end

          context 'public api' do
            it 'throws a validation error' do
              stub_public_api
              params_hash = { first_name: Faker::Name.name.split(' ')[0], primary_email: 'contact@tcs.com', secondary_emails: ['secondary@flipkart.com'], belongs_to_workspace_ids: [amazon_ws.display_id] }
              post :create, params: construct_params({}, params_hash)[:params]
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors'].first['message']).to eq("Cannot create a contact with secondary email's domain belonging to another Client with workspace_id=#{flipkart_ws.display_id}")
            end
          end
        end
      end

      describe '#update' do
        context 'when secondary email domain belongs to another client' do
          context 'private api' do
            it 'throws a validation error' do
              stub_private_api
              primary_email = "contact#{Time.now.to_i}@amazon.com"
              contact = add_new_user(@account, { email: primary_email, workspace_id: amazon_ws.display_id, user_emails_attributes: { '0': { 'email': primary_email, '_destroy': '', 'primary_role': '1'},
                                                                                                                                     '1': { 'email': 'secondary@flipkart1.com', 'primary_role': '0'} } })
              params_hash = { first_name: Faker::Name.name.split(' ')[0], secondary_emails: ['secondary@flipkart.com'], belongs_to_workspace_ids: [amazon_ws.display_id] }
              put :update, params: construct_params({id: contact.id}, params_hash)[:params]
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors'].first['message']).to eq("Cannot update a contact with secondary email's domain belonging to another Client (#{flipkart_ws.name})")
            end
          end

          context 'public api' do
            it 'throws a validation error' do
              stub_public_api
              primary_email = "contact#{Time.now.to_i}@amazon.com"
              contact = add_new_user(@account, { email: primary_email, workspace_id: amazon_ws.display_id, user_emails_attributes: { '0': { 'email': primary_email, '_destroy': '', 'primary_role': '1'},
                                                                                                                                     '1': { 'email': 'secondary@flipkart1.com', 'primary_role': '0'} } })
              params_hash = { first_name: Faker::Name.name.split(' ')[0], secondary_emails: ['secondary@flipkart.com'], belongs_to_workspace_ids: [amazon_ws.display_id] }
              put :update, params: construct_params({id: contact.id}, params_hash)[:params]
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors'].first['message']).to eq("Cannot update a contact with secondary email's domain belonging to another Client with workspace_id=#{flipkart_ws.display_id}")
            end
          end
        end
      end

      describe '#change_client' do
        context 'when secondary email domain belongs to another client' do
          context 'private api' do
            it 'throws a validation error' do
              stub_private_api
              primary_email = "contact#{Time.now.to_i}@test.com"
              contact = add_new_user(@account, { email: primary_email, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, user_emails_attributes: { '0': { 'email': primary_email, '_destroy': '', 'primary_role': '1'},
                                                                                                                                                        '1': { 'email': 'secondary@flipkart1.com', 'primary_role': '0'} }})
              # domain flipkart1.com is now added to flipkart client
              create_permissible_domain(ws_id: flipkart_ws.display_id, domains: ['flipkart1.com'])
              params_hash = { id: contact.id, 'belongs_to_workspace_ids': [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], 'target_workspace_id': amazon_ws.display_id }
              put(:move_workspace, params: construct_params(params_hash)[:params])
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors'].first['message']).to eq("Cannot change the client to #{amazon_ws.name} as the contact's secondary email domain is mapped to another client (#{flipkart_ws.name})")
            end
          end

          context 'public api' do
            it 'throws a validation error' do
              stub_public_api
              primary_email = "contact#{Time.now.to_i}@test.com"
              contact = add_new_user(@account, { email: primary_email, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, user_emails_attributes: { '0': { 'email': primary_email, '_destroy': '', 'primary_role': '1'},
                                                                                                                                                        '1': { 'email': 'secondary@flipkart1.com', 'primary_role': '0'} }})
              # domain flipkart1.com is now added to flipkart client
              create_permissible_domain(ws_id: flipkart_ws.display_id, domains: ['flipkart1.com'])
              params_hash = { id: contact.id, 'belongs_to_workspace_ids': [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], 'target_workspace_id': amazon_ws.display_id }
              put(:move_workspace, params: construct_params(params_hash)[:params])
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors'].first['message']).to eq("Cannot change the client id to #{amazon_ws.display_id} as the contact's secondary email domain is mapped to another Client with workspace_id=#{flipkart_ws.display_id}")
            end
          end
        end

        context 'when secondary email domain workspace and target workspace is same' do
          context 'private api' do
            it 'should not throw validation error' do
              stub_private_api
              primary_email = "contact#{Time.now.to_i}@flipkart1.com"
              contact = add_new_user(@account, { email: primary_email, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, user_emails_attributes: { '0': { 'email': primary_email, '_destroy': '', 'primary_role': '1'},
                                                                                                                                                        '1': { 'email': 'secondary@flipkart1.com', 'primary_role': '0'} }})
              params_hash = { id: contact.id, 'belongs_to_workspace_ids': [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], 'target_workspace_id': Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
              put(:move_workspace, params: construct_params(params_hash)[:params])
              expect(response).to have_http_status(:ok)
            end
          end

          context 'public api' do
            it 'should not throw validation error' do
              stub_public_api
              primary_email = "contact#{Time.now.to_i}@flipkart1.com"
              contact = add_new_user(@account, { email: primary_email, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, user_emails_attributes: { '0': { 'email': primary_email, '_destroy': '', 'primary_role': '1'},
                                                                                                                                                        '1': { 'email': 'secondary@flipkart1.com', 'primary_role': '0'} }})
              params_hash = { id: contact.id, 'belongs_to_workspace_ids': [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], 'target_workspace_id': Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
              put(:move_workspace, params: construct_params(params_hash)[:params])
              expect(response).to have_http_status(:ok)
            end
          end
        end
      end
    end
  end

  describe '#verify_email' do
    before do
      stub_private_api
    end

    let(:test_primary_email) { "primary_#{Faker::Internet.email}" }
    let(:test_secondary_email) { "secondary_#{Faker::Internet.email}" }
    let(:contact) do
      user = add_new_user(@account, { email: test_primary_email, user_emails_attributes: {
        '0': { 'email': test_primary_email, '_destroy': '', 'primary_role': '1'},
        '1': { 'email': test_secondary_email, 'primary_role': '0'}
      }})
      user.user_emails.each { |ue| ue.update(verified: false) }
      user.reload
    end

    context 'when the verify_email action is called by passing email as params' do
      it 'should verify the secondary email and change the secondary to primary email for the user' do
        put :verify_email, params: {id: contact.id, email: test_secondary_email}, format: :json
        expect(response).to have_http_status(:no_content)
        expect(contact.user_emails.find_by(email: test_secondary_email).primary_role).to be_truthy
      end

      it 'should return 404 item not found error if the given email does not exist' do
        test_mail = Faker::Internet.email
        put :verify_email, params: {id: contact.id, email: test_mail }, format: :json
        expect(response).to have_http_status(:not_found)
      end

      it 'should return 404 user not found error if the given email is valid but the user ID is invalid' do
        put :verify_email, params: {id: -1, email: test_secondary_email }, format: :json
        expect(response).to have_http_status(:not_found)
      end

      it 'should return 400 if the given email is already the primary email' do
        put :verify_email, params: {id: contact.id, email: test_primary_email}, format: :json
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['errors'].first['message']).to eq(I18n.t('contacts.email_cant_be_primary'))
      end

      it 'should return 400 if one of the user emails is verified' do
        user_email = contact.user_emails.find_by(email: test_secondary_email)
        user_email.update!(primary_role: true, verified: true)
        put :verify_email, params: {id: contact.id, email: test_primary_email}, format: :json
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['errors'].first['message']).to eq(I18n.t('contacts.email_cant_be_primary'))
      end
    end
  end
  describe '#validatable_workspace_id' do
    controller(ApiContactsController) do
      public :validatable_workspace_id
    end
    it 'returns valid workspace id for permitted user' do
      workspace_id = 123
      allow(controller).to receive(:params).and_return({ workspace_id: workspace_id })
      expect(controller.send(:validatable_workspace_id)).to eq(workspace_id)
    end

    it 'returns nil for invalid workspace id' do
      allow(controller).to receive(:params).and_return({ workspace_id: nil })
      expect(controller.send(:validatable_workspace_id)).to be_nil
    end

    context 'when belongs_to_workspace_id is 0' do
      before do
        allow(controller).to receive(:params).and_return({ belongs_to_workspace_id: '0' })
      end

      it 'returns GLOBAL_WORKSPACE_DISPLAY_ID' do
        expect(controller.validatable_workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end
    end
  end
  describe '#construct_freshquery' do
    context 'when Workspace.current.display_id is present' do
      before do
        primary_workspace = @account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
        allow_any_instance_of(Workspace).to receive(:current).and_return(primary_workspace)
      end

      it 'includes belongs_to_workspace_ids in the query' do
        query = controller.send(:construct_freshquery)
        expect(query.to_s).to include('belongs_to_workspace_ids')
        expect(query.to_s).to include(Workspace.primary_workspace_display_id.to_s)
      end
    end

    context 'when Workspace.current.display_id is not present' do
      before do
        allow(Workspace).to receive(:current).and_return(nil)
      end

      it 'does not include belongs_to_workspace_ids in the query' do
        query = controller.send(:construct_freshquery)
        expect(query.to_s).not_to include('belongs_to_workspace_ids')
      end
    end
  end
  describe 'workspace_id resolution via collect_workspace_id' do
    context 'when account mode is ITSM', account_mode: :itsm do
      let(:contact) { add_new_user(@account, { deleted: false, helpdesk_agent: false, user_role: nil }) }
      let(:agent) { add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id) }

      before do
        login_as(get_admin)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      end

      context 'when no workspace params are passed for contacts' do
        it 'successfully shows contact by resolving workspace from user record' do
          get :show, params: construct_params({ id: contact.id })[:params]
          expect(response).to have_http_status(:ok)
          res = JSON.parse(response.body)['requester']
          expect(res['id']).to eq(contact.id)
        end

        it 'successfully updates contact by resolving workspace from user record' do
          params_hash = { first_name: 'Updated Name' }
          put :update, params: construct_params({ id: contact.id }, params_hash)[:params]
          expect(response).to have_http_status(:ok)
          res = JSON.parse(response.body)['requester']
          expect(res['first_name']).to eq('Updated Name')
        end

        it 'successfully deletes contact by resolving workspace from user record' do
          delete :destroy, params: construct_params({ id: contact.id })[:params]
          expect(response).to have_http_status(:no_content)
          contact.reload
          expect(contact.deleted).to be_truthy
        end
      end

      context 'when no workspace params are passed for agents' do
        it 'successfully shows agent by resolving workspace from user record' do
          get :show, params: construct_params({ id: agent.id })[:params]
          expect(response).to have_http_status(:ok)
          res = JSON.parse(response.body)['requester']
          expect(res['id']).to eq(agent.id)
        end
      end

      context 'when user does not exist' do
        it 'returns 404 for show action when workspace resolution fails' do
          non_existent_id = 9999999
          get :show, params: construct_params({ id: non_existent_id })[:params]
          expect(response).to have_http_status(:not_found)
        end

        it 'returns 404 for update action when workspace resolution fails' do
          non_existent_id = 9999999
          params_hash = { first_name: 'Updated Name' }
          put :update, params: construct_params({ id: non_existent_id }, params_hash)[:params]
          expect(response).to have_http_status(:not_found)
        end

        it 'returns 404 for destroy action when workspace resolution fails' do
          non_existent_id = 9999999
          delete :destroy, params: construct_params({ id: non_existent_id })[:params]
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    context 'when account mode is MSP', account_mode: :msp do
      let(:contact_msp) { add_new_user(@account, { deleted: false, helpdesk_agent: false, user_role: nil, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }) }
      let(:agent_msp) { add_new_user(@account, {helpdesk_agent: true, workspace_id: ::ApiWorkspaceConstants::DEFAULT_MSP_WORKSPACE_ID}) }

      before do
        login_as(get_admin)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      end

      context 'when no workspace params are passed for contacts' do
        it 'successfully shows contact by resolving workspace from user record' do
          get :show, params: construct_params({ id: contact_msp.id })[:params]
          expect(response).to have_http_status(:ok)
          res = JSON.parse(response.body)['requester']
          expect(res['id']).to eq(contact_msp.id)
          expect(res['belongs_to_workspace_ids']).to eq(contact_msp.workspace_users.pluck(:workspace_id))
        end

        it 'successfully updates contact by resolving workspace from user record' do
          params_hash = { first_name: 'Updated Name MSP', belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] }
          put :update, params: construct_params({ id: contact_msp.id }, params_hash)[:params]
          expect(response).to have_http_status(:ok)
          res = JSON.parse(response.body)['requester']
          expect(res['first_name']).to eq('Updated Name MSP')
        end

        it 'successfully deletes contact by resolving workspace from user record' do
          delete :destroy, params: construct_params({ id: contact_msp.id })[:params]
          expect(response).to have_http_status(:no_content)
          contact_msp.reload
          expect(contact_msp.deleted).to be_truthy
        end
      end

      context 'when no workspace params are passed for agents' do
        it 'successfully shows agent by resolving workspace from user record' do
          get :show, params: construct_params({ id: agent_msp.id })[:params]
          expect(response).to have_http_status(:ok)
          res = JSON.parse(response.body)['requester']
          expect(res['id']).to eq(agent_msp.id)
        end
      end

      context 'when user does not exist' do
        it 'returns 404 for show action when workspace resolution fails' do
          non_existent_id = 9999999
          get :show, params: construct_params({ id: non_existent_id })[:params]
          expect(response).to have_http_status(:not_found)
        end

        it 'returns 404 for update action when workspace resolution fails' do
          non_existent_id = 9999999
          params_hash = { first_name: 'Updated Name MSP', belongs_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] }
          put :update, params: construct_params({ id: non_existent_id }, params_hash)[:params]
          expect(response).to have_http_status(:not_found)
        end

        it 'returns 404 for destroy action when workspace resolution fails' do
          non_existent_id = 9999999
          delete :destroy, params: construct_params({ id: non_existent_id })[:params]
          expect(response).to have_http_status(:not_found)
        end
      end
    end
  end
  describe '#validate_reactivate_for_msp' do
    controller(ApiContactsController) do
      public :validate_reactivate_for_msp
    end

    let(:params) { {} }

    before do
      allow(controller).to receive(:params).and_return(params)
    end

    context 'when belongs_to_workspace_id is not present' do
      it 'renders error if workspace is not active' do
        allow(Workspace).to receive(:current).and_return(double(active?: false))
        expect(controller).to receive(:render_request_error).with(:reactivate_contact_inactive_client, 400)
        controller.validate_reactivate_for_msp
      end

      it 'does not render error if workspace is active' do
        allow(Workspace).to receive(:current).and_return(double(active?: true))
        expect(controller).not_to receive(:render_request_error)
        controller.validate_reactivate_for_msp
      end

      it 'renders error if Workspace.current is nil' do
        allow(Workspace).to receive(:current).and_return(nil)
        expect(controller).to receive(:render_request_error).with(:reactivate_contact_inactive_client, 400)
        controller.validate_reactivate_for_msp
      end
    end

    context 'when belongs_to_workspace_id is present and is 0' do
      let(:params) { { belongs_to_workspace_id: '0' } }

      it 'skips workspace validation' do
        expect(controller).not_to receive(:render_request_error)
        controller.validate_reactivate_for_msp
      end
    end

    context 'when belongs_to_workspace_id is present and is not 0' do
      let(:params) { { belongs_to_workspace_id: '5' } }

      it 'renders error if workspace is not active' do
        allow(Workspace).to receive(:current).and_return(double(active?: false))
        expect(controller).to receive(:render_request_error).with(:reactivate_contact_inactive_client, 400)
        controller.validate_reactivate_for_msp
      end

      it 'does not render error if workspace is active' do
        allow(Workspace).to receive(:current).and_return(double(active?: true))
        expect(controller).not_to receive(:render_request_error)
        controller.validate_reactivate_for_msp
      end
    end
  end

  describe '#validate_workspace_exists', account_mode: :msp do
    let(:client) { create_client(@account) }
    let(:contact) { add_new_user(@account, {workspace_id: client.display_id}) }

    before do
      login_as(get_admin)
    end

    context 'when belongs_to_workspace_id is zero (all contacts mode)' do
      it 'skips validation and return contacts successfully' do
        get :index, params: controller_params(belongs_to_workspace_id: '0')[:params]
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when both belongs_to_workspace_id and workspace_id are not present' do
      it 'validates workspace exists and return contacts successfully' do
        get :index, params: controller_params[:params]
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when belongs_to_workspace_id is present and is not zero' do
      it 'validates workspace exists and return contacts from given workspace successfully' do
        get :index, params: controller_params(belongs_to_workspace_id: client.display_id)[:params]
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when workspace_id is present and is not zero' do
      it 'validates workspace exists and return contacts from given workspace successfully' do
        get :index, params: controller_params(workspace_id: client.display_id)[:params]
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when workspace is archived (soft delete)' do
      before do
        client.update!(state: Workspace::INACTIVE_STATE)
        client.update!(state: Workspace::ARCHIVED_STATE)
      end

      it 'returns invalid client id error' do
        get :index, params: controller_params(workspace_id: client.display_id)[:params]
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['errors'].first['message']).to eq(I18n.t('errors.messages.invalid_id', id: client.display_id))
      end
    end

    context 'when workspace does not exist (hard delete)' do
      let(:non_exist_client_id) { Faker::Number.number(digits: 3) }
      it 'returns client deleted error' do
        get :index, params: controller_params(belongs_to_workspace_id: non_exist_client_id)[:params]
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['errors'].first['message']).to eq(I18n.t('errors.messages.invalid_id', id: non_exist_client_id))
      end
    end
  end

  describe '#get_user_by_ids' do
    before do
      allow(controller).to receive(:current_user).and_return(get_admin)
      allow(controller).to receive(:render) do
        controller.response_body = controller.instance_variable_get(:@json_response)
      end
    end
    let(:json_response) { JSON.parse(controller.instance_variable_get(:@json_response)) }

    context 'when ids param is blank' do
      it 'returns success true with empty results' do
        get :get_user_by_ids, params: { q: [] }
        expect(controller).to have_received(:render).with('/json_response')
        expect(json_response['success']).to eq(true)
        expect(json_response['results']).to eq([])
      end
    end

    context 'when valid ids are provided' do
      let(:ids) { %w[1 2] }
      let(:mocked_users) do
        [{ id: 1, name: 'Alice' }, { id: 2, name: 'Bob' }]
      end

      before do
        # Stub the internal helper to isolate controller logic
        allow(controller).to receive(:get_user_details_by_ids).with(ids).and_return(mocked_users)
      end

      it 'returns the user list in json response' do
        get :get_user_by_ids, params: { q: ids }
        expect(controller).to have_received(:render).with('/json_response')
        parsed = JSON.parse(controller.instance_variable_get(:@json_response))
        expect(parsed['success']).to eq(true)
        expect(parsed['results']).to eq([{ 'id' => 1, 'name' => 'Alice' }, { 'id' => 2, 'name' => 'Bob' }])
      end
    end
  end

  context '#get_user_details_by_ids' do
    let(:account_double) { instance_double('Account') }
    let(:user1) { double('User', id: 1, name: 'Alice') }
    let(:user2) { double('User', id: 2, name: 'Bob') }

    before do
      allow(::Account).to receive(:current).and_return(account_double)
      allow(account_double).to receive(:all_users).and_return(User)
    end

    it 'filters ids correctly and returns formatted user data' do
      relation = double('ActiveRecord::Relation')
      allow(User).to receive(:where).and_return(relation)
      allow(relation).to receive(:select).and_return([user1, user2])
      result = controller.send(:get_user_details_by_ids, %w[1 2])
      expect(User).to have_received(:where).with(id: [1, 2])
      expect(result).to eq([{ id: 1, name: 'Alice' }, { id: 2, name: 'Bob' }])
    end

    it 'handles comma-separated string input' do
      relation = double('ActiveRecord::Relation')
      allow(User).to receive(:where).and_return(relation)
      allow(relation).to receive(:select).and_return([user1, user2])
      result = controller.send(:get_user_details_by_ids, '1,2')
      expect(User).to have_received(:where).with(id: [1, 2])
      expect(result).to eq([{ id: 1, name: 'Alice' }, { id: 2, name: 'Bob' }])
    end

    it 'ignores blank ids and returns empty array if no valid ids' do
      relation = double('ActiveRecord::Relation')
      allow(User).to receive(:where).and_return(relation)
      allow(relation).to receive(:select).and_return([])
      result = controller.send(:get_user_details_by_ids, ['', nil, ' '])
      expect(User).to have_received(:where).with(id: [])
      expect(result).to eq([])
    end
  end

  def create_permissible_domain(ws_id:, domains:)
    ws = Account.current.workspaces.find_by(display_id: ws_id)
    ws.helpdesk_permissible_domains.destroy_all
    ws.clear_helpdesk_permissible_domains_from_cache
    domains.each do |domain|
      domain_record = Account.current.helpdesk_permissible_domains.new
      domain_record.workspace_id = ws_id
      domain_record.domain = domain
      domain_record.save!
    end
  end
end
