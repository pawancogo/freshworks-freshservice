require 'spec_helper'

describe Admin::ContactFieldsController do
  include ContactFieldsHelper
	include Redis::PortalRedis

	setup :activate_authlogic

	before_all do
		@user = []
		5.times { @user << add_new_user(@account) }
		@cf_date = create_contact_field(cf_params({ :type=>"date", :field_type=>"custom_date", :label=>"Date"}))
		@field_name = "Testimony"
		@account.add_feature(:msp_plugin)
		@account.reload
	end

	before(:each) do
		login_admin
		@default_contact_fields = []
		contact_fields = ActiveSupport::JSON.decode @account.contact_form.fields.to_json
		contact_fields.each do |field|
	      field["contact_field"]['field_options'] = {}
	      field["contact_field"]['field_options']["required_for_agent"]= field["contact_field"]["required_for_agent"]
	      field["contact_field"]['field_options']["required_in_portal"]= field["contact_field"]["required_in_portal"]
	      field["contact_field"]['field_options']["visible_in_portal"]= field["contact_field"]["visible_in_portal"]
	      field["contact_field"]['field_options']["editable_in_portal"]= field["contact_field"]["editable_in_portal"]
	      field["contact_field"]['field_options']["editable_in_signup"]= field["contact_field"]["editable_in_signup"]
	      field["contact_field"]['field_options']["required_for_admin"]= field["contact_field"]["required_for_admin"]
	      field["contact_field"]['field_options']["required_in_agent_portal"]= field["contact_field"]["required_in_agent_portal"]
	      field["contact_field"]['field_options']["visible_in_agent_portal"]= field["contact_field"]["visible_in_agent_portal"]
	      field["contact_field"]['field_options']["editable_in_agent_portal"]= field["contact_field"]["editable_in_agent_portal"]
	      field["contact_field"]['field_options']["agent_field"] = field["contact_field"]["agent_field"]
			@default_contact_fields.push(field["contact_field"])
		end
	end

	it "should go to the index page" do
		allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
		get 'index'
		response.should render_template "admin/contact_fields/index"
		response.body.should =~ /Customizing your user fields/
	end

	it "should go to the contact fields json" do
		get 'index', :format => "json"
		data_json = JSON.parse(response.body)
		(data_json[0]['contact_field']['label']).should eql "First Name"
	end

	it "should create a custom field" do
      	allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
		key = Redis::RedisKeys.key(:portal_cache_version, @account.id)
		portal_version = get_portal_redis_key(key)
		put :update, params: { :jsonData => 
			@default_contact_fields.push(
				cf_params({ field_type: 'custom_paragraph', label: @field_name }).merge!(action: 'create'),
				cf_params({ field_type: 'custom_url', label: 'File URL', editable_in_signup: 'true'}).merge!(action: 'create'),
				cf_params({ field_type: 'custom_number', label: 'Number'}).merge!( action: 'create'),
				cf_params({ field_type: 'custom_dropdown', label: 'Category',
							custom_field_choices_attributes: [{ value: 'first', position: 1, _destroy: 0 }, { value: 'second', position: 2, _destroy: 0 }, { value: 'third', position: 3, _destroy: 0 }, { value: 'Last', position: 4, _destroy: 0 }]}).merge!( action: 'create')
			).to_json }
		cf_testimony = @account.contact_form.fields.find_by(name: "cf_testimony")
		cf_testimony.should_not be_nil

		# creating a new contact with custom field "Testimony"
		text = Faker::Lorem.paragraph
		add_custom_fields(@user[0],{:cf_testimony => text })
		user = @account.users.find(@user[0].id)
		user.send("cf_testimony").should eql(text)

		cf_file_url = @account.contact_form.fields.find_by(name: "cf_file_url")
		cf_file_url.should_not be_nil
		cf_file_url.editable_in_signup.should be_truthy

		cf_number = @account.contact_form.fields.find_by(name: "cf_number")
		cf_number.should_not be_nil
		parent_custom_field = @account.contact_form.fields.find_by(name: "cf_category")
		parent_custom_field.custom_field_choices.count.should eql(4)
		expect(portal_version).not_to eq(get_portal_redis_key(key))
	end

	it "should not create a custom field with same name" do
		put :update, params: { jsonData: @default_contact_fields.push(cf_params({ type: 'paragraph', field_type: 'custom_paragraph', label: @field_name }).merge!(action: 'create')).to_json }
		put :update, params: { jsonData:
			@default_contact_fields.push(
				cf_params({ type: 'paragraph', field_type: 'custom_paragraph', label: @field_name }).merge!(action: 'create')
			).to_json }
		flash[:error].should =~ /Name has already been taken/
	end

	it "should edit a custom and default field" do
		allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
		cf_org = create_contact_field(cf_params({ field_type: 'custom_text', label: 'Org details', editable_in_signup: 'true' }))
		cf_last = @account.contact_form.fields.find_by(name: "last_name")
		create_contact_field(cf_params({ field_type: 'custom_paragraph', label: @field_name }))
		#regex_condn = {"regex"=>{"pattern" => "^FreSh","modifier" => "i"}}

		put :update, params: { :jsonData => 
			@default_contact_fields.push(
				cf_update_params(cf_org, { label: 'Organization Details', visible_in_portal: 'false',
									editable_in_portal: 'false', editable_in_signup: 'false',
									action: 'update' }),
				cf_update_params(cf_last, { label_in_portal: 'Last Name', label: 'Last Name',
									required_for_agent: 'true', required_in_portal: 'true', action: 'update' })
			).to_json }
		
		cf_last.reload
		#cf_last.label_in_portal.should_not eql "Company Name" # default field labels cant be edited.
		cf_last.required_in_portal.should be_truthy
		cf_last.required_for_agent.should be_truthy

		cf_org.reload
		cf_org.label.should eql "Organization Details"
		cf_org.visible_in_portal.should be_falsey
		cf_org.editable_in_portal.should be_falsey
		cf_org.required_in_portal.should be_falsey
		cf_org.editable_in_signup.should be_falsey
		#cf_org.field_options.should eql(regex_condn)

		# creating a new contact with custom field "Testimony" and "Date"
		date = Time.zone.now.beginning_of_day
		text = Faker::Lorem.words(number: 4).join(" ")
		add_custom_fields(@user[1],{:cf_date => date, :cf_testimony => text})
		user = @account.users.find(@user[1].id)
		user.send("cf_date").should_not be_nil
		user.send("cf_testimony").should eql(text)
	end

	# when Resque.inline = true, the corresponding field record will get deleted completely from contact_field table
	it "should delete custom fields" do
		allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
		create_contact_field(cf_params({ type: 'paragraph', field_type: 'custom_paragraph', label: @field_name}))
		testimony = @account.contact_form.fields.find_by(name: "cf_testimony").column_name
		date = @account.contact_form.fields.find_by(name: "cf_date").column_name
		date1 = Time.zone.now.beginning_of_day
		text = Faker::Lorem.words(number: 4).join(" ")
		add_custom_fields(@user[2],{:cf_date => date1, :cf_testimony => text})
		# creating a new contact with wrong def_id
		custom_flexifield(@user[2],:contact_form_id)
		@user[2].flexifield_without_safe_access.should be_an_instance_of(ContactFieldData)

		cf_testimony = @account.contact_form.fields.find_by(name: "cf_#{@field_name}")
		Sidekiq::Testing.inline! do
			put :update, params: { :jsonData => @default_contact_fields.push(
				cf_update_params(@cf_date,{:type=>"date", :action=>"delete"}),
				cf_update_params(cf_testimony,{:type=>"paragraph", :action=>"delete"}) ).to_json }
		end
		
		@account.contact_form.fields.find_by(id: @cf_date.id).should be_nil

		@account.contact_form.fields.find_by(id: cf_testimony.id).should be_nil

		3.times do |x|
			if x != 2
				user = @account.users.find(@user[x].id)
				user.flexifield_without_safe_access[:"#{testimony}"].should be_nil
				user.flexifield_without_safe_access[:"#{date}"].should be_nil
			else
				user = @account.users.find(@user[x].id)
				user.flexifield_without_safe_access[:"#{testimony}"].should_not be_nil
				user.flexifield_without_safe_access[:"#{date}"].should_not be_nil
			end
		end
	end

	# when Resque.inline = false, the corresponding field record will not get deleted from contact_field table 
	#   but attribute :deleted in contact_field table turns to "true"
	it "should delete custom fields(Resque false)" do
		allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
		create_contact_field(cf_params({ type: 'text', field_type: 'custom_text', label: 'Org details', editable_in_signup: 'true'}))
		cf_org = @account.contact_form.fields.find_by(name: "cf_org_details")
		put :update, params: { :jsonData => @default_contact_fields.push(
				cf_update_params(cf_org,{:type=>"date", :action=>"delete"}) ).to_json }
		cf_org.reload.deleted.should be_truthy
	end

	it "should not create a field with the same deleted field label when it is not hard deleted from table" do
		put :update, params: { jsonData:
			@default_contact_fields.push(
				cf_params({ type: 'text', field_type: 'custom_text', label: 'Org details' }).merge!(action: 'create')).to_json }
		# when we try to create same field "org_details" which is not deleted from the table, creation process should throw an error...
		put :update, params: { jsonData:
			@default_contact_fields.push(
				cf_params({ type: 'text', field_type: 'custom_text', label: 'Org details' }).merge!(action: 'create')).to_json }
		flash[:error].should =~ /Name has already been taken/
	end

	it "should not create custom_fields more than the available columns(boolean)" do
		contact_fields = @default_contact_fields
		11.times do |x|
			contact_fields.push(cf_params({ :type=>"checkbox", :field_type=>"custom_checkbox", :label=> "chkbox#{x}" }).merge!(:action => "create"))
		end
		put :update, params: { :jsonData => contact_fields.to_json }

		flash[:error].should =~ /You are not allowed to create more fields of this type./
		11.times do |x|
			if x < 10
				cf_checkbox = @account.contact_form.fields.find_by(name: "cf_chkbox#{x}")
				cf_checkbox.should_not be_nil
			else
				@account.contact_form.fields.find_by(name: "cf_chkbox#{x}").should be_nil
			end
		end
	end

	it "should render requester field in index page when msp_plugin is disabled" do
		allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
		@account.disable_msp
		@account.reload
		get 'index'
		response.should render_template "admin/contact_fields/index"
		response.body.should =~ /Customizing your user fields/
	end


		def cf_update_params contact_field, options = {}
			{
				column_name: contact_field.id,
				contact_form_id: @account.contact_form.id,
				field_options: options[:field_options] || {},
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
				choices: [],
				action: options[:action]
			}
		end

		def add_custom_fields user,custom_field = {}
			user.custom_field = custom_field
			user.save
		end

		def custom_flexifield user, field
			id = "9098787"
			user.flexifield.send("#{field}=",id)
			user.save
		end
end