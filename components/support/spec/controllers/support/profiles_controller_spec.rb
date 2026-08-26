require 'spec_helper'

RSpec.describe Support::ProfilesController do
  include AttachmentHelper
  include ContactFieldsHelper

  setup :activate_authlogic

  context "For Profile without custom fields" do

    before_all do
      @user = add_new_user(@account, {:active => true})
      @account.contact_form.default_contact_fields.map {|cf| 
                cf.update(:required_in_portal => false) unless cf.field_type == :default_name}
    end

    before(:each) do
      log_in(@user)
    end

    it 'should update an existing contact' do
      language_permitted = @account.contact_form.customer_editable_default_fields(false).map(&:name).include?('language')
      get :edit, :id => @user.id
      response.should render_template :edit
      phone_no = Faker::PhoneNumber.phone_number
      params = { job_title: 'Developer',
                 phone: phone_no,
                 time_zone: 'Arizona'}
      params.merge!(language: 'fr') if language_permitted
      put :update, params: { id: @user.id, user: params }
      @user.reload
      @user.phone.should eql(phone_no)
      @user.time_zone.should eql('Arizona')
      @user.language.should eql('fr') if language_permitted
    end

    it "should update time format of an existing contact" do
      @account.contact_form.default_contact_fields.map {|cf| cf.update(editable_in_portal: true, visible_in_portal: true) if cf.field_type == :default_time_format}
      new_time_format = (@user.time_format == FsTimeFormat::TIME_FORMATS[:default]) ? FsTimeFormat::TIME_FORMATS[:military] : FsTimeFormat::TIME_FORMATS[:default]
      put :update, params: { id: @user.id, user: { time_format: new_time_format } }
      @user.reload
      expect(@user.time_format).to be_eql(new_time_format)
      expect(@user.preferences.dig(:user_preferences, :time_format)).to be_eql(new_time_format)
      @account.contact_form.default_contact_fields.map {|cf| cf.update(editable_in_portal: false, visible_in_portal: false) if cf.field_type == :default_time_format}
    end

    it 'should redirect to agents portal if day pass is consumed when day pass revamp enabled' do
      allow_any_instance_of(User).to receive(:agent?).and_return(true)
      allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
      allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(true)
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
      @account.contact_form.default_contact_fields.map { |cf| cf.update(editable_in_portal: true, visible_in_portal: true) if cf.field_type == :default_time_format }
      new_time_format = (@user.time_format == FsTimeFormat::TIME_FORMATS[:default]) ? FsTimeFormat::TIME_FORMATS[:military] : FsTimeFormat::TIME_FORMATS[:default]
      put :update, params: { id: @user.id, user: { time_format: new_time_format } }
      expect(response).to redirect_to(edit_profile_path(@user))
      @user.reload
      @account.contact_form.default_contact_fields.map { |cf| cf.update(editable_in_portal: false, visible_in_portal: false) if cf.field_type == :default_time_format }
    end

    it "should not update time format when invalid value is given" do
      time_format_field = @account.contact_form.default_fields.find_by(name: 'time_format')
      time_format_field.visible_in_portal = true
      time_format_field.editable_in_portal = true
      time_format_field.save!
      old_time_format = @user.time_format
      put :update, params: { id: @user.id, user: { time_format: 'vamsi' } }
      expect(@user.time_format).to be_eql(old_time_format)
      expect(@user.time_format).to_not be_eql('vamsi')
    end

    context 'avatar upload and delete' do
      before do
        # Avatar is only updated when FreshID org v2 is disabled; in CI the account may have it enabled.
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(false)
        # Redis may still have freshid_v2_migration key in CI; that makes freshid_v2_silent_migration_in_progress? true,
        # bypasses create_freshid_v2_user early-return, hits FreshID API, and surfaces error_from_freshid on :base.
        allow_any_instance_of(Account).to receive(:freshid_v2_silent_migration_in_progress?).and_return(false)
        # User#save uses UserUpdateService when allow_save is false; attachment save triggers S3 PUT. Stub so WebMock allows it.
        stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
      end

      it 'should add user avatar to existing user' do
        stub_attachment_virus_check
        get :edit, params: { id: @user.id }
        avatar_path = Rails.root.join('spec/fixtures/files/image33kb.jpg').to_s
        avatar_path = 'spec/fixtures/files/image33kb.jpg' unless File.exist?(avatar_path)
        avatar_file = Rack::Test::UploadedFile.new(avatar_path, 'image/jpg')
        put :update, params: { id: @user.id, user: { avatar_attributes: { content: avatar_file } } }
        @user.reload
        @user.avatar.should_not be_nil
        @user.avatar.content_file_name.should eql 'image33kb.jpg'
      end

      it 'should update user avatar to existing user' do
        stub_attachment_virus_check
        get :edit, params: { id: @user.id }
        avatar_path = Rails.root.join('spec/fixtures/files/image4kb.png').to_s
        avatar_path = 'spec/fixtures/files/image4kb.png' unless File.exist?(avatar_path)
        avatar_file = Rack::Test::UploadedFile.new(avatar_path, 'image/png')
        put :update, params: { id: @user.id, user: { avatar_attributes: { content: avatar_file } } }
        @user.reload
        @user.avatar.should_not be_nil
        @user.avatar.content_file_name.should eql 'image4kb.png'
      end

      it 'should delete user avatar' do
        stub_attachment_virus_check
        get :edit, params: { id: @user.id }
        avatar_path = Rails.root.join('spec/fixtures/files/image4kb.png').to_s
        avatar_path = 'spec/fixtures/files/image4kb.png' unless File.exist?(avatar_path)
        avatar_file = Rack::Test::UploadedFile.new(avatar_path, 'image/png')
        put :update, params: { id: @user.id, user: { avatar_attributes: { content: avatar_file } } }
        @user.reload
        expect(@user.avatar).not_to be_nil, 'Avatar upload must succeed before testing delete (freshid_org_v2_enabled? should be false)'
        put :update, params: { id: @user.id, user: { avatar_attributes: { id: @user.avatar.id, _destroy: '1' } } }
        @user.reload
        @user.avatar.should be_nil
      end
    end
  end

  context "For Profile with custom fields" do

    before_all do
      custom_field_params.each do |field|
        params = cf_params(field)
        create_contact_field params  
      end
      @name = "Customer with custom_fields"
      @user = add_new_user(@account, {:active => true})
    end

    before(:each) do
      log_in(@user)
    end

    it "should edit an existing contact with custom fields" do
      get :edit, params: { :id => @user.id } # Agt Count is a invisible field.
      custom_field_params.each { |field| field[:label_in_portal] != "Agt Count" ? response.body.should =~ /#{field[:label_in_portal]}/ : 
                                          response.body.should_not =~ /#{field[:label_in_portal]}/ }
    end

    it "should update an existing contact with custom fields" do
      get :edit, params: { :id => @user.id }
      testimony = Faker::Lorem.paragraph
      put :update, params: { id: @user.id, user: { custom_field: { 'cf_testimony': testimony, 'cf_show_all_ticket': true } } }
      user = @account.users.find(@user.id)
      expect(user.send('cf_testimony')).to eql(testimony)
      expect(user.send('cf_show_all_ticket')).to be true
    end

    it "should not allow required fields to be null" do # Testimony is a mandatory field.
      put :update, params: { id: @user.id, user: { custom_field: { 'cf_testimony': '', 'cf_show_all_ticket': true } } }
      response.body.should =~ /prohibited this user from being saved/
      response.body.should =~ /Testimony cannot be blank/
    end

    it "should not allow required fields to be null" do # when check box is a mandatory field, value of the field should be always true.
      put :update, params: { id: @user.id, user: { custom_field: { 'cf_testimony': Faker::Lorem.paragraph, 'cf_show_all_ticket': false } } }
      response.body.should =~ /prohibited this user from being saved/
      response.body.should =~ /Show all ticket cannot be blank/
    end

    it "should not allow invisible field values" do # Agt Count is a invisible field.
      response = put :update, params: { id: @user.id, user: { custom_field: {'cf_agt_count': 34}} }
      response.body.should include('prohibited this user from being saved')
      response.body.should include('Testimony cannot be blank')
    end

    it "should not edit fields that are not allowed to edit_in_portal" do # File Url is a uneditable field.
      url = Faker::Internet.url
      response = put :update, params: { id: @user.id, user: { custom_field: {'cf_file_url': url}} }
      response.body.should include('prohibited this user from being saved')
      response.body.should include('Testimony cannot be blank')
    end

    # REGEX VALIDATION :
    # custom_field "Linetext with regex validation" should either contain "desk" or "service" as a field value 
    # if field_value doesn't contain either of these words, request should throw an error message as "invalid value"
    
    it "should update a contact" do # single line text with regex validation.
      text = Faker::Lorem.words(number: 4).join(" ")
      paragraph = Faker::Lorem.paragraph
      regex_validation_text = 'customer service with Freshdesk'
      put :update, params: { id: @user.id,
                   user: { custom_field: { 'cf_linetext': text, 'cf_testimony': paragraph, 'cf_linetext_with_regex_validation': regex_validation_text, 'cf_show_all_ticket': true } } }
      user = @account.users.find(@user.id)
      expect(user.send('cf_linetext')).to eql(text)
      expect(user.send('cf_testimony')).to eql(paragraph)
      expect(user.send('cf_linetext_with_regex_validation')).to eql(regex_validation_text)
      expect(user.send('cf_show_all_ticket')).to be true
    end

  end
end
