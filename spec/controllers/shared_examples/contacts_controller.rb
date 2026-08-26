# Methods in ContactsController
# "def check_demo_site",
# "def index",
# "def new",
# "def quick_contact_with_company",
# "def create   ",
# "def create_contact",
# "def unblock",
# "def hover_card",
# "def hover_card_in_new_tab",
# "def configure_export",
# "def export_csv",
# "def show",
# "def update",
# "def update_contact",
# "def update_description_and_tags",
# "def verify_email",
# "def cname",
# "def make_occasional_agent",
# "def make_agent",
# "def autocomplete   ",
# "def contact_email",
# "def initialize_new_user",
# "def check_parent",
# "def scoper",
# "def load_item",
# "def set_selected_tab",
# "def check_email_exist",
# "def check_agent_limit",
# "def redirection_url",
# "def clean_params",
# "def define_contact_properties ",
# "def initialize_and_signup!",
# "def get_formatted_message(exception)",
# "def fetch_contacts",
# "def load_user_by_phone",
# "def set_required_fields",
# "def set_validatable_custom_fields",
# "def after_unblock_url",
# "def update_notice",
# "def init_user_email"



# Methods in Itil::RequestersController
# "def create",
# "def add_requester",
# "def agent_autocomplete",
# "def after_unblock_url",
# "def export_csv",
# "def set_selected_tab",
# "def fetch_requesters",
# "def get_formatted_message(exception)",
# "def update_notice",
# "def department_check",
# "def redirection_url",
# "def after_restore_url",
# "def after_destroy_url",
# "def load_departments"

# Methods overridden by Itil::RequestersController
# "def export_csv", 
# "def set_selected_tab", 
# "def redirection_url", 
# "def get_formatted_message(exception)", 
# "def after_unblock_url", 
# "def update_notice", 

# ContactsController Methods covered in Itil::RequestersController
# "def index", 
# "def create_contact", 
# "def unblock", 
# "def configure_export", 
# "def show", 
# "def update_contact", 
# "def update_description_and_tags", 
# "def make_occasional_agent", 
# "def make_agent", 

shared_examples_for :ContactsController do

  before(:each) do
    login_admin
    @user_count = @account.users.all.size
    stub_s3_writes
  end

  before_all do
    @sample_contact = FactoryBot.build(:user, account: @acc, phone: "23423423434", email: Faker::Internet.email, user_role: nil)
    @sample_contact.save
    @active_contact = FactoryBot.build(:user, name: "1111", account: @acc, phone: "234234234234234", email: Faker::Internet.email, user_role: nil, active: true)

    @active_contact.save
    # @new_company = FactoryBot.build(:company, :name => Faker::Name.name)
    # @new_company.save
    # @new_company.reload

    @contact = FactoryBot.build(:user, account: @acc, email: Faker::Internet.email, user_role: nil)
    @contact.save

    @account.contact_form.default_contact_fields.map {|cf| 
                cf.update(:required_for_agent => false) unless cf.field_type == :default_name}
  end

  #A few exceptions have been missed and agent failures couldnt be reproduced

  it "should create a new contact" do
    test_email = Faker::Internet.email
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      post :create_contact, params: { user: { name: Faker::Name.name, email: test_email , time_zone: "Chennai", language: "en" } }
      @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
      @account.users.all.size.should eql @user_count + 1
      u = @account.user_emails.user_for_email(test_email)
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include(u.get_name_for_email)
      job[0]["args"][0]["performable"].should include("user_activation")
    end
  end

  it "should create a new contact - nmobile format" do
    test_email = Faker::Internet.email
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      post :create, params: { user: { name: Faker::Name.name, email: test_email , time_zone: "Chennai", language: "en" }}, format: 'nmobile'
      @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
      @account.users.all.size.should eql @user_count + 1
      u = @account.user_emails.user_for_email(test_email)
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include(u.get_name_for_email)
      job[0]["args"][0]["performable"].should include("user_activation")
    end
  end

  it "should create a new contact - json format" do
    test_email = Faker::Internet.email
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      post :create, params: { user: { name: Faker::Name.name, email: test_email , time_zone: "Chennai", language: "en", tags: "phonecontact" }}, format: 'json'
      @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
      @account.users.all.size.should eql @user_count + 1
      u = @account.user_emails.user_for_email(test_email)
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include(u.get_name_for_email)
      job[0]["args"][0]["performable"].should include("user_activation")
    end
  end
  
  it "should create a new contact with email - js format" do
    test_email = Faker::Internet.email
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      post :create, params: { user: { name: Faker::Name.name, email: test_email , time_zone: "Chennai", language: "en"}}, format: 'js'
      @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
      @account.users.all.size.should eql @user_count + 1
      u = @account.user_emails.user_for_email(test_email)
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include(u.get_name_for_email)
      job[0]["args"][0]["performable"].should include("user_activation")
    end
  end
  
  it "should create a new contact with phone number - js format" do
    phone_number = Faker::PhoneNumber.phone_number
    post :create, params: { :user => { :name => Faker::Name.name, :phone => phone_number, :time_zone => "Chennai", :language => "en"}}, :format => 'js'
    @account.users.find_by(phone: phone_number).should be_an_instance_of(User)
    @account.users.all.size.should eql @user_count+1
  end
  
  it "should create a new contact with mobile no- js format" do
    mobile_no = Faker::PhoneNumber.cell_phone
    post :create, params: { :user => { :name => Faker::Name.name, :mobile => mobile_no, :time_zone => "Chennai", :language => "en"}}, :format => 'js'
    @account.users.find_by(mobile: mobile_no).should be_an_instance_of(User)
    @account.users.all.size.should eql @user_count+1
  end
  
  it "should list all non-verified contacts" do
    unverified_contact = FactoryBot.build(:user, account: @account, name: "101010", phone: "2342353454234234", email: "10#{Faker::Internet.email}", user_role: role, active: false)
    unverified_contact.save
    get :index, params: {:state => "unverified", :letter => []}
    response.body.should =~ /#{unverified_contact.email}/
  end

  it "should list all blocked contacts" do
    blocked_contact = FactoryBot.build(:user, account: @account, phone: "234234234234", email: Faker::Internet.email, user_role: role, active: false, blocked: true, blocked_at: Time.zone.now + 2.days, deleted: true, deleted_at: Time.zone.now + 3.days)
    blocked_contact.save
    get :index, params: {:state => "blocked", :letter => []}
    response.body.should =~ /#{blocked_contact.email}/
  end

  it "should list all deleted contacts" do
    deleted_contact = FactoryBot.build(:user, account: @account, phone: "234234234234", email: Faker::Internet.email, user_role: role, active: false, deleted: true)
    deleted_contact.save
    get :index, params: {:state => "deleted", :letter => []}
    response.body.should =~ /#{deleted_contact.email}/
  end
  
  it "should list all contacts created json" do
    get :index, :format => 'json'
    response.body.should =~ /#{@active_contact.email}/
  end

  it 'should render configure export' do
    get :configure_export
    response.should be_successful
  end

  it "should list all contacts created nmobile" do
    get :index, :format => 'nmobile'
    response.body.should =~ /#{@active_contact.email}/
  end

  it "should list contact with tag" do
    contact = FactoryBot.build(:user, account: @acc, phone: "2342342456454234", email: Faker::Internet.email, user_role: role, active: true)
    contact.save
    contact.tags.create({:name => Faker::Name.name})
    tag = contact.tags.first
    get :index, params: { :tag => tag.id }
    response.body.should =~ /#{contact.email}/
    response.body.should_not =~ /#{@sample_contact.email}/
  end

  it "should list all contacts matching the query" do
    contact = FactoryBot.build(:user, account: @acc, phone: "23423422334234", email: Faker::Internet.email, user_role: role, active: true)
    contact.save
    contact.reload
    get :index, :format => 'xml', params: { :query => "email is #{contact.email}" }
    response.body.should =~ /#{contact.email}/
    response.body.should_not =~ /#{@sample_contact.email}/
  end

  it "should list deleted contacts matching the query with filter condition as deleted state" do
    contact = FactoryBot.build(:user, account: @acc, phone: "23423422334234", email: Faker::Internet.email, user_role: role, active: false, deleted: true)
    contact.save
    get :index, params: { :state => "deleted", :letter => [],:format => 'xml', :query => "email is #{contact.email}" }
    response.body.should =~ /#{contact.email}/
    response.body.should_not =~ /#{@sample_contact.email}/
  end

  it "should give all details of a contact with id" do
    contact = FactoryBot.build(:user, account: @acc, email: Faker::Internet.email, user_role: role)
    contact.save
    contact.reload
    get :show, params: { :id => contact.id }
    response.body.should =~ /#{contact.email}/
  end

  it "should give all details of a contact with id in json" do
    contact = FactoryBot.build(:user, account: @acc, email: Faker::Internet.email, user_role: role)
    contact.save
    contact.reload
    get :show, params: { :id => contact.id }, :format => 'json'
    response.body.should =~ /#{contact.email}/
  end

  it "should give all details of a contact with email" do
    contact = FactoryBot.build(:user, account: @acc, phone: "456564564564899", email: Faker::Internet.email, user_role: role)
    contact.save
    contact.reload
    get :show, params: { :email => contact.email, :id => contact.id }
    response.body.should =~ /#{contact.phone}/
  end

  it "should render for new user" do
    get :new
    response.should render_template('itil/requesters/new')
  end

  it "should unblock an user" do
    contact = FactoryBot.build(:user, account: @acc, phone: "4564564656456", blocked: true, blocked_at: Time.zone.now, email: Faker::Internet.email, user_role: role,
      deleted: true, deleted_at: Time.zone.now)
    contact.save
    ticket = create_ticket({ :requester_id => contact.id })
    Resque.inline = true
    get :unblock, params: { :id => contact.id }
    Resque.inline = false
    contact.reload
    contact.blocked.should eql false
    response.should redirect_to(itil_requester_url(contact.id))
  end

  # it "should find company with partial name" do
  #   new_company = FactoryBot.build(:company)
  #   new_company.save
  #   get :autocomplete, :v => new_company.name[0..2], :format => 'json'
  #   response.body.should =~ /#{new_company.name}/
  # end

  it "widget contact email for existing contact" do
    @sample_contact = @account.users.find_by(email: @sample_contact.email)
    get :contact_email, params: { :email => @sample_contact.email }, :format => 'widget'
    expect(response.body).to include(CGI.escapeHTML(@sample_contact.name))
  end

  it "widget contact email for new contact" do
    get :contact_email, params: { :email => Faker::Internet.email }, :format => 'widget'
    response.should render_template('itil/requesters/new')
  end

  it "should create a quick contact" do
    test_phone_no = Faker::PhoneNumber.phone_number
    post :create, params: { :user => { :name => Faker::Name.name, :email => "", :phone => test_phone_no } }
    @account.contacts.find_by(phone: test_phone_no).should be_an_instance_of(User)
  end

  it "should edit an existing contact" do
    contact = FactoryBot.build(:user, account: @acc, email: Faker::Internet.email, user_role: role,
               active: 1, password: "test")
    contact.save
    get :edit, params: { :id => contact.id }
    response.body.should =~ /Edit Requester/
    test_email = Faker::Internet.email
    puts test_email
    puts "\n\n\n"
    test_phone_no = Faker::PhoneNumber.phone_number
    stub_attachment_virus_check
    avatar_file = Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png','image/png')
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :update_contact, params: { id: @contact.id, user: { avatar_attributes: { content: avatar_file},
                                                   email: test_email,
                                                   job_title: "Developer",
                                                   phone: test_phone_no,
                                                   time_zone: contact.time_zone,
                                                   language: contact.language } }
      @account.reload
      edited_contact = @account.user_emails.user_for_email(test_email)
      edited_contact.should be_an_instance_of(User)
      edited_contact.phone.should be_eql(test_phone_no)
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      payload = YAML.safe_load(
        job[0]['args'][0]['performable'],
        permitted_classes: [Symbol, Sidekiq::Performable],
        aliases: true
      )
      payload.args[1][:email_body].should include(edited_contact.get_name_for_email)
      expect(payload.method_name.to_s.to_sym).to eq(:user_activation)
    end
  end

  it "should make a customer a full-time agent" do
    @account.subscription.update_column(:agent_limit, nil)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    customer = FactoryBot.build(:user, account: @acc, email: Faker::Internet.email, user_role: role)
    customer.save
    put :make_agent, params: { :id => customer.id }
    customer.reload
    full_time_agent = @account.agents.find_by(user_id: customer.id)
    full_time_agent.should be_an_instance_of(Agent)
    full_time_agent.occasional.should be_falsey
    expect(response).to redirect_to(edit_agent_path(customer.agent))
  end

  it "should make a customer an occasional agent" do
    occasional_customer = FactoryBot.build(:user, account: @acc, email: Faker::Internet.email, user_role: role)
    occasional_customer.save
    occasional_customer.reload
    put :make_occasional_agent, params: { :id => occasional_customer.id }
    occasional_agent = @account.agents.find_by(user_id: occasional_customer.id)
    occasional_agent.should be_an_instance_of(Agent)
    occasional_agent.occasional.should be_truthy
    expect(response).to redirect_to(edit_agent_path(occasional_customer.agent))
  end

  it "should restore a deleted contact" do
    customer = FactoryBot.build(:user, account: @acc, email: Faker::Internet.email, user_role: role,
               deleted: true)
    customer.save
    put :restore, params: { :id => customer.id }
    customer.reload
    customer.deleted?.should eql false
  end

  it "should delete an existing contact" do
    customer = FactoryBot.build(:user, account: @acc, email: Faker::Internet.email, user_role: role)
    customer.save
    customer.reload
    delete :destroy, params: { :id => customer.id }
    @account.all_users.find(customer.id).deleted.should be_truthy
  end

  #### Company revamp specs - User Tags Revamp Specs

  it "should create a contact given the names of the tags as :tag_names in params" do
 #newway
    tag_names = "#{Faker::Name.first_name}, #{Faker::Name.first_name}"
    fake_a_contact
    @params[:user].merge!(:tag_names => tag_names)
    post :create, params: @params
    contact = @account.contacts.find_by_name(@params[:user][:name])
    # contact.tag_names.should eql(tag_names)
    expect(tag_names.split(", ") - contact.tags.map(&:name)).to be_empty
  end

  it "should create a contact given the names of the tags as :tags in params" do
 #oldway
    tags = "#{Faker::Name.first_name}, #{Faker::Name.first_name}"
    fake_a_contact
    @params[:user].merge!(:tags => tags)
    post :create, params: @params
    contact = @account.contacts.find_by_name(@params[:user][:name])
    # contact.tag_names.should eql(tags)
    expect(tags.split(", ") - contact.tags.map(&:name)).to be_empty
  end

  it "should update a contact given the names of the tags as :tag_names in params" do
 #newway
    tag_names = "#{Faker::Name.first_name}, #{Faker::Name.first_name}"
    user      = add_new_user(@account)
    fake_a_contact
    @params.merge!(:id => user.id)
    @params[:user].merge!(:tag_names => tag_names)
    put :update, params: @params
    contact = @account.contacts.find_by_name(@params[:user][:name])
    expect(tag_names.split(", ") - contact.tags.map(&:name)).to be_empty
    # tag_names.split(',').all? do |tag_name|
    #   contact.tag_names.should include(tag_name)
    # end
  end

  it "should update a contact given the names of the tags as :tags in params" do
 #oldway
    tags = "#{Faker::Name.first_name}, #{Faker::Name.first_name}"
    user = add_new_user(@account)
    fake_a_contact
    @params.merge!(:id => user.id)
    @params[:user].merge!(:tags => tags)
    put :update, params: @params
    contact = @account.contacts.find_by_name(@params[:user][:name])
    expect(tags.split(", ") - contact.tags.map(&:name)).to be_empty
    # tags.split(',').all? do |tag|
    #   contact.tag_names.should include(tag)
    # end
  end

  it "should create a contact with :tag_names given both :tags and :tag_names in params" do
 #newway
    tag_names = "#{Faker::Name.first_name}, #{Faker::Name.first_name}"
    tags = "#{Faker::Name.first_name}, #{Faker::Name.first_name}"
    fake_a_contact
    @params[:user].merge!(:tag_names => tag_names, :tags => tags)
    post :create, params: @params
    contact = @account.contacts.find_by_name(@params[:user][:name])
    expect(tag_names.split(", ") - contact.tags.map(&:name)).to be_empty
    expect(tags.split(", ") - contact.tags.map(&:name)).not_to be_empty
    # contact.tag_names.should eql(tag_names)
    # contact.tag_names.should_not eql(tags)
  end

  it "should update a contact with :tag_names given both :tags and :tag_names in params" do
 #oldway
    tag_names = "#{Faker::Name.first_name}, #{Faker::Name.first_name}"
    tags = "#{Faker::Name.first_name}, #{Faker::Name.first_name}"
    user = add_new_user(@account)
    fake_a_contact
    @params.merge!(:id => user.id)
    @params[:user].merge!(:tag_names => tag_names, :tags => tags)
    put :update, params: @params
    contact = @account.contacts.find_by_name(@params[:user][:name])
    expect(tag_names.split(", ") - contact.tags.map(&:name)).to be_empty
    expect(tags.split(", ") - contact.tags.map(&:name)).not_to be_empty
    # tag_names.split(',').all? do |tag_name|
    #   contact.tag_names.should include(tag_name)
    # end
    # tags.split(',').all? do |tag|
    #   contact.tag_names.should_not include(tag)
    # end
  end
  
  it "should not update tag_names of a contact when they are nil in params" do
    tag_names = "#{Faker::Name.first_name}, #{Faker::Name.first_name}"
    user = add_new_user(@account)
    user.reload # for user_emails to refresh
    user.update(:tag_names => tag_names)
    user.reload
    user.tag_names.should eql(tag_names)
    fake_a_contact
    @params.merge!(:id => user.id)
    @params[:user].merge!(:tag_names => nil)
    put :update, params: @params, as: :json
    user.reload
    # user.tag_names.should eql(tag_names)
    expect(tag_names.split(", ") - user.tags.map(&:name)).to be_empty
  end

  it "should clear tag_names of a contact when they are '' in params" do
    tag_names = "#{Faker::Name.first_name},#{Faker::Name.first_name}"
    user = add_new_user(@account)
    user.reload # for user_emails to refresh
    user.update!(:tag_names => tag_names)
    user.reload
    actual = user.tag_names.split(',').map(&:strip)
    expect(actual).to match_array(tag_names.split(',').map(&:strip))
    fake_a_contact
    @params.merge!(:id => user.id)
    @params[:user].merge!(:tag_names => '')
    put :update, params: @params
    user.reload
    user.tag_names.should eql('')
  end

  it "should not raise Name can't be blank error for tags,
      instead clear tags when tag_names is ' ' in params" do
    tag_names = "#{Faker::Name.first_name}, #{Faker::Name.first_name}"
    user = add_new_user(@account)
    user.reload # for user_emails to refresh
    user.update(:tag_names => tag_names)
    user.reload
    user.tag_names.should eql(tag_names)
    fake_a_contact
    @params.merge!(:id => user.id)
    @params[:user].merge!(:tag_names => '')
    put :update, params: @params
    user.reload
    user.tag_names.should eql('')
  end

  context "For Contacts with custom fields" do

    before_all do
      @account = Account.fetch_by_id(@account.id)
      @account.make_current
      @user = FactoryBot.build(:user, account: @acc, phone: Faker::PhoneNumber.phone_number, email: Faker::Internet.email, user_role: nil, active: true)
      @user.save
      custom_field_params.each do |field|
        params = cf_params(field)
        create_contact_field params
      end
    end

    before(:each) do
      login_admin
      # flush cache
      key = MemcacheKeys.multi_key(:contact_form_fields, @account.id, @account.contact_form.id)
      MemcacheKeys.delete_from_cache key
    end

    it "should render for new user template with custom fields" do
      get :new
      expect(response).to be_successful
      response.should render_template('itil/requesters/new')
      custom_field_params.each {|field| response.body.should =~ /#{field[:label]}/ }
    end

    it "should create a new contact with custom fields" do
      test_email = Faker::Internet.email
      text = Faker::Lorem.words(number: 4).join(" ")
      url = Faker::Internet.url
      stub_attachment_virus_check
      avatar_file = Rack::Test::UploadedFile.new('spec/fixtures/files/image33kb.jpg', 'image/jpg')
      post :create_contact, params: { user: { avatar_attributes: { content: avatar_file },
                                       name: Faker::Name.name,
                                       custom_field: contact_params({ linetext: text, testimony: Faker::Lorem.paragraphs.join, all_ticket: "false",
                                                         agt_count: '34', fax: Faker::PhoneNumber.phone_number, url: url, date: date_time,
                                                         category: 'Tenth'}),
                                       email: test_email,
                                       time_zone: 'Chennai',
                                       language: 'en'
                                      } }
      new_user = @account.user_emails.user_for_email(test_email)
      new_user.should be_an_instance_of(User)
      new_user.flexifield_without_safe_access.should_not be_nil
      new_user.send("cf_linetext").should eql(text)
      new_user.send("cf_category").should eql "Tenth"
      new_user.send("cf_agt_count").should eql(34)
      new_user.send("cf_show_all_ticket").should be_falsey
      new_user.send("cf_file_url").should eql(url)
      new_user.avatar.should_not be_nil
      new_user.avatar.content_file_name.should eql "image33kb.jpg"
    end

    it "should create a new contact with custom fields value as null" do
      test_email = Faker::Internet.email
      name = "#{Faker::Name.first_name} #{Faker::Name.last_name}"
      post :create_contact, params: { :user => { :name => name,
                                       :custom_field => contact_params,
                                       :email => test_email, 
                                       :job_title => "Developer", 
                                       :time_zone => "Chennai", 
                                       :language => "en" 
                                      } }
      new_user = @account.user_emails.user_for_email(test_email)
      new_user.should be_an_instance_of(User)
      new_user.name.should eql(name)
      new_user.job_title.should eql "Developer"

      # if account contains contact_custom_fields, ContactfieldData will be build and saved even though custom_field values are null
      # Only if the account doesn't have custom_fields, ContactfieldData will not build.
      new_user.flexifield_without_safe_access.should_not be_nil 
    end

    it "should update a contact with custom fields" do
      text = Faker::Lorem.words(number: 4).join(" ")
      # @user.flexifield_without_safe_access.should be_nil
      stub_attachment_virus_check
      avatar_file = Rack::Test::UploadedFile.new('spec/fixtures/files/image33kb.jpg', 'image/jpg')
      put :update_contact, params: {:id => @user.id, 
                            :user =>{ :avatar_attributes => {:content => avatar_file},
                                      :name => Faker::Name.name,
                                      :custom_field => contact_params({:linetext => "updated text", :testimony => text, 
                                                        :all_ticket => "true", :agt_count => "7", :category => "First"}),
                                      :email => @user.email, 
                                      :job_title => "QA", 
                                      :time_zone => "Chennai", 
                                      :language => "en" 
                                    }
                            }
      user = @account.users.find(@user.id)
      user.job_title.should eql "QA"
      user.flexifield_without_safe_access.should_not be_nil
      user.send("cf_testimony").should eql(text)
      user.send("cf_category").should eql "First"
      user.send("cf_agt_count").should eql(7)
      user.send("cf_show_all_ticket").should be_truthy
      user.send("cf_file_url").should be_nil
      user.send("cf_linetext").should eql("updated text")
      user.avatar.should_not be_nil
      user.avatar.content_file_name.should eql "image33kb.jpg"
    end

    it "should update a contact with custom fields with null values" do
      @user.reload
      @user.flexifield_without_safe_access.should_not be_nil
      name = "#{Faker::Name.first_name} #{Faker::Name.last_name}"
      stub_attachment_virus_check
      avatar_file = Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png','image/png')
      put :update_contact, params: {:id => @user.id, 
                            :user => { :avatar_attributes => {:content => avatar_file, :_destroy =>"0"},
                                       :name => name,
                                       :custom_field => contact_params,
                                       :email => @user.email, 
                                       :time_zone => "Chennai", 
                                       :language => "en" 
                                      }
                            }
      user = @account.users.find(@user.id)
      user.name.should eql(name)
      
      # if account contains contact_custom_fields, ContactfieldData will be build and saved even though custom_field values are null
      # Only if the account doesn't have custom_fields, ContactfieldData will not build.
      user.flexifield_without_safe_access.should_not be_nil
      user.avatar.content_file_name.should eql "image4kb.png"
    end

    it "should not create a user if mandatory fields is null" do
      contact_field = @account.contact_form.fields.find_by(name: "cf_linetext")
      contact_field.update(:required_for_agent => true)
      test_email = Faker::Internet.email
      post :create_contact, params: { user: { name: Faker::Name.name,
                                       custom_field: contact_params({ testimony: Faker::Lorem.paragraphs.join, all_ticket: 'false',
                                                         agt_count: '34', fax: Faker::PhoneNumber.phone_number, url: Faker::Internet.url,
                                                         date: date_time, category: 'Third'}),
                                       email: test_email,
                                       time_zone: 'Chennai',
                                       language: 'en'
                                      } }
      response.body.should =~ /prohibited this user from being saved/
      response.body.should =~ /#{contact_field.label} cannot be blank/
      @account.user_emails.user_for_email(test_email).should_not be_an_instance_of(User)
    end

    it "should not update a contact if mandatory fields is null" do
      contact_field = @account.contact_form.fields.find_by(name: "cf_show_all_ticket")
      contact_field.update(:required_for_agent => true)
      #if check box is a mandatory field, value of the field should be always true.
      put :update_contact, params: { id: @user.id,
                            user: { name: Faker::Name.name,
                                       custom_field: contact_params({ linetext: Faker::Lorem.words(number: 3).join, all_ticket: 'false',
                                                         fax: Faker::PhoneNumber.phone_number, date: date_time,
                                                         category: 'Second'}),
                                       email: @user.email,
                                       time_zone: 'Sydney',
                                       language: 'en' } }
      user = @account.users.find(@user.id)
      user.time_zone.should_not eql "Sydney"
      user.time_zone.should eql "Chennai"
      response.body.should =~ /prohibited this user from being saved/
      response.body.should =~ /#{contact_field.label} cannot be blank/
      user.flexifield_without_safe_access.should_not be_nil
    end

    it "should create a new contact" do
 # single line text with regex validation.
      test_email = Faker::Internet.email
      text = Faker::Lorem.words(number: 4).join(" ")
      post :create_contact, params: { :user => { :name => Faker::Name.name,
                                       :custom_field => contact_params({:linetext => text, :all_ticket => "true", 
                                                          :text_regex_vdt => "Helpdesk Software", :category => "Third" }),
                                       :email => test_email, 
                                       :time_zone => "Chennai", 
                                       :language => "en" 
                                      }}
      new_user = @account.user_emails.user_for_email(test_email)
      new_user.should be_an_instance_of(User)
      new_user.flexifield_without_safe_access.should_not be_nil
      new_user.send("cf_linetext").should eql(text)
      new_user.send("cf_category").should eql "Third"
      new_user.send("cf_show_all_ticket").should be_truthy
      new_user.send("cf_linetext_with_regex_validation").should eql "Helpdesk Software"
    end
  end
end
