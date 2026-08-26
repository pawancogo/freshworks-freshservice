require 'spec_helper'

#Test cases for json api calls to contacts.
RSpec.describe Itil::RequestersController do
	include APIAuthHelper
	include ContactFieldsHelper
	include AttachmentHelper

	context "For Contacts without custom fields" do

		before(:each) do
			request.host = @account.full_domain
			http_login(@agent)
			clear_json
		end

		it "should show an existing contact" do
			contact = add_new_user(@account,{})
			get :show, params: {:id => contact.id }, :format => 'json'
			result = parse_json(response)
			expect(response.status).to eq(200)
			expect(result["user"].keys).to match_array(APIHelper::CONTACT_ATTRIBS)
		end

		it "should delete an existing contact" do
			contact = add_new_user(@account,{})
			delete :destroy, params: {:id => contact.id }, :format => 'json'
			response.status.should be_eql(200)		
		end

		it "should fetch contacts filtered by email" do
			contact = add_new_user(@account,{})
			check_email  = contact.email
			get :index, params: {:query=>"email is #{check_email}", :state=>:all }, :format => 'json'
			result = parse_json(response)
			expect(response.status).to eq(200)
			expect(result.first["user"].keys).to match_array(APIHelper::CONTACT_ATTRIBS)
		end

		it "should fetch contacts filtered by phone" do
			# phone/mobile filter now searches only valid numerics: 1231234
			# US numbers format is not searched 812.123.1232 or (802)-123-1232
			# Hence not using Faker for phonenumber generation.
			# This needs to be addressed. change filter expresssion in api_helper_methods
			contact = FactoryBot.build(:user, :account => @account,
											:name => Faker::Name.name, 
											:email => Faker::Internet.email,
											:phone => "42345678",
											:user_role => SpecConstants::DEFAULT_USER_ROLE,
											:time_zone => "Chennai", 
											:delta => 1, 
											:language => "en")
			contact.save
			check_phone  = contact.phone
			get :index, params: {:query=>"phone is #{check_phone}", :state=>:all }, :format => 'json'
			result = parse_json(response)
			expect(response.status).to eq(200)
			expect(result.first["user"].keys).to match_array(APIHelper::CONTACT_ATTRIBS)
		end

		it "should fetch contacts filtered by mobile" do
			# This needs to be addressed. change filter expresssion in api_helper_methods
			contact = FactoryBot.build(:user, :account => @account,
											:name => Faker::Name.name, 
											:email => Faker::Internet.email,
											:mobile => "9876543210",
											:user_role => SpecConstants::DEFAULT_USER_ROLE,
											:time_zone => "Chennai", 
											:delta => 1, 
											:language => "en")
			contact.save
			check_mobile  = contact.mobile
			get :index, params: {:query=>"mobile is #{check_mobile}", :state=>:all }, :format => 'json'
			result = parse_json(response)
			expect(response.status).to eq(200)
			expect(result.first["user"].keys).to match_array(APIHelper::CONTACT_ATTRIBS)
		end
	end
	
	context "For Contacts with custom fields" do

		before_all do
			@user = FactoryBot.build(:user, :account => @acc, :phone => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email,
											:user_role => SpecConstants::CUSTOM_ROLE, :active => true)
			@user.save
			@custom_field = []
			custom_field_params.each do |field|
				@custom_field << "cf_#{field[:label].strip.gsub(/\s/, '_').gsub(/\W/, '').gsub(/[^ _0-9a-zA-Z]+/,"").downcase}".squeeze("_")
				params = cf_params(field)
				create_contact_field params 
			end
			@text = Faker::Lorem.words(number: 4).join(" ")
		end

		before(:each) do
			request.host = @account.full_domain
			http_login(@agent)
			clear_json
		end

		it "should create a new contact with custom fields" do
			test_email = Faker::Internet.email
			text = Faker::Lorem.words(number: 4).join(" ")
			url = Faker::Internet.url
			paragraph = Faker::Lorem.paragraphs.join
			avatar_file = Rack::Test::UploadedFile.new('spec/fixtures/files/image33kb.jpg', 'image/jpg')
			post :create, params: { user: { name: Faker::Name.name,
									custom_field: contact_params({ linetext: text, testimony: paragraph, all_ticket: 'false',
														agt_count: '34', fax: Faker::PhoneNumber.phone_number, url: url, date: date_time,
														category: 'Tenth'}),
									email: test_email,
									time_zone: 'Chennai',
									language: 'en'
									} }, format: 'json'
      result = parse_json(response)
			expected = (response.status == 200) && (compare_api_keys(result["user"].keys,APIHelper::CONTACT_ATTRIBS)) &&
							result["user"]["custom_field"].keys.all? { |attribute| @custom_field.include?(attribute)}
      expected.should be(true)
			new_user = @account.user_emails.user_for_email(test_email)
			new_user.should be_an_instance_of(User)
			new_user.flexifield_without_safe_access.should_not be_nil
			new_user.send("cf_linetext").should eql(text)
			new_user.send("cf_category").should eql "Tenth"
			new_user.send("cf_agt_count").should eql(34)
			new_user.send("cf_show_all_ticket").should be false
			new_user.send("cf_file_url").should eql(url)
			new_user.send("cf_testimony").should eql(paragraph)
		end

		it "should create a new contact with custom fields value as null" do
			test_email = Faker::Internet.email
			name = Faker::Name.name
			post :create, params: { :user => {:first_name => name,
									:custom_field => contact_params,
									:email => test_email, 
									:job_title => "Developer", 
									:time_zone => "Chennai", 
									:language => "en" 
									} }, :format => 'json'
			result = parse_json(response)
			expected = (response.status == 200) && (compare_api_keys(result["user"].keys,APIHelper::CONTACT_ATTRIBS)) &&
							result["user"]["custom_field"].keys.all? { |attribute| @custom_field.include?(attribute)}
      expected.should be(true)
			new_user = @account.user_emails.user_for_email(test_email)
			new_user.should be_an_instance_of(User)
			new_user.first_name.should eql(name)
			new_user.job_title.should eql "Developer"
			new_user.flexifield_without_safe_access.should_not be_nil
		end

		it "should not reset the existing custom_field values when custom params are not send while updating" do
			name = Faker::Name.name
			user = @account.users.find(@user.id)
			old_testimony = user.custom_field["cf_testimony"]
			old_category = user.custom_field["cf_category"]
			old_agt_count = user.custom_field["cf_agt_count"]
			old_show_all_ticket = user.custom_field["cf_show_all_ticket"]
			old_file_url = user.custom_field["cf_file_url"]
			old_linetext = user.custom_field["cf_linetext"]
			put :update,params: {:id => user.id, 
						 :user=>{:first_name => name,
								:email => user.email, 
								:job_title => "Sales Manager", 
								:time_zone => "Moscow", 
								:language => "en" 
								} }, :format => 'json'
			user = @account.users.find(@user.id)
			user.job_title.should eql "Sales Manager"
			user.first_name.should eql(name)
			user.time_zone.should eql "Moscow"

			user.flexifield_without_safe_access.should_not be_nil
			user.send("cf_testimony").should eql(old_testimony)
			user.send("cf_category").should eql(old_category)
			user.send("cf_agt_count").should eql(old_agt_count)
			user.send("cf_show_all_ticket").should eql(old_show_all_ticket)
			user.send("cf_file_url").should eql(old_file_url)
			user.send("cf_linetext").should eql(old_linetext)
		end

		it "should update a contact with custom fields with null values" do
			text = Faker::Lorem.words(number: 4).join(" ")
			name = Faker::Name.name
			user = @account.users.find(@user.id)
			user.flexifield_without_safe_access.should_not be_nil
			put :update,params: {:id => user.id, 
						 :user=>{:first_name => name,
								:custom_field => contact_params,
								:email => user.email, 
								:job_title => "Consultant", 
								:time_zone => "Chennai", 
								:language => "en" 
								} }, :format => 'json'
			user = @account.users.find(@user.id)
			user.job_title.should eql "Consultant"

			# if account contains contact_custom_fields, ContactfieldData will be build and saved even though custom_field values are null
			# Only if the account doesn't have custom_fields, ContactfieldData will not build.
			user.flexifield_without_safe_access.should_not be_nil
			user.first_name.should eql(name)
		end
	end

	context "Freshid V2 cases" do
    before_all do
			RSpec::Mocks.with_temporary_scope do
      @temp = @account
      Account.reset_current_account
      freshid_exception_message = ""
      begin
        @freshid_v2_account = create_test_account('Freshid V2 Account', 'freshidv2-account-test', freshid_v2_account: true)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        @skip_freshid_test_cases = true if @freshid_v2_account.organisation.nil?
      rescue => e
        @skip_freshid_test_cases = true
        freshid_exception_message = e.message
      end
      skip("FreshID Server Down !! Skipping !! - Message - #{freshid_exception_message}") if @skip_freshid_test_cases
      end
    end

    before(:each) do
      @acct_admin ||= begin
      	acct_admin = @freshid_v2_account.send(:acct_admin)
      	activate_freshid_user(acct_admin)
      	acct_admin
      end
      request.host = @freshid_v2_account.full_domain
      http_login(@acct_admin)
      clear_json
    end

    after(:all) do
			RSpec::Mocks.with_temporary_scope do
			allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).and_return(true) unless @skip_freshid_test_cases
      @account = @temp
      @account.make_current
      end
    end

    it "create new requester in freshid v2" do
      email = Faker::Internet.email
      post :create, params: { user: { email: email, name: Faker::Name.name } }, format: :json
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      expect(db_user).to be_an_instance_of(User)
      # check freshid auth is filled.
      expect(db_user.freshid_authorization).should_not be_nil
    end

    it "create new requester without email" do
      name = Faker::Name.name
      post :create, params: { user: { phone: Faker::PhoneNumber.phone_number, name: name } }, format: :json
      user_id = JSON.parse(response.body).dig("user", "id")
      db_user = @freshid_v2_account.users.reload.find(user_id)
      expect(db_user).to be_an_instance_of(User)
      # check freshid auth is empty.
      expect(db_user.freshid_authorization).to eql(nil)
    end

    it "update FID attributes for existing freshid user - should not throw error" do
      email = Faker::Internet.email
			fid_user = Freshid::V2::Models::User.new({ email: email, alias: [] })
			allow(Freshid::V2::Models::User).to receive(:find_by_id).and_return(fid_user)
      post :create, params: { user: { email: email, name: Faker::Name.name } }, format: :json
		  db_user = @freshid_v2_account.users.reload.find_by(email: email)
		  name = "Fname Lname"
			first_name = "Fname"
			last_name = "Lname"
		  phone = Faker::PhoneNumber.phone_number
			expect_any_instance_of(Freshid::V2::Models::User).to receive(:update).with(first_name: first_name, last_name: last_name, phone: phone)
			put :update, params: { id: db_user.id, user: {name: name, phone: phone} }, format: :json
		end

    it "update NON-FID attributes for existing freshid user - should not throw error" do
      email = Faker::Internet.email
      post :create, params: { user: { email: email, name: Faker::Name.name } }, format: :json
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      description = Faker::Lorem.paragraph
      address = Faker::Lorem.paragraph
      put :update, params: { id: db_user.id,user: {description: description, address: address } }, format: :json
      db_user.reload
      expect(db_user.description).to eql(description)
      expect(db_user.address).to eql(address)
    end

    # rubocop:disable Rails/DynamicFindBy
    it "Update email - Destroy existing email from freshid, Create new email in freshid" do
      email = Faker::Internet.email
			fid_user = Freshid::V2::Models::User.new({ email: email, alias: [] })
			allow(Freshid::V2::Models::User).to receive(:find_by_id).and_return(fid_user)
      post :create, params: { user: { email: email, name: Faker::Name.name } }, format: :json
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      new_email = Faker::Internet.email
			name = "Fname Lname"
			first_name = "Fname"
			last_name = "Lname"
			expect_any_instance_of(Freshid::V2::Models::User).to receive(:update).with(first_name: first_name, last_name: last_name, email: new_email)
      put :update, params: { id: db_user.id, user: {email: new_email, name: name } }, format: :json
      db_user.reload
    end
    # rubocop:enable Rails/DynamicFindBy

    it "Add email to existing non-freshid user" do
      name = Faker::Name.name
      post :create, params: { user: { phone: Faker::PhoneNumber.phone_number, name: name } }, format: :json
      user_id = JSON.parse(response.body).dig("user", "id")
      db_user = @freshid_v2_account.users.reload.find(user_id)
      new_email = Faker::Internet.email
      put :update, params: { id: db_user.id,user: {email: new_email, name: Faker::Name.name } }, format: :json
      db_user.reload
      # check freshid auth is filled.
      expect(db_user.freshid_authorization).should_not be_nil
    end

    it "Remove email to existing freshid user should not delete auth" do
      email = Faker::Internet.email
      post :create, params: { user: { email: email, name: Faker::Name.name } }, format: :json
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      put :update, params: { id: db_user.id,user: {email: "", name: Faker::Name.name } }, format: :json
      db_user.reload
      expect(db_user.freshid_authorization).should_not be_nil
    end

    it "forget requester - freshid user" do
      email = Faker::Internet.email
      post :create, params: { user: { email: email, name: Faker::Name.name } }, format: :json
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      post :forget, params: { id: db_user.id }, format: :json
      db_user.reload
      # check freshid auth is empty.
      expect(db_user.freshid_authorization).to eql(nil)
    end

    # rubocop:disable Rails/DynamicFindBy
    it "update FID attributes for existing freshid user - in Freshid V2" do
      email = Faker::Internet.email
			fid_user = Freshid::V2::Models::User.new({ email: email, alias: [] })
			allow(Freshid::V2::Models::User).to receive(:find_by_id).and_return(fid_user)
      post :create, params: { user: { email: email, first_name: Faker::Name.name } }, format: :json
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      first_name = Faker::Name.first_name
      last_name = Faker::Name.last_name
			expect_any_instance_of(Freshid::V2::Models::User).to receive(:update).with(first_name: first_name, last_name: last_name)
			put :update, params: { id: db_user.id, user: { first_name: first_name, last_name: last_name }}
    end
    # rubocop:enable Rails/DynamicFindBy

    it "update FID attributes for existing freshid user - show validation message" do
      email = Faker::Internet.email
      post :create, params: { user: { email: email, first_name: Faker::Name.name } }, format: :json
      mobile_number = Faker::Lorem.characters(number: 130)
      db_user = @freshid_v2_account.users.reload.find_by(email: email)
      put :update, params: { id: db_user.id, user: { mobile: mobile_number } }, format: :json
      expect(JSON.parse(response.body)[0][1]).to eql('is too long (maximum is 50 characters)')
    end
	end
end
