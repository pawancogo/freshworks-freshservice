# frozen_string_literal: true
# rubocop:disable Cop/CopDisableFinder, Rails/HttpPositionalArguments

require 'spec_helper'
RSpec.describe AgentFieldsController, type: :controller, v2_controller: true do
  include JsonPattern
  include ContactFieldsTestHelper
  def wrap_cname(params)
    { :agent_field => params }
  end
  before do
    setup
  end
  before_all do
    @account.reload
  end
  it "contact field index" do
    get(:index, controller_params)
    assert_response(200)
    contact_fields = @account.contact_form.contact_fields
    pattern = contact_fields.map { |contact_field| contact_field_pattern(contact_field) }
    pattern.reject! { |field| field[:name].eql?('change_department_head') }
    expect(pattern.length).to eq(JSON.parse(response.body)['agent_fields'].length)
  end
  it "index with privilege" do
    begin
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_contacts, nil, options: ({ workspace_id: nil, account_level_access: false })).and_return(true)
      expect_any_instance_of(User).to receive(:privilege?).with(:manage_contacts, nil, options: ({ workspace_id: nil, account_level_access: false })).at_most(:once)
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).and_return(true)
      expect_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).at_most(:once)
      get(:index, controller_params)
      assert_response(200)
      expect((JSON.parse(response.body)['agent_fields'].count > 1)).to be_truthy
    ensure

    end
  end
  it "index without privilege" do
    begin
      (allow_any_instance_of(User).to receive(:privilege?).with(:manage_contacts, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).and_return(false)
      expect_any_instance_of(User).to receive(:privilege?).with(:manage_contacts, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).at_most(:once)
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).and_return(false)
      expect_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).at_most(:once)
      get(:index, controller_params)
      assert_response(403)
      match_json(request_error_pattern(:access_denied)))
    ensure

    end
  end
  it "contact field index with all custom field types" do
    create_contact_field(cf_params(:type => "text", :field_type => "custom_text", :label => "Area", :editable_in_signup => "true"))
    create_contact_field(cf_params(:type => "boolean", :field_type => "custom_checkbox", :label => "Metropolitian City", :editable_in_signup => "true"))
    create_contact_field(cf_params(:type => "date", :field_type => "custom_date", :label => "Joining date", :editable_in_signup => "true"))
    create_contact_field(cf_params(:type => "text", :field_type => "custom_dropdown", :label => "MCQ", :editable_in_signup => "true"))
    created_dd_field = @account.contact_form.fields.find_by(:name => "cf_mcq")
    (1..3).each do |val|
      choice_val = created_dd_field.custom_field_choices.new(:value => ("Choice #{val}"), :position => val)
      choice_val.account_id = @account.id
      choice_val.save
    end
    get(:index, controller_params)
    assert_response(200)
    contact_fields = @account.reload.contact_form.contact_fields
    pattern = contact_fields.map { |contact_field| contact_field_pattern(contact_field) }
    pattern.reject! { |field| field[:name].eql?('change_department_head') }
    expect(pattern.length).to eq(JSON.parse(response.body)['agent_fields'].length)
  end
  it "index ignores pagination" do
    get(:index, controller_params(:per_page => 1, :page => 2))
    assert_response(200)
    expect((JSON.parse(response.body)['agent_fields'].count > 1)).to be_truthy
  end

  it 'contact field index for old sandbox account' do
    allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
    create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'Department', editable_in_signup: 'true'))
    get(:index, controller_params)
    assert_response(200)
  end

  context 'With hr_data_management_config enabled' do
  before do
    @user_field_group = UserFieldGroup.create!(label: 'test fg 2', visibility: UserFieldGroup::visibilities[:all_admins], view_access_role_ids: [], edit_access_role_ids: [])
  end

  it 'It should return basic and additional info field groups along with agent fields' do
    stub_private_api
    admin = add_test_esm_agent(@account, role: Role.find_by(name: 'Account Admin').id)
    log_in(admin)
    privilege = User.current.workspace_privileges.find_by(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    privilege.update(privilege_scope: { PRIVILEGES[:view_field_groups].to_s => [UserFieldGroup.find_by(label: 'Basic Information').id, UserFieldGroup.find_by(label: 'Additional Information').id] })
    User.current.permissible_field_groups
    get(:index, controller_params(include: 'user_field_groups'))
    assert_response(200)
  end

  it 'It should return default field groups' do
    stub_private_api
    role_id = Role.find_by(name: 'Account Admin').id
    admin = add_test_esm_agent(@account, role: role_id)
    log_in(admin)
    user_field_group = UserFieldGroup.create!(label: 'Private group', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [role_id], edit_access_role_ids: [role_id])
    privilege = User.current.workspace_privileges.find_by(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    privilege.update(privilege_scope: { PRIVILEGES[:view_field_groups].to_s => [user_field_group.id] })
    User.current.permissible_field_groups
    get(:index, controller_params(include: 'user_field_groups'))
    user_field_groups = JSON.parse(response.body)['user_field_groups']
    expect(user_field_groups.present?).to be_truthy
    expect(user_field_groups.map { |grp| grp['label'] }.include?('Basic Information').present?).to be_truthy
    expect(user_field_groups.map { |grp| grp['label'] }.include?('Additional Information').present?).to be_truthy
    assert_response(200)
  end

  it 'It should throw validation error if include params is invalid' do
    get(:index, controller_params(include: 'user_field_group1'))
    assert_response(400)
  end

  it 'should not return user field groups if include params is not present' do
    get(:index, params: controller_params[:params])
    expect(JSON.parse(response.body)['user_field_groups']).not_to be_present
  end

  it 'It should have user_field_group_id for agent fields' do
    get(:index, controller_params(include: 'user_field_groups'))
    assert_response(200)
    json_response = JSON.parse(response.body)
    expect(json_response['agent_fields'].map { |f| f['user_field_group_id'] }.count).to eq(Account.current.contact_form.contact_fields.count - 1)
  end

  it 'It should have different label of msp enabled accounts' do
    Account.current.features.msp_plugin.create
    admin = add_test_esm_agent(@account, role: Role.find_by(name: 'Account Admin').id)
    log_in(admin)
    allow(User.current.workspace_privileges).to receive(:find_by).with(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).and_return(nil)
    User.current.permissible_field_groups
    get(:index, controller_params(include: 'user_field_groups'))
    assert_response(200)
    json_response = JSON.parse(response.body)
    expect(json_response['agent_fields'].map { |f| f['label_for_admins'] }).to include('Company')
    expect(json_response['agent_fields'].map { |f| f['label_for_admins'] }).to include('Can see all tickets from associated companies')
  end

  it 'It should have user_field_group_id for agent fields with private api' do
    create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'test_agent_fields_private_api', editable_in_signup: 'true', user_field_group_id: @user_field_group.id))
    stub_private_api
    get(:index, controller_params(include: 'user_field_groups'))
    assert_response(200)
  end
end

end
