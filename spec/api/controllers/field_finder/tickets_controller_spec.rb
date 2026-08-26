# frozen_string_literal: true
require 'spec_helper'
RSpec.describe FieldFinder::TicketsController, type: :controller, v2_controller: true do
  include ::CommonConstants
  include FieldTestHelper
  before do
    setup
  end
  before_all do
    @nested_field = create_and_fetch_nested_field
    @dropdown_field = create_and_fetch_dropdown_field
    @category_field = Helpdesk::TicketField.find_by(field_type: (Helpdesk::TicketField::DEFAULT_CATEGORY))
  end
  it "fetch choices for dropdown field" do
    get(:fetch_choices, controller_params(field_type: CommonConstants::FIELD_TYPES_BY_NAME[:custom_field], field_id: @dropdown_field.id, search_params: ""))
    assert_first_value_is_loaded(@dropdown_field.picklist_values)
    assert_response(200)
  end
  it "fetch choices for dropdown field wihtout manage tickets privilage private api" do
    begin
      (stub_private_api
      role = create_role(name: Faker::Name.name, privilege_list: (["manage_changes"]))
      role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"] }]
      user = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, "X")
      get(:fetch_choices, controller_params(field_type: CommonConstants::FIELD_TYPES_BY_NAME[:custom_field], field_id: @dropdown_field.id, search_params: ""))
      assert_first_value_is_loaded(@dropdown_field.picklist_values)
      assert_response(200))
    ensure
      stub_public_api
    end
  end
  it "fetch choices for dropdown field with search param" do
    get(:fetch_choices, controller_params(field_type: CommonConstants::FIELD_TYPES_BY_NAME[:custom_field], field_id: @dropdown_field.id, search_params: @dropdown_field.picklist_values.first.value))
    assert_first_value_is_loaded(@dropdown_field.picklist_values)
    assert_response(200)
  end
  it "fetch choices for nested field" do
    get(:fetch_choices, controller_params(field_type: CommonConstants::FIELD_TYPES_BY_NAME[:custom_field], field_id: @nested_field.id, search_params: ""))
    assert_first_value_is_loaded(@nested_field.picklist_values)
    assert_response(200)
  end
  it "fetch choices second level nested field" do
    second_level_nested_field = @nested_field.nested_ticket_fields.first
    parent_picklist = @nested_field.picklist_values.first
    get(:fetch_choices, controller_params(field_type: CommonConstants::FIELD_TYPES_BY_NAME[:custom_field], parent_field_id: @nested_field.id, field_id: second_level_nested_field.id, parent_id: parent_picklist.id, search_params: ""))
    resp = assert_first_value_is_loaded(parent_picklist.sub_picklist_values)
    expect(resp[:results].size).to eq(4)
    expect(false).to(eq(resp[:more]))
    assert_response(200)
  end
  it "fetch choices for category field" do
    get(:fetch_choices, controller_params(field_type: CommonConstants::FIELD_TYPES_BY_NAME[:category_field], field_id: @category_field.id, search_params: ""))
    assert_first_value_is_loaded(Account.current.category_picklist_values)
    assert_response(200)
  end
  it "fetch choices for sub category field" do
    parent_picklist = Account.current.category_picklist_values.first
    get(:fetch_choices, controller_params(field_type: CommonConstants::FIELD_TYPES_BY_NAME[:category_field], parent_id: parent_picklist.id, search_params: ""))
    assert_first_value_is_loaded(parent_picklist.sub_picklist_values)
    assert_response(200)
  end

  it 'should return invalid field type error' do
    get(:fetch_choices, params: controller_params(field_type: 'dummy', field_id: @dropdown_field.id, search_params: '')[:params])
    expect(JSON.parse(response.body)).to eq({ 'description' => 'Validation failed', 'errors' => [{ 'field' => 'field_type', 'message' => 'Invalid field type', 'code' => 'invalid_value' }]})
  end

  private

  def assert_first_value_is_loaded(field_picklist_values)
    resp = JSON.parse(response.body, symbolize_names: true)
    first_picklist_choice_from_db = field_picklist_values.first
    first_picklist_choice_from_response = resp[:results].detect do |pf|
      (pf[:picklist_id] == first_picklist_choice_from_db.id)
    end
    assert_equal(first_picklist_choice_from_response[:name], first_picklist_choice_from_db.value)
    resp
  end
end
