# frozen_string_literal: true
require 'spec_helper'
require "#{Rails.root}/spec/support/contact_fields_helper.rb"
RSpec.describe FieldFinder::ContactsController, type: :controller, v2_controller: true do
  include ContactFieldsHelper
  include UsersTestHelper
  before do
    setup
  end
  it "fetch choices for dropdown field" do
    cf_field_name = Faker::Lorem.characters(number: 10)
    @dropdown_field = create_contact_field(cf_params(type: "text", field_type: "custom_dropdown", label: cf_field_name, editable_in_signup: "true"))
    created_dd_field = @account.contact_form.fields.find_by(name: ("cf_#{cf_field_name}"))
    (1..40).each do |val|
      choice_val = created_dd_field.custom_field_choices.new(value: ("Choice #{val}"), position: val)
      choice_val.account_id = @account.id
      choice_val.save
    end
    get(:fetch_choices, controller_params(field_id: @dropdown_field.id, search_params: ""))
    assert_first_value_is_loaded(@dropdown_field.custom_field_choices)
    assert_response(200)
  end

  # module owner should write the proper case
  it 'line coverage for dropdown field' do
    user = add_new_user(account)
    allow(User).to receive(:current).and_return(user)
    cf_field_name = Faker::Lorem.characters(number: 10)
    @dropdown_field = create_contact_field(cf_params(type: 'text', visible_in_portal: 'false', field_type: 'custom_dropdown', label: cf_field_name, editable_in_signup: 'true'))
    created_dd_field = @account.contact_form.fields.find_by(name: ("cf_#{cf_field_name}"))
    (1..40).each do |val|
      choice_val = created_dd_field.custom_field_choices.new(value: ("Choice #{val}"), position: val)
      choice_val.account_id = @account.id
      choice_val.save
    end
    get :fetch_choices, params: { field_id: @dropdown_field.id, search_params: '' }, format: :json
    assert_response(400)
  end

  private

  def assert_first_value_is_loaded(custom_field_values)
    resp = JSON.parse(response.body, symbolize_names: true)
    custom_field_values_from_db = custom_field_values.first
    first_field_value_from_response = resp[:results].detect { |cf| (cf[:id] == custom_field_values_from_db.value) }
    assert_equal(first_field_value_from_response[:name], custom_field_values_from_db.value)
    resp
  end
end
