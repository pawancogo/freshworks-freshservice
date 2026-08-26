require 'spec_helper'

describe CustomersImportController do
  include ContactFieldsHelper
	setup :activate_authlogic

	before_all do
		@account.disable_msp
		custom_field_params.each do |field| # to create contact custom fields
			params = cf_params(field)
			create_contact_field params  
		end
	end

	before(:each) do
		login_admin
		allow(CloudAdapter::Storage).to receive(:delete).and_return(true)
	end

	it "should open import csv page" do
		get :csv, params: { type: "contact" }
		expect(response).to be_successful
		response.should render_template "customers_import/csv"
		response.body.should =~ /Import Requesters from CSV/
	end

	it "should accept file and display fields for mapping" do
		file = Rack::Test::UploadedFile.new('spec/fixtures/files/customers_import/contact.csv', 'csv')
		class << file
			attr_reader :tempfile
		end
		post :map_fields, params: { type: "contact", file: file }
		response.should render_template "customers_import/map_fields"
		response.body.should =~ /Map fields from your CSV with requester fields./
		assigns["rows"].count.should be_eql(2)
		assigns["fields"].should_not be_nil
		assigns["headers"].should_not be_nil
		@account.contact_form.fields.map { |fd| response.body.should =~ /#{fd.label}/}
	end

	it "should accept file and display fields for mapping with assumed user" do
		agent = add_agent(@account)
    allow_any_instance_of(ImportCsvUtil).to receive(:is_assumed_user?).and_return(true)
    allow_any_instance_of(ImportCsvUtil).to receive(:original_user_obj).and_return(agent)
		file = Rack::Test::UploadedFile.new('spec/fixtures/files/customers_import/contact.csv', 'csv')
		class << file
			attr_reader :tempfile
		end
		post :map_fields, params: { type: "contact", file: file }
		response.should render_template "customers_import/map_fields"
		response.body.should =~ /Map fields from your CSV with requester fields./
		assigns['rows'].count.should be_eql(2)
		assigns['fields'].should_not be_nil
		assigns['headers'].should_not be_nil
		@account.contact_form.fields.map { |fd| response.body.should =~ /#{fd.label}/ }
	end

	it "should accept only csv file format" do
		file = Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png', 'image/png')
		class << file
			attr_reader :tempfile
		end
		post :map_fields, params: { type: "contact", file: file }
		flash[:error].should =~ /The CSV file format is not supported. Please check the CSV file format!/
		response.should redirect_to "/imports/contact"
	end

	# value of dropdown field should only be the choices present for that particular field.
	# If we encounter an already existing contact email during import, then the other details of the contact will be updated.
	# email and url should be in correct format. Ex: sample@freshdesk.com and https://www.freshworks.com/freshdesk/ respectively
	# checkbox accepts 'yes' or 'no'. Any other value encountered during the import will be considered as 'no'.
	it "should validate and create the field values" do
		file = Rack::Test::UploadedFile.new('spec/fixtures/files/customers_import/contact_modified.csv', 'csv')
		class << file
			attr_reader :tempfile
		end
		post :map_fields, params: { type: "contact", file: file }

		Sidekiq::Testing.inline! do
			post :create, params: { type: "contact", fields: SpecConstants::CONTACT_IMPORT_ENHANCED }
		end
		@account.reload
		@account.users.find_by(email: "s1@yopmail.com").should be_nil
		@account.users.find_by(email: "s2@yopmail.com").should be_nil
		@account.users.find_by(email: "s3@yopmail.com").should be_nil
		@account.users.find_by(email: "s4@yopmail.com").should be_nil
		@account.users.find_by(email: "s5@yopmail.com").should be_nil
		@account.users.find_by(email: "s6@yopmail.com").should be_nil
		@account.users.find_by(email: "s7@yopmail.com").should be_nil
		@account.users.find_by(email: "s8@yopmail.com").should be_nil
		@account.users.find_by(email: "s9@yopmail.com").should be_nil
		@account.users.find_by(email: "s10@yopmail.com").should be_nil
		@account.users.find_by(email: "s11@yopmail.com").should be_nil
		@account.users.find_by(email: "s12@yopmail.com").should be_nil
		user = @account.users.find_by(email: "s13@yopmail.com")
		user.should_not be_nil
		user.departments.map(&:name).join(',').should eql("HR")
		user.department_head.should eql(true)
		user.cf_show_all_ticket.should eql(true)
		user.cf_category.should eql("First")
		user.cf_agt_count.should eql(23)
		user.location.name.should eql("Asia")
		user.time_zone.should eql("Chennai")
		user.time_format.should eql("24h")
		user.language.should eql("en")
		user.reporting_manager.email.should eql("sample@freshservice.com")
		user.cf_date.to_s.should eql("2012-08-20 00:00:00 UTC")
		user.cf_file_url.should eql("http://www.gmail.com")
		@account.user_emails.user_for_email("secondary1@yopmail.com").should_not be_nil
		@account.user_emails.user_for_email("secondary2@yopmail.com").should_not be_nil
		user = @account.users.find_by(email: "s14@yopmail.com")
		user.time_zone.should eql("Chennai")
		user.language.should eql("en")
		user = @account.users.find_by(email: "s15@yopmail.com")
		user.department_head.should eql(false)
		user = @account.users.find_by(email: "s16@yopmail.com")
		user.reporting_manager.email.should eql("abc@yopmail.com")
		user = @account.users.find_by(email: "s17@yopmail.com")
		user.should_not be_nil
		user = @account.user_emails.find_by(email: "secondary3@yopmail.com")
		user.should be_nil
		user = @account.users.find_by(email: "depttest@yopmail.com")
		user.should_not be_nil
		user.departments.join(',').downcase.should eql("finance,hr")
		user = @account.users.find_by(email: "depttest2@yopmail.com")
		user.should_not be_nil
		user.departments.join(',').downcase.should eql("")
	end

	it "should update the imported contacts" do
		file = Rack::Test::UploadedFile.new('spec/fixtures/files/customers_import/contact_modified_update.csv', 'csv')
		class << file
			attr_reader :tempfile
		end
		post :map_fields, params: { type: "contact", file: file }

		Sidekiq::Testing.inline! do
			post :create, params: { type: "contact", fields: SpecConstants::CONTACT_IMPORT_ENHANCED }
		end
		@account.reload
		user = @account.users.find_by(email: "s13@yopmail.com")
		user.should_not be_nil
		user.first_name.should eql ("test")
		user.departments.map(&:name).join(',').should eql("HR")
		user.department_head.should eql(false)
		user.cf_show_all_ticket.should eql(false)
		user.cf_category.should eql("Second")
		user.cf_agt_count.should eql(34)
		user.location.name.should eql("America")
		user.time_zone.should eql("Chennai")
		user.time_format.should eql("12h")
		user.language.should eql("en")
		user.reporting_manager.email.should eql("sample@freshservice.com")
		user.cf_date.to_s.should eql("2013-08-15 00:00:00 UTC")
		user.cf_file_url.should eql("http://www.google.com")
	end

	it "should update the imported contacts with hr_data_management_enabled with assumed user" do
		allow_any_instance_of(Import::Customers::Requester).to receive(:is_assumed_user?).and_return(true)
		allow_any_instance_of(Import::Customers::Requester).to receive(:original_user_obj).and_return(User.current)
		file = Rack::Test::UploadedFile.new('spec/fixtures/files/customers_import/contact_modified_update.csv', 'csv')
		class << file
			attr_reader :tempfile
		end
		post :map_fields, params: { type: "contact", file: file }

		Sidekiq::Testing.inline! do
			post :create, params: { type: "contact", fields: SpecConstants::CONTACT_IMPORT_ENHANCED }
		end
		@account.reload
		user = @account.users.find_by(email: "s13@yopmail.com")
		user.should_not be_nil
		user.first_name.should eql("test")
		user.departments.map(&:name).join(',').should eql("HR")
		user.department_head.should eql(false)
		user.cf_show_all_ticket.should eql(false)
		user.cf_category.should eql("Second")
		user.cf_agt_count.should eql(34)
		user.location.name.should eql("America")
		user.time_zone.should eql("Chennai")
		user.time_format.should eql("12h")
		user.language.should eql("en")
		user.reporting_manager.email.should eql("sample@freshservice.com")
		user.cf_date.to_s.should eql("2013-08-15 00:00:00 UTC")
		user.cf_file_url.should eql("http://www.google.com")
	end

	it "should update the imported contacts with hr_data_management_enabled with assumed user is false" do
		allow_any_instance_of(Import::Customers::Requester).to receive(:is_assumed_user?).and_return(false)
		file = Rack::Test::UploadedFile.new('spec/fixtures/files/customers_import/contact_modified_update.csv', 'csv')
		class << file
			attr_reader :tempfile
		end
		post :map_fields, params: { type: "contact", file: file }

		Sidekiq::Testing.inline! do
			post :create, params: { type: "contact", fields: SpecConstants::CONTACT_IMPORT_ENHANCED }
		end
		@account.reload
		user = @account.users.find_by(email: "s13@yopmail.com")
		user.should_not be_nil
		user.first_name.should eql("test")
		user.departments.map(&:name).join(',').should eql("HR")
		user.department_head.should eql(false)
		user.cf_show_all_ticket.should eql(false)
		user.cf_category.should eql("Second")
		user.cf_agt_count.should eql(34)
		user.location.name.should eql("America")
		user.time_zone.should eql("Chennai")
		user.time_format.should eql("12h")
		user.language.should eql("en")
		user.reporting_manager.email.should eql("sample@freshservice.com")
		user.cf_date.to_s.should eql("2013-08-15 00:00:00 UTC")
		user.cf_file_url.should eql("http://www.google.com")
	end

	it "should update the contact as VIP user" do
		file = Rack::Test::UploadedFile.new('spec/fixtures/files/customers_import/contact_modified_update.csv', 'csv')
		class << file
			attr_reader :tempfile
		end
		post :map_fields, params: { type: "contact", file: file }

		Sidekiq::Testing.inline! do
			post :create, params: { type: "contact", fields: SpecConstants::CONTACT_IMPORT_ENHANCED }
    end

  # case starts here
		file = Rack::Test::UploadedFile.new('spec/fixtures/files/customers_import/contact_vip_modified.csv', 'csv')
		class << file
			attr_reader :tempfile
		end
		post :map_fields, params: { type: "contact", file: file }

		Sidekiq::Testing.inline! do
			post :create, params: { type: "contact", fields: SpecConstants::VIP_CONTACT_IMPORT_MODIFIED }
		end
		@account.reload
		user = @account.users.find_by(email: "s13@yopmail.com")
		user.should_not be_nil
		user.first_name.should eql?("test")
		user.vip_user.should eql?(true)
  end

	it "should throw validation error if freshid validation fails in Freshid V2" do
		allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
		file = Rack::Test::UploadedFile.new('spec/fixtures/files/customers_import/contact_freshid_field_validate.csv', 'csv')
		class << file
			attr_reader :tempfile
		end
		post :map_fields, params: { type: "contact", file: file }
		Sidekiq::Testing.inline! do
			post :create, params: { type: "contact", fields: SpecConstants::CONTACT_IMPORT_ENHANCED }
		end
		@account.reload
		@account.users.find_by(email: 'pdg13@yopmail.com').should be_nil
		@account.users.find_by(email: 'pdg14@yopmail.com').should be_nil
  end

	it "should validate and create using active field" do
		file = Rack::Test::UploadedFile.new('spec/fixtures/files/customers_import/contact_modified_active.csv', 'csv')
		class << file
			attr_reader :tempfile
		end
		post :map_fields, params: { type: "contact", file: file }

		Sidekiq::Testing.inline! do
			post :create, params: { type: "contact", fields: SpecConstants::CONTACT_IMPORT_ACTIVE }
		end
		@account.reload
		user = @account.users.find_by(email: "s141@yopmail.com")
		user.should_not be_nil
		user = @account.users.find_by(email: "s151@yopmail.com")
		user.department_head.should eql(false)
		user = @account.users.find_by(email: "s171@yopmail.com")
		user.should be_nil
  end

	it "should throw validation error if already taken alias given as primary or secondary email" do
		allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
		allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
		allow(Freshid::V2::Models::User).to receive(:find_by_alias).and_return(Freshid::V2::Models::User.new({ email: Faker::Internet.email }))
		file = Rack::Test::UploadedFile.new('spec/fixtures/files/customers_import/contact_freshid_field_validate.csv', 'csv')
		class << file
			attr_reader :tempfile
		end
		post :map_fields, params: { type: "contact", file: file }
		Sidekiq::Testing.inline! do
			post :create, params: { type: "contact", fields: SpecConstants::CONTACT_IMPORT_ENHANCED }
    end
		@account.reload
		@account.users.find_by(email: 'test23@yopmail.com').should be_nil
  end

	it 'should validate and create a new contact with department as mandatory in default fields' do
		cf_field = ContactField.find_by(name: 'department', account_id: @account.id)
		cf_field.required_for_agent = true
		cf_field.save!
		file = Rack::Test::UploadedFile.new('spec/fixtures/files/customers_import/default_required_field.csv', 'csv')
		class << file
			attr_reader :tempfile
		end
		post :map_fields, params: { type: "contact", file: file }
		Sidekiq::Testing.inline! do
			post :create, params: { type: "contact", fields: { name: '0', email: '1', department: '2' } }
		end
		cf_field.required_for_agent = false
		cf_field.save!
		@account.reload
		@account.users.find_by(email: 's190@test.com').should be_nil
  end

	it 'should validate and update a contact with fid v2' do
		file = Rack::Test::UploadedFile.new('spec/fixtures/files/customers_import/default_required_field.csv', 'csv')
		@account.users.create(name: Faker::Name.name, email: 's189@test.com')
		@account.reload
		allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
		class << file
			attr_reader :tempfile
		end
		post :map_fields, params: { type: "contact", file: file }
		Sidekiq::Testing.inline! do
			post :create, params: { type: "contact", fields: { name: '0', email: '1', department: '2' } }
		end
		@account.users.find_by(email: 's189@test.com').should_not be_nil
  end

	it 'should validate and update a contact with fid v2 with validatable_custom_fields is nil' do
		file = Rack::Test::UploadedFile.new('spec/fixtures/files/customers_import/default_required_field.csv', 'csv')
		@account.users.create(name: Faker::Name.name, email: 's189@test.com')
		@account.reload
		allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
		class << file
			attr_reader :tempfile
		end
		post :map_fields, params: { type: "contact", file: file }
		allow_any_instance_of(User).to receive(:validatable_custom_fields).and_return(nil)
		Sidekiq::Testing.inline! do
			post :create, params: { type: "contact", fields: { name: '0', email: '1', department: '2' } }
		end
		@account.users.find_by(email: 's189@test.com').should_not be_nil
	end

	it 'should validate and skip the contact as department is mandatory in default fields and mapped' do
		cf_field = ContactField.find_by(name: 'department', account_id: @account.id)
		cf_field.required_for_agent = true
		cf_field.save!
		file = Rack::Test::UploadedFile.new('spec/fixtures/files/customers_import/default_required_field.csv', 'csv')
		class << file
			attr_reader :tempfile
		end
		post :map_fields, params: { type: "contact", file: file }
		Sidekiq::Testing.inline! do
			post :create, params: { type: "contact", fields: { name: '0', email: '1'} }
		end
		cf_field.required_for_agent = false
		cf_field.save!
		@account.reload
		@account.users.find_by(email: 's190@test.com').should be_nil
	end
end
