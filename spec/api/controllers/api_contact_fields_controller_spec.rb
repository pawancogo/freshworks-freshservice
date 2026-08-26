# frozen_string_literal: true
# rubocop:disable Cop/CopDisableFinder, Rails/HttpPositionalArguments

require 'spec_helper'
RSpec.describe ApiContactFieldsController, type: :controller, v2_controller: true do
  include JsonPattern
  include ContactFieldsTestHelper
  def wrap_cname(params)
    { :api_contact_field => params }
  end
  before do
    setup
  end
  before_all do
    @account.reload
  end
  it "contact field index" do
    json = {}
    get(:index, controller_params)
    assert_response(200)
    contact_fields = @account.contact_form.contact_fields
    pattern = contact_fields.map { |contact_field| contact_field_pattern(contact_field) }
    json["requester_fields"] = pattern.ordered!
    match_json(json)
  end
  it "index with privilege" do
    begin
      (get(:index, controller_params)
      assert_response(200)
      expect((JSON.parse(response.body)["requester_fields"].count > 1)).to be_truthy)
    ensure

    end
  end
  it "contact field index with all custom field types" do
    json = {}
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
    json["requester_fields"] = pattern.ordered!
    match_json(json)
  end
  it "contact with amp value in drop down" do
    json = {}
    create_contact_field(cf_params(:type => "text", :field_type => "custom_dropdown", :label => "ampdropdown", :editable_in_signup => "true"))
    created_dd_field = @account.contact_form.fields.find_by(:name => "cf_ampdropdown")
    (1..3).each do |val|
      choice_val = created_dd_field.custom_field_choices.new(:value => ("Opt & #{val}"), :position => val)
      choice_val.account_id = @account.id
      choice_val.save
    end
    get(:index, controller_params)
    assert_response(200)
    contact_fields = @account.reload.contact_form.contact_fields
    pattern = contact_fields.map { |contact_field| contact_field_pattern(contact_field) }
    json["requester_fields"] = pattern.ordered!
    match_json(json)
  end
  it "index ignores pagination" do
    get(:index, controller_params(:per_page => 1, :page => 2))
    assert_response(200)
    expect((JSON.parse(response.body).count == 1)).to be_truthy
  end
  it "contact field meta" do
    get(:meta, controller_params(:version => "_"))
    assert_response(200)
    result = JSON.parse(response.body).symbolize_keys
    expected_response = { :department_field_required => (@account.contact_fields.find_by(:name => "department")&.required_for_agent?) }
    expect(result).to(eq(expected_response))
  end
  it "contact field meta with business agent" do
    begin
      (allow_any_instance_of(Account).to(receive(:business_agent_type_addon?).and_return(true))
      allow_any_instance_of(User).to(receive(:business_agent?).and_return(true))
      get(:meta, controller_params(:version => "_"))
      assert_response(200)
      result = JSON.parse(response.body).symbolize_keys
      expected_response = { :department_field_required => (@account.contact_fields.find_by(:name => "department")&.required_for_agent?) }
      expect(result).to(eq(expected_response)))
    ensure

    end
  end

  it 'Contact field index with old sandbox account' do
    allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
    get(:index, controller_params)
    assert_response(200)
  end

  it 'should able to access for user with view contacts privilege' do
    view_contact_role = create_role( privilege_list: [:view_contacts])
    view_contact_agent = add_test_agent(@account, { user_roles_attributes: [{role_id: view_contact_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }] })
    log_in(view_contact_agent)
    allow(controller).to receive(:current_user).and_return(User.current)
    get(:index, controller_params)
    assert_response(200)
    expect(JSON.parse(response.body)['requester_fields']).to be_present
  end

  it 'Contact field index - private api', account_mode: :msp do
    allow(Current).to receive(:private_api?).and_return(true)
    get(:index, controller_params)
    assert_response(200)
    requester_fields = JSON.parse(response.body)['requester_fields']
    expect(requester_fields[0]).to have_key('dom_type')
  end

  it 'Contact field index - public api', account_mode: :msp do
    get(:index, controller_params)
    assert_response(200)
    requester_fields = JSON.parse(response.body)['requester_fields']
    expect(requester_fields[0]).not_to have_key('dom_type')
  end

  it 'Contact fields translated to french - private api', account_mode: :msp do
    allow(Current).to receive(:private_api?).and_return(true)
    allow_any_instance_of(User).to receive(:language).and_return('fr')
    get(:index, controller_params)
    assert_response(200)
    requester_fields = JSON.parse(response.body)['requester_fields']
    expect(requester_fields[0]['label']).to eq('Prénom')
    expect(requester_fields[1]['label']).to eq('Nom')
    expect(requester_fields[2]['label']).to eq('Titre')
  end

  context 'With hr_data_management_config enabled' do
  before do
    @user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:all_admins], view_access_role_ids: [], edit_access_role_ids: [])
    @user_field_group2 = UserFieldGroup.create!(label: 'test fg 2', visibility: UserFieldGroup::visibilities[:all_admins], view_access_role_ids: [], edit_access_role_ids: [])
  end

  it 'It should throw validation error if include params is invalid' do
    get(:index, params: controller_params(include: 'user_field_group1'))
    assert_response(400)
  end

  it 'should not return user field groups if include params is not present' do
    get(:index, params: controller_params[:params])
    expect(JSON.parse(response.body)['user_field_groups']).not_to be_present
  end

  it 'It should return basic and additional info field groups along with requester fields' do
    admin = add_test_esm_agent(@account, role: Role.find_by(name: 'Account Admin').id)
    log_in(admin)
    privilege = User.current.workspace_privileges.find_by(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    privilege.update(privilege_scope: { PRIVILEGES[:view_field_groups].to_s => [UserFieldGroup.find_by(label: 'Basic Information').id, UserFieldGroup.find_by(label: 'Additional Information').id] })
    get(:index, controller_params(include: 'user_field_groups'))
    assert_response(200)
  end

  it 'It should return basic and additional info field groups along with requester fields' do
    admin = add_test_esm_agent(@account, role: Role.find_by(name: 'Account Admin').id)
    log_in(admin)
    privilege = User.current.workspace_privileges.find_by(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    privilege.destroy
    get(:index, controller_params(include: 'user_field_groups'))
    assert_response(200)
  end

  it 'It should have user_field_group_id for requester fields' do
    get(:index, params: controller_params[:params])
    assert_response(200)
    json_response = JSON.parse(response.body)
    expect(json_response['requester_fields'].map { |f| f['user_field_group_id'] }.count).to eq(User.current.viewable_contact_fields.count)
  end

  it 'contact field meta' do
    get(:meta, controller_params(version: '_'))
    assert_response(200)
    result = JSON.parse(response.body).symbolize_keys
    expected_response = { department_field_required: (@account.contact_fields.find_by(name: 'department')&.required_for_agent?) }
    expect(result).to(eq(expected_response))
  end

  it 'contact field meta with business agent' do
    allow_any_instance_of(Account).to(receive(:business_agent_type_addon?).and_return(true))
    allow_any_instance_of(User).to(receive(:business_agent?).and_return(true))
    get(:meta, controller_params(version: '_'))
    assert_response(200)
    result = JSON.parse(response.body).symbolize_keys
    expected_response = { department_field_required: (@account.contact_fields.find_by(name: 'department')&.required_for_agent?) }
    expect(result).to(eq(expected_response))
  end

  it 'contact field meta' do
    allow_any_instance_of(described_class).to(receive(:scoper).and_return([Account.current.contact_fields.first]))
    allow_any_instance_of(Account).to(receive(:business_agent_type_addon?).and_return(true))
    allow_any_instance_of(User).to(receive(:business_agent?).and_return(true))
    get(:meta, controller_params(version: '_'))
    assert_response(200)
  end
end

end
