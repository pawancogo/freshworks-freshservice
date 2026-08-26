# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Admin::ContactFieldsController do
	include ContactFieldsHelper
	include RolesHelper

	setup :activate_authlogic

  before_all do
    @user = []
    5.times { @user << add_new_user(@account) }
    @basic_information_group = @account.user_field_groups.find_by(name: UserFieldGroup::BASIC_INFORMATION_GROUP_NAME)
		@cf_date = create_contact_field(cf_params({ field_type: 'custom_date', label: 'Date', user_field_group_id: @basic_information_group.id }))
    @field_name = 'Testimony'
    @account.add_feature(:msp_plugin)
    @admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin] })
    @admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
  end

	before(:each) do
		login_admin
		@default_contact_fields = []
		@account.contact_form.fields.map { |field| @default_contact_fields << field.as_json.values.first }
	end

	def create_user_field_group(visibility)
    view_access_role_ids = [@admin_role1.id]
    edit_access_role_ids = [@admin_role2.id]
    UserFieldGroup.create!(label: 'delete test', visibility: visibility, view_access_role_ids: view_access_role_ids, edit_access_role_ids: edit_access_role_ids)
  end

	it 'should go to the index page' do
		get 'index'
		assert_response(200)
	end

	describe '#clear_memoized_cache' do
		it 'returns when Account.current.contact_form is nil' do
			account = double(id: @account.id, contact_form: nil)
			allow(Account).to receive(:current).and_return(account)

			expect { ContactField.new.clear_memoized_cache }.not_to raise_error
		end

		it 'clears contact_form cache ivars when preloaded clear is unavailable' do
			contact_form = Object.new
			contact_form.instance_variable_set(:@contact_fields, ['field'])
			contact_form.instance_variable_set(:@cf_aliases, ['cf_test'])
			contact_form.instance_variable_set(:@all_contact_fields, ['field'])
			contact_form.instance_variable_set(:@blob_fields, { 'cf_text' => 'value' })
			contact_form.instance_variable_set(:@contact_fields_from_cache, ['cached'])

			account = double(id: @account.id, contact_form: contact_form)
			allow(Account).to receive(:current).and_return(account)

			ContactField.new.clear_memoized_cache

			expect(contact_form.instance_variable_get(:@contact_fields)).to be_nil
			expect(contact_form.instance_variable_get(:@cf_aliases)).to be_nil
			expect(contact_form.instance_variable_get(:@all_contact_fields)).to be_nil
			expect(contact_form.instance_variable_get(:@blob_fields)).to be_nil
			expect(contact_form.instance_variable_get(:@contact_fields_from_cache)).to be_nil
		end
	end

	it 'should create a custom decimal field' do
		json_data = { jsonData: [cf_params({ type: 'decimal', field_type: 'custom_decimal', label: 'decimal_field', action: 'create' })].to_json }
		put :update, params: json_data
		cf_decimal = @account.contact_form.fields.find_by(label: 'decimal_field')
		cf_decimal.should_not be_nil
	end

	it 'should not create a custom decimal field with same name' do
		json_data = { jsonData: [cf_params({ type: 'decimal', field_type: 'custom_decimal', label: 'decimal_field', action: 'create' }), cf_params({ type: 'decimal', field_type: 'custom_decimal', label: 'decimal_field', action: 'create' })].to_json }
		put :update, params: json_data
		flash[:error].should =~ /Name has already been taken/
	end

	it 'should edit a custom decimal field' do
		field_group = create_user_field_group(UserFieldGroup::visibilities[:all_admins])
		decimal_field = create_contact_field(cf_params({ field_type: 'custom_decimal', label: 'decimal field', editable_in_signup: 'true', user_field_group_id: field_group.id }))
		json_data = { jsonData: [cf_update_params(decimal_field, { label: 'Employee salary', visible_in_portal: 'false', editable_in_portal: 'false', editable_in_signup: 'false', action: 'update' })].to_json }
		put :update, params: json_data
		cf_decimal = @account.contact_form.fields.find_by(label: 'Employee salary')
		cf_decimal.should_not be_nil
	ensure
		field_group.destroy
	end

	it 'should not return private field with flag' do
		field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins])
		decimal_field = create_contact_field(cf_params({ field_type: 'custom_decimal', label: 'decimal field', editable_in_signup: 'true', user_field_group_id: field_group.id }))
		cf_decimal = @account.contact_form.public_contact_fields_from_cache.select { |cf| cf.label.in?(decimal_field.label) }
		cf_decimal.should eql([])
	ensure
		field_group.destroy
	end

	# when Resque.inline = false, the corresponding field record will not get deleted from contact_field table 
	#   but attribute :deleted in contact_field table turns to "true"

	context "With hr_data_management_config enabled" do

    it 'should go to the index page' do
			get 'index', format: 'html'
			assert_response(200)
		end

		it 'should get all contact fields' do
			allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
			get 'index', format: 'json'
			assert_response(200)
			response_body = JSON.parse(response.body)
			response_contact_field_names = response_body.map { |item| item['contact_field']['name'] }
			account_contact_field_names = (@account.contact_form.all_freshid_fields + @account.contact_form.all_non_freshid_fields).pluck(:name)
			expect(response_contact_field_names).to eq(account_contact_field_names)
		end

		it 'should update field on passing validations' do
			test_user_field_group = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:all_admins], view_access_role_ids: [], edit_access_role_ids: [])
			test_field = create_contact_field(cf_params({ field_type: 'custom_date', label: 'test_field_12345', user_field_group_id: @basic_information_group.id}))
			contact_fields = []
			contact_fields.push(cf_update_params(test_field, { label: 'update_test', field_type: 'custom_date', user_field_group_id: test_user_field_group.id }).merge!(action: 'update'))

			put :update, params: { jsonData: contact_fields.to_json }, format: :json

			test_field.reload
			expect(test_field.label).to eq('update_test')
			expect(test_field.user_field_group_id).to eq(test_user_field_group.id)
		end

		it 'should not allow to update field with invalid user_field_group_id' do

			contact_fields = []
			contact_fields.push(cf_params({ id: @cf_date.id, label: 'test', user_field_group_id: 9999 }).merge!(action: 'update'))

			put :update, params: { jsonData: contact_fields.to_json }, format: :json

			flash[:error].should =~ /Invalid field group/
		end

		it 'should ignore fields in basic information group in case of agent fields update' do
			basic_information_group = @account.user_field_groups.find_by(name: UserFieldGroup::BASIC_INFORMATION_GROUP_NAME)
			basic_information_field = create_contact_field(cf_params({ field_type: 'custom_date', label: 'test_basic_information_group_validation', user_field_group_id: basic_information_group.id }))
			contact_fields = []
			contact_fields.push(cf_update_params(basic_information_field, { label: 'test', user_field_group_id: basic_information_group.id, field_options: { agent_field: true } }).merge!(action: 'update'))

			put :update, params: { jsonData: contact_fields.to_json }, format: :json

			contact_field = ContactField.find(basic_information_field.id)
			expect(contact_field.label).not_to eq('test')
		end

		it 'should allow to update only specific properties of fields in basic information group in case of requester fields update' do
			basic_information_group = @account.user_field_groups.find_by(name: UserFieldGroup::BASIC_INFORMATION_GROUP_NAME)
			basic_information_field = create_contact_field(cf_params({ field_type: 'custom_date', label: 'test_requester_fields_update', user_field_group_id: basic_information_group.id }))
			contact_fields = []
			contact_fields.push(cf_update_params(basic_information_field, { label: 'test', position: 3, user_field_group_id: basic_information_group.id, editable_in_signup: true, required_in_portal: true, field_options: { agent_field: false } }).merge!(action: 'update'))

			put :update, params: { jsonData: contact_fields.to_json }, format: :json

			contact_field = ContactField.find(basic_information_field.id)
			expect(contact_field.label).not_to eq('test')
			expect(contact_field.position).not_to eq(3)
			expect(contact_field.editable_in_signup).to eq(true)
			expect(contact_field.required_in_portal).to eq(true)
		end

		it 'should not allow to move any default field of additional information group into other groups (requester fields)' do
			additional_information_group = Account.current.user_field_groups.find_by(name: UserFieldGroup::ADDITIONAL_INFORMATION_GROUP_NAME)
			default_field = additional_information_group.contact_fields.find(&:default_field?)
			test_user_field_group = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
			contact_fields = []
			contact_fields.push(cf_update_params(default_field, { label: 'test', user_field_group_id: test_user_field_group.id, field_options: { agent_field: false } }).merge!(action: 'update'))

			put :update, params: { jsonData: contact_fields.to_json }, format: :json

			flash[:error].should =~ /Operation not permitted on default fields/
    end

    it 'should not allow to move any default field of additional information group into other groups (agent fields)' do
      additional_information_group = Account.current.user_field_groups.find_by(name: UserFieldGroup::ADDITIONAL_INFORMATION_GROUP_NAME)
      default_field = additional_information_group.contact_fields.find(&:default_field?)
      test_user_field_group = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
      contact_fields = []
      contact_fields.push(cf_update_params(default_field, { label: 'test', user_field_group_id: test_user_field_group.id, field_options: { agent_field: true } }).merge!(action: 'update'))

      put :update, params: { jsonData: contact_fields.to_json }, format: :json

      flash[:error].should =~ /Operation not permitted on default fields/
    end
	end

  context 'String to Blob Migration Cases' do

    it 'should update field on passing validations' do
       additional_information_group = Account.current.user_field_groups.find_by(name: UserFieldGroup::ADDITIONAL_INFORMATION_GROUP_NAME)
       tt_text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'tt text field', user_field_group_id: additional_information_group.id}))
       contact_fields = []
       contact_fields.push(cf_params({ field_type: 'custom_phone_number', label: 'tt ph number field', user_field_group_id: additional_information_group.id}).merge(action: 'create'),
                           cf_params({ field_type: 'custom_dropdown', label: 'str dropdown',
                                        custom_field_choices_attributes: [
                                                { value: 'First', position: 1, _destroy: 0 },
                                                { value: 'Second', position: 2, _destroy: 0 },
                                                { value: 'Third', position: 3, _destroy: 0 },
                                                { value: 'Tenth', position: 4, _destroy: 0 }], user_field_group_id: additional_information_group.id}).merge(action: 'create'))
       put :update, params: { jsonData: contact_fields.to_json }, format: :json
       ph_number_field = ContactField.find_by(name: 'cf_tt_ph_number_field')
	   str_dropdown = ContactField.find_by(name: 'cf_str_dropdown')
       expect(tt_text_field.column_name).to match(/^cf_tiny_text\d+$/)
       expect(str_dropdown.column_name).to match(/^cf_str\d+$/)
       expect(ph_number_field.column_name).to match(/^cf_tiny_text\d+$/)
       assert_response(302)
     end

     it 'should update tiny_text column values' do
        additional_information_group = @account.user_field_groups.find_by(name: UserFieldGroup::ADDITIONAL_INFORMATION_GROUP_NAME)
        tt_text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'tt text field', user_field_group_id: additional_information_group.id}))
        expect(tt_text_field.column_name.include?('cf_tiny_text')).to eq(true)
      end
  end

		def cf_update_params contact_field, options = {}
			{
				column_name: contact_field.id,
				contact_form_id: @account.contact_form.id,
				field_options: options[:field_options] || nil,
				field_type: contact_field.field_type,
				id: contact_field.id,
				label: options[:label] || contact_field.label,
				label_in_portal: options[:label_in_portal] || contact_field.label_in_portal,
				name: contact_field.name,
				position: rand(1..21),
				required_for_agent: options[:required_for_agent] || contact_field.required_for_agent,
				visible_in_portal: options[:visible_in_portal] || contact_field.visible_in_portal,
				editable_in_portal: options[:editable_in_portal] || contact_field.editable_in_portal,
				required_in_portal: options[:required_in_portal] || contact_field.required_in_portal,
				editable_in_signup: options[:editable_in_signup] || contact_field.required_in_portal,
				action: options[:action],
				user_field_group_id: options[:user_field_group_id] || contact_field.user_field_group_id
			}
		end

		def custom_flexifield options = {}
			testimony = @account.contact_form.fields.find_by(name: "cf_testimony").column_name
			date = @account.contact_form.fields.find_by(name: "cf_date").column_name
			contact_field_data = FactoryBot.build(:contact_field_data, 
												:contact_form_id => options[:def_id] || @account.contact_form.id,
												:user_id => options[:user_id],
												:"#{date}" => options[:date] || date_time,
												:"#{testimony}" => options[:testimony] || Faker::Lorem.words(number: 7).join(" "),
												:account_id => options[:account_id] || @account.id)
			contact_field_data.save
		end
end