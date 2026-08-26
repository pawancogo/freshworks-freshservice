require 'spec_helper'
RSpec.describe DepartmentsController, type: :controller, v2_controller: true do
  include JsonPattern
  include DepartmentsTestHelper
  include ControllerTestHelper
  def wrap_cname(params)
    { :department => params }
  end
  before do
    User.reset_current
    setup
    @agent.reload
  end
  before_all do
    cf = create_department_custom_field(:label => Faker::Lorem.words(number: 2).join(" "), :type => :custom_text)
    user = @account.technicians.where(:active => true).first
    @account.departments.create(:name => Faker::Lorem.words(number: 2).join, :description => Faker::Lorem.sentence(word_count: 3), :department_users_attributes => ({ :head_id => user.id, :prime_user_id => user.id }), :domain_names => ("#{Faker::Internet.domain_name},#{Faker::Internet.domain_name}"), :custom_field => ({ :"#{cf.name}" => Faker::Lorem.words(number: 2).join }))
  end
  def get_department
    @account.departments.first
  end
  it "create with name" do
    begin
      (dept_names = [Faker::Company.name, "Name with a <>", "Tom & Jerry", "\\dept name/"]
      dept_names.each do |dept_name|
        dep_params = { :name => dept_name, :description => "This is a test department" }
        post(:create, construct_params(dep_params))
        assert_response(200)
        department = @account.departments.find_by(:name => html_amp_sanitize(dept_name))
        match_json(department_pattern(department))
      end)
    ensure
      @account.departments.where(:name => (dept_names.map { |name| html_amp_sanitize(name) })).delete_all
    end
  end
  it 'create with workspace_id in ESM saves as global workspace_id' do
    begin
      dept_names = [Faker::Company.name, 'Name with a <>', 'Tom & Jerry', '\\dept name/']
      dept_names.each do |dept_name|
        dep_params = { name: dept_name, workspace_id: @account.workspaces.primary_workspace.display_id }
        post(:create, params: construct_params(dep_params)[:params])
        assert_response(200)
        department = @account.departments.find_by(name: html_amp_sanitize(dept_name))
        assert_equal department.workspace_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        match_json(department_pattern(department))
      end
    ensure
      @account.departments.where(name: dept_names.map { |name| html_amp_sanitize(name) }).delete_all
    end
  end

  it 'create with workspace_id in MSP', account_mode: :msp do
    begin
      dept_names = [Faker::Company.name, 'Name with a <>', 'Tom & Jerry', '\\dept name/']
      dept_names.each do |dept_name|
        dep_params = { name: dept_name, workspace_id: @account.workspaces.primary_workspace.display_id }
        post(:create, params: construct_params(dep_params)[:params])
        assert_response(200)
        department = @account.departments.find_by(name: html_amp_sanitize(dept_name))
        assert_equal department.workspace_id, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
        match_json(department_pattern(department))
      end
    ensure
      @account.departments.where(name: dept_names.map { |name| html_amp_sanitize(name) }).delete_all
    end
  end

  it 'create with invalid workspace_id' do
    begin
      dept_names = [Faker::Company.name, 'Name with a <>', 'Tom & Jerry', '\\dept name/']
      dept_names.each do |dept_name|
        dep_params = { name: dept_name, workspace_id: 999999 }
        post(:create, params: construct_params(dep_params)[:params])
      end
    rescue => e
      assert_equal(e.message, 'Validation failed: Invalid Workspace')
    ensure
      @account.departments.where(name: dept_names.map { |name| html_amp_sanitize(name) }).delete_all
    end
  end

  it 'create with invalid workspace_id when flag is off' do
    begin
      dept_names = [Faker::Company.name, 'Name with a <>', 'Tom & Jerry', '\\dept name/']
      dept_names.each do |dept_name|
        dep_params = { name: dept_name, workspace_id: 999999 }
        post(:create, params: construct_params(dep_params)[:params])
      end
    rescue => e
      assert_equal(e.message, 'Validation failed: Invalid Workspace')
    ensure
      @account.departments.where(name: dept_names.map { |name| html_amp_sanitize(name) }).delete_all
    end
  end

  it 'create with default workspace_id' do
    begin
      dept_names = [Faker::Company.name, 'Name with a <>', 'Tom & Jerry', '\\dept name/']
      dept_names.each do |dept_name|
        dep_params = { name: dept_name, workspace_id: 1 }
        post(:create, params: construct_params(dep_params)[:params])
        assert_response(200)
        department = @account.departments.find_by(name: html_amp_sanitize(dept_name))
        assert_equal department.workspace_id, 1
      end
    ensure
      @account.departments.where(name: (dept_names.map { |name| html_amp_sanitize(name) })).delete_all
    end
  end
  it "create with empty description" do
    begin
      (dept_names = [Faker::Company.name, "Name with a <>", "Tom & Jerry", "\\dept name/"]
      dept_names.each do |dept_name|
        dep_params = { :name => dept_name, :description => "" }
        post(:create, construct_params(dep_params))
        assert_response(200)
        department = @account.departments.find_by(:name => html_amp_sanitize(dept_name))
        match_json(department_pattern(department))
      end)
    ensure
      @account.departments.where(:name => (dept_names.map { |name| html_amp_sanitize(name) })).delete_all
    end
  end
  it "create with name domains" do
    dep_name = Faker::Company.name
    dep_params = { :name => dep_name, :description => "This is a test department", :domains => ([Faker::Internet.domain_name, Faker::Internet.domain_name]) }
    post(:create, construct_params(dep_params))
    assert_response(200)
    department = @account.departments.find_by(:name => dep_name)
    match_json(department_pattern(department))
  end
  it "create with name users" do
    head_user_id = @account.users.first.id
    prime_user_id = @account.users.second.id
    dep_name = Faker::Company.name
    dep_params = { :name => dep_name, :description => "This is a test department", :head_user_id => head_user_id, :prime_user_id => prime_user_id }
    post(:create, construct_params(dep_params))
    assert_response(200)
    department = @account.departments.find_by(:name => dep_name)
    match_json(department_pattern(department))
  end
  it "create with name custom fields with required" do
    dep_name = Faker::Company.name
    create_department_custom_field(:label => "Text", :type => :custom_text, :required => true)
    create_department_custom_field(:label => "MultiText", :type => :custom_paragraph, :required => true)
    create_department_custom_field(:label => "Number", :type => :custom_number, :required => true)
    create_department_custom_field(:label => "Checkbox", :type => :custom_checkbox, :required => true)
    create_department_custom_field(:label => "Url", :type => :custom_url, :required => true)
    create_department_custom_field(:label => "PhoneNumber", :type => :custom_phone_number, :required => true)
    create_department_custom_field(:label => "Date", :type => :custom_date_time, :required => true)
    choices = []
    (1..3).each do |val|
      (choices << { :value => ("Choice #{val}"), :position => val, :account_id => @account.id })
    end
    dropdown_field = create_department_custom_field(:label => "DropDown", :type => :custom_dropdown, :custom_field_choices_attributes => choices)
    dep_params = { :name => dep_name, :custom_fields => ({ :text => "test", :date => "1995-07-06", :multitext => "test test", :number => 12345, :checkbox => true, :url => "https://google.com", :phonenumber => "12345", :dropdown => "Choice 1" }) }
    post(:create, construct_params(dep_params))
    assert_response(200)
    department = @account.departments.find_by(:name => dep_name)
    match_json(department_pattern(department))
  end
  it "create with name custom fields with not required" do
    dep_name = Faker::Company.name
    create_department_custom_field(:label => "Text", :type => :custom_text, :required => false)
    create_department_custom_field(:label => "MultiText", :type => :custom_paragraph, :required => false)
    create_department_custom_field(:label => "Number", :type => :custom_number, :required => false)
    create_department_custom_field(:label => "Checkbox", :type => :custom_checkbox, :required => false)
    create_department_custom_field(:label => "Url", :type => :custom_url, :required => false)
    create_department_custom_field(:label => "PhoneNumber", :type => :custom_phone_number, :required => false)
    create_department_custom_field(:label => "Date", :type => :custom_date_time, :required => false)
    choices = []
    (1..3).each do |val|
      (choices << { :value => ("Choice #{val}"), :position => val, :account_id => @account.id })
    end
    dropdown_field = create_department_custom_field(:label => "DropDown", :type => :custom_dropdown, :custom_field_choices_attributes => choices)
    dep_params = { :name => dep_name, :custom_fields => ({}) }
    post(:create, construct_params(dep_params))
    assert_response(200)
    department = @account.departments.find_by(:name => dep_name)
    match_json(department_pattern(department))
  end
  it "create with custom fields partial required" do
    dep_name = Faker::Company.name
    create_department_custom_field(:label => "Text", :type => :custom_text, :required => true)
    create_department_custom_field(:label => "MultiText", :type => :custom_paragraph, :required => true)
    create_department_custom_field(:label => "Number", :type => :custom_number, :required => true)
    create_department_custom_field(:label => "Checkbox", :type => :custom_checkbox, :required => false)
    create_department_custom_field(:label => "Url", :type => :custom_url, :required => false)
    create_department_custom_field(:label => "PhoneNumber", :type => :custom_phone_number, :required => false)
    create_department_custom_field(:label => "Date", :type => :custom_date_time, :required => false)
    dep_params = { :name => dep_name, :custom_fields => ({ :text => "hello", :multitext => "this is multi line", :number => 12345 }) }
    post(:create, construct_params(dep_params))
    assert_response(200)
    department = @account.departments.find_by(:name => dep_name)
    match_json(department_pattern(department))
  end
  it "create with all fields" do
    dep_name = Faker::Company.name
    head_user_id = @account.users.first.id
    prime_user_id = @account.users.second.id
    create_department_custom_field(:label => "Text", :type => :custom_text, :required => true)
    create_department_custom_field(:label => "MultiText", :type => :custom_paragraph, :required => true)
    create_department_custom_field(:label => "Number", :type => :custom_number, :required => true)
    create_department_custom_field(:label => "Checkbox", :type => :custom_checkbox, :required => true)
    create_department_custom_field(:label => "Url", :type => :custom_url, :required => true)
    create_department_custom_field(:label => "PhoneNumber", :type => :custom_phone_number, :required => true)
    create_department_custom_field(:label => "Date", :type => :custom_date_time, :required => true)
    choices = []
    (1..3).each do |val|
      (choices << { :value => ("Choice #{val}"), :position => val, :account_id => @account.id })
    end
    dropdown_field = create_department_custom_field(:label => "DropDown", :type => :custom_dropdown, :custom_field_choices_attributes => choices)
    dep_params = { :name => dep_name, :description => "This is a test department", :domains => ([Faker::Internet.domain_name, Faker::Internet.domain_name]), :head_user_id => head_user_id, :prime_user_id => prime_user_id, :custom_fields => ({ :text => "test", :date => "1995-07-06", :multitext => "test test", :number => 12345, :checkbox => true, :url => "https://google.com", :phonenumber => "12345", :dropdown => "Choice 1" }) }
    post(:create, construct_params(dep_params))
    assert_response(200)
    department = @account.departments.find_by(:name => dep_name)
    match_json(department_pattern(department))
  end
  it "create with no name" do
    dep_params = { :description => "This is a test department" }
    post(:create, construct_params(dep_params))
    assert_response(400)
    match_json([bad_request_error_pattern("name", :missing_field, :code => :missing_field)])
  end
  it "create with name blank" do
    dep_params = { :name => "", :description => "This is a test department" }
    post(:create, construct_params(dep_params))
    assert_response(400)
    match_json([bad_request_error_pattern("name", :blank)])
  end
  it "create with name already present" do
    begin
      dep = get_department
      dep_params = { name: dep.name, description: 'Testing it with already exists' }
      post(:create, params: construct_params(dep_params)[:params])
    rescue e
      assert_equal(e.message, 'Validation failed: Name has already been taken')
    end
  end
  it "create with invalid user ids" do
    dep_name = Faker::Company.name
    head_user_id = rand((-100..0))
    prime_user_id = rand((-100..0))
    dep_params = { :name => dep_name, :head_user_id => head_user_id, :prime_user_id => prime_user_id }
    post(:create, construct_params(dep_params))
    assert_response(400)
    match_json([bad_request_error_pattern("head_user_id", :invalid_head_id, :invalid_head_id => head_user_id, :code => :invalid_value), bad_request_error_pattern("prime_user_id", :invalid_prime_user_id, :invalid_prime_user_id => prime_user_id, :code => :invalid_value)])
  end
  it "create with existing domain names" do
    dom_dep_name = Faker::Company.name
    domain_names = ["#{Faker::Internet.domain_name}"]
    dep_params = { :name => dom_dep_name, :description => "This is a test department", :domains => domain_names }
    post(:create, construct_params(dep_params))
    dep_name = Faker::Company.name
    dep_params = { :name => dep_name, :description => "This is a test department", :domains => domain_names }
    post(:create, construct_params(dep_params))
    assert_response(400)
    match_json([bad_request_error_pattern("domains", "The following domains have already been associated with other departments: #{domain_names.join(",")}(#{dom_dep_name})", :code => :invalid_value)])
  end
  it "create with invalid domain names" do
    dep_name = Faker::Company.name
    domain_names = ["invalid_domain"]
    dep_params = { :name => dep_name, :description => "This is a test department", :domains => domain_names }
    post(:create, construct_params(dep_params))
    assert_response(400)
    match_json([bad_request_error_pattern("domains", "The following domains are invalid: #{domain_names.join(",")}", :code => :invalid_value)])
  end
  it "create with required custom field missing" do
    begin
      (dep_name = Faker::Company.name
        req_text = create_department_custom_field(label: 'required text', type: :custom_text, required: true)
        dep_params = { :name => dep_name }
        post(:create, construct_params(dep_params))
        assert_response(400)
        match_json([bad_request_error_pattern("required_text", :datatype_mismatch, :code => :missing_field, :expected_data_type => (String))]))
    ensure
      (@account.department_form_from_cache.delete_field(req_text.id)
      @account.clear_department_form_from_cache)
    end
  end
  it "create department with description having more than 255 characters" do
    dep_name = Faker::Company.name
    dep_params = { :name => dep_name, :description => Faker::Lorem.sentence(word_count: 300) }
    post(:create, construct_params(dep_params))
    assert_response(200)
    department = @account.departments.find_by(:name => dep_name)
  end
  it "update department with description having more than 255 characters" do
    dept = get_department
    dept_desc = Faker::Lorem.sentence(word_count: 300)
    params_hash = { :description => dept_desc }
    post(:update, construct_params({ :id => dept.id }, params_hash))
    dept.reload
    assert_response(200)
    expect((dept.description == dept_desc)).to be_truthy
  end
  it 'update department with workspace id' do
    dept = get_department
    params_hash = { workspace_id: @account.workspaces.primary_workspace.display_id }
    post(:update, params: construct_params({ id: dept.id }, params_hash)[:params])
    dept.reload
    assert_response(200)
    expect((dept.workspace_id == @account.workspaces.primary_workspace.display_id)).to be_truthy
  end

  it 'update department without workspace id when flag is enabled', account_mode: :msp do
    begin
      dept_name = Faker::Company.name
      dep_params = { name: dept_name, workspace_id: @account.workspaces.primary_workspace.display_id }
      post(:create, params: construct_params(dep_params)[:params])
      department = @account.departments.find_by(name: html_amp_sanitize(dept_name))
      dept_desc = Faker::Lorem.sentence(word_count: 300)
      params_hash = { description: dept_desc }
      controller.instance_variable_set(:@current_workspace, nil)
      post(:update, params: construct_params({ id: department.id }, params_hash)[:params])
      department.reload
      assert_response(200)
    ensure
    end
  end

  it 'update department without workspace id when flag is enabled' do
    begin
      dept = get_department
      params_hash = { workspace_id: @account.workspaces.primary_workspace.display_id }
      post(:update, params: construct_params({ id: dept.id }, params_hash)[:params])
      dept.reload
      assert_response(200)
      expect((dept.workspace_id == @account.workspaces.primary_workspace.display_id)).to be_truthy
    ensure
    end
  end

  it 'update department with invalid workspace id when flag is on' do
    begin
      dept = get_department
      params_hash = { workspace_id: 999999 }
      post(:update, params: construct_params({ id: dept.id }, params_hash)[:params])
    rescue => e
      assert_equal(e.message, 'Validation failed: Invalid Workspace')
    ensure
    end
  end

  it 'update department with invalid workspace id when flag is off' do
    dept = get_department
    params_hash = { workspace_id: 999999 }
    begin
      post(:update, params: construct_params({ id: dept.id }, params_hash)[:params])
    rescue => e
      assert_equal(e.message, 'Validation failed: Client Invalid Workspace')
    end
  end

  it "update department with special character names" do
    dept = get_department
    dept_desc = Faker::Lorem.sentence(word_count: 300)
    dept_names = []
    dept_names.each do |dept_name|
      params_hash = { :name => dept_name, :description => dept_desc }
      post(:update, construct_params({ :id => dept.id }, params_hash))
      dept.reload
      assert_response(200)
      expect((dept.description == dept_desc)).to be_truthy
    end
  end
  it "update department with valid params" do
    dept = get_department
    head_user_id = @account.users.first.id
    prime_user_id = @account.users.second.id
    domains = ["amazon.com"]
    dept_name = Faker::Lorem.characters(number: 15)
    params_hash = { :name => dept_name, :description => "Test description", :head_user_id => head_user_id, :prime_user_id => prime_user_id, :domains => domains }
    post(:update, construct_params({ :id => dept.id }, params_hash))
    dept.reload
    assert_response(200)
    expect((dept.name == dept_name)).to be_truthy
    expect((dept.description == "Test description")).to be_truthy
    expect((dept.head_id == head_user_id)).to be_truthy
    expect((dept.prime_user_id == prime_user_id)).to be_truthy
    match_json(department_pattern(dept))
  end
  it "update department with invalid params" do
    dept = get_department
    params_hash = { name: 12345, description: 12345, head_user_id: 'test', prime_user_id: 'test' }
    post(:update, construct_params({ :id => dept.id }, params_hash))
    assert_response(400)
    match_json([
      bad_request_error_pattern(
        'name', :datatype_mismatch, code: :missing_field, expected_data_type: 'String', prepend_msg: :input_received, given_data_type: Integer
      ),
      bad_request_error_pattern(
        'description', :datatype_mismatch, code: :missing_field, expected_data_type: 'String', prepend_msg: :input_received, given_data_type: Integer
      ),
      bad_request_error_pattern(
        'head_user_id', :datatype_mismatch, code: :missing_field, expected_data_type: 'Integer', prepend_msg: :input_received, given_data_type: String
      ),
      bad_request_error_pattern(
        'prime_user_id', :datatype_mismatch, code: :missing_field, expected_data_type: 'Integer', prepend_msg: :input_received, given_data_type: String
      )
    ])
  end
  it "update dept with existing name" do
    dept = get_department
    dept_name = @account.departments.second.name
    params_hash = { :name => dept_name }
    post(:update, construct_params({ :id => dept.id }, params_hash))
    assert_response(409)
    match_json([bad_request_error_pattern("name", :"has already been taken", :code => :duplicate_value)])
  end
  it "update department with valid custom fields" do
    dept = get_department
    create_department_custom_field(:label => "Text", :type => :custom_text)
    create_department_custom_field(:label => "MultiText", :type => :custom_paragraph)
    create_department_custom_field(:label => "Number", :type => :custom_number)
    create_department_custom_field(:label => "Checkbox", :type => :custom_checkbox)
    create_department_custom_field(:label => "Url", :type => :custom_url)
    create_department_custom_field(:label => "PhoneNumber", :type => :custom_phone_number)
    create_department_custom_field(:label => "Date", :type => :custom_date_time)
    choices = []
    (1..3).each do |val|
      (choices << { :value => ("Choice #{val}"), :position => val, :account_id => @account.id })
    end
    dropdown_field = create_department_custom_field(:label => "DropDown", :type => :custom_dropdown, :custom_field_choices_attributes => choices)
    params_hash = { :custom_fields => ({ :text => "test", :date => "1995-07-06", :multitext => "test test", :number => 12345, :checkbox => true, :url => "https://google.com", :phonenumber => "12345", :dropdown => "Choice 1" }) }
    post(:update, construct_params({ :id => dept.id }, params_hash))
    assert_response(200)
    match_json(department_pattern(dept))
  end
  it "update with invalid custom fields" do
    dept = get_department
    dept = get_department
    create_department_custom_field(:label => "Text", :type => :custom_text)
    create_department_custom_field(:label => "MultiText", :type => :custom_paragraph)
    create_department_custom_field(:label => "Number", :type => :custom_number)
    create_department_custom_field(:label => "Checkbox", :type => :custom_checkbox)
    create_department_custom_field(:label => "Url", :type => :custom_url)
    create_department_custom_field(:label => "PhoneNumber", :type => :custom_phone_number)
    create_department_custom_field(:label => "Date", :type => :custom_date_time)
    choices = []
    (1..3).each do |val|
      (choices << { :value => ("Choice #{val}"), :position => val, :account_id => @account.id })
    end
    dropdown_field = create_department_custom_field(:label => "DropDown", :type => :custom_dropdown, :custom_field_choices_attributes => choices)
    params_hash = { :custom_fields => ({ :text => 1234, :date => "1234", :multitext => 1234, :number => "12345", :checkbox => "true", :url => "google.com", :phonenumber => 12345, :dropdown => 1234 }) }
    post(:update, construct_params({ :id => dept.id }, params_hash))
    assert_response(400)
    match_json([bad_request_error_pattern("text", :datatype_mismatch, :code => :missing_field, :expected_data_type => "String", :prepend_msg => :input_received, :given_data_type => (Integer)), bad_request_error_pattern("multitext", :datatype_mismatch, :code => :missing_field, :expected_data_type => "String", :prepend_msg => :input_received, :given_data_type => (Integer)), bad_request_error_pattern("number", :datatype_mismatch, :code => :missing_field, :expected_data_type => "Integer", :prepend_msg => :input_received, :given_data_type => (String)), bad_request_error_pattern("checkbox", :datatype_mismatch, :code => :missing_field, :expected_data_type => "Boolean", :prepend_msg => :input_received, :given_data_type => (String)), bad_request_error_pattern("phonenumber", :datatype_mismatch, :code => :missing_field, :expected_data_type => "String", :prepend_msg => :input_received, :given_data_type => (Integer)), bad_request_error_pattern("date", :invalid_date, :accepted => "combined date and time ISO8601"), bad_request_error_pattern("url", :invalid_format, :accepted => "valid URL")])
  end
  it "update invalid dropdown choice" do
    choices = []
    (1..3).each do |val|
      (choices << { :value => ("Choice #{val}"), :position => val, :account_id => @account.id })
    end
    dropdown_field = create_department_custom_field(:label => "DropDown", :type => :custom_dropdown, :custom_field_choices_attributes => choices)
    dept = get_department
    params_hash = { :custom_fields => ({ :dropdown => "test" }) }
    post(:update, construct_params({ :id => dept.id }, params_hash))
    assert_response(400)
    match_json([bad_request_error_pattern("dropdown", :not_included, :list => "Choice 1,Choice 2,Choice 3")])
  end
  it "update with invalid head user id" do
    dept = get_department
    head_user_id = rand((100..200))
    params_hash = { :head_user_id => head_user_id }
    post(:update, construct_params({ :id => dept.id }, params_hash))
    assert_response(400)
    match_json([bad_request_error_pattern("head_user_id", :invalid_head_id, :invalid_head_id => head_user_id)])
  end
  it "update with invalid prime user id" do
    dept = get_department
    prime_user_id = rand((100..200))
    params_hash = { :prime_user_id => prime_user_id }
    post(:update, construct_params({ :id => dept.id }, params_hash))
    assert_response(400)
    match_json([bad_request_error_pattern("prime_user_id", :invalid_prime_user_id, :invalid_prime_user_id => prime_user_id)])
  end
  it "update with invalid domains" do
    dept = get_department
    domains = ["amazon"]
    params_hash = { :domains => domains }
    post(:update, construct_params({ :id => dept.id }, params_hash))
    assert_response(400)
    match_json([bad_request_error_pattern("domains", "The following domains are invalid: #{domains.join(",")}", :code => :invalid_value)])
  end
  it "update with existing domains" do
    dept = @account.departments.second
    dept1 = get_department
    domain = dept1.department_domains.create(:name => "amazon.com")
    domain_name = domain.name.split(",")
    params_hash = { :domains => domain_name }
    post(:update, construct_params({ :id => dept.id }, params_hash))
    assert_response(400)
    match_json([bad_request_error_pattern("domains", "The following domains have already been associated with other departments: #{domain.name}(#{dept1.name})", :code => :invalid_value)])
  end
  it "update with no name" do
    dept = get_department
    params_hash = { :name => "" }
    post(:update, construct_params({ :id => dept.id }, params_hash))
    assert_response(400)
    match_json([bad_request_error_pattern("name", :blank)])
  end
  it "update without required custom field" do
    begin
      req_text = create_department_custom_field(label: 'required text', type: :custom_text, required: true)
      @account.clear_department_form_from_cache
      # Fresh department: after(:each) removes form fields but not department_form_field_data; reusing
      # get_department can leave a value in the first cf_str* column that satisfies the new required field.
      user = @account.technicians.where(:active => true).first
      dept = @account.departments.build(
        :name => Faker::Company.name,
        :description => Faker::Lorem.sentence(word_count: 3),
        :department_users_attributes => ({ :head_id => user.id, :prime_user_id => user.id }),
        :domain_names => ("#{Faker::Internet.domain_name},#{Faker::Internet.domain_name}")
      )
      dept.import = true
      dept.save!
      params_hash = { :name => Faker::Company.name }
      post(:update, construct_params({ :id => dept.id }, params_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("required_text", :datatype_mismatch, :code => :missing_field, :expected_data_type => (String))])
    ensure
      (@account.department_form_from_cache.delete_field(req_text.id)
      @account.clear_department_form_from_cache) if req_text
    end
  end
  it "update without privilege" do
    dept = @account.departments.last
    params_hash = { name: 'privilege test' }
    allow(controller).to receive(:esm_allowed?).and_return(false)
    post(:update, params: construct_params({ id: dept.id }, params_hash)[:params])
    assert_response(403)
    match_json(request_error_pattern(:access_denied))
  end
  it "destroy" do
    dept = @account.departments.last
    delete(:destroy, construct_params(:id => dept.id))
    assert_response(204)
    expect(Itil::Department.find_by(:id => dept.id)).to(be_nil)
  end
  it "destroy without privilege" do
    dept = @account.departments.last
    allow(controller).to receive(:esm_allowed?).and_return(false)
    delete(:destroy, params: construct_params(id: dept.id)[:params])
    assert_response(403)
    match_json(request_error_pattern(:access_denied))
  end
  it "destroy invalid dept" do
    delete(:destroy, construct_params(:id => 100))
    assert_response(404)
  end
  it "index" do
    get(:index, controller_params)
    assert_response(200)
  end
  it 'index private api itsm', account_mode: :msp do
    stub_private_api
    get(:index, params: controller_params[:params])
    assert_response(200)
  end
  it 'index private api msp', account_mode: :itsm do
    stub_private_api
    get(:index, params: controller_params[:params])
    assert_response(200)
  end
  it 'index with flag on' do
    stub_private_api
    get(:index, params: controller_params[:params])
    assert_response(200)
  end
  it 'index with flag on and not private api' do
    get(:index, params: controller_params[:params])
    assert_response(200)
  end
  it "index for listing departments" do
    get(:index, controller_params)
    assert_response(200)
    match_json(department_index_pattern(Account.current.departments.all))
  end
  it "index with link header" do
    per_page = (Account.current.departments.count - 1)
    get(:index, controller_params(:per_page => per_page))
    assert_response(200)
    expect((JSON.parse(response.body)["departments"].count == per_page)).to be_truthy
    expect(response.headers["Link"]).to(eq("<http://#{@request.host}/api/v2/departments?per_page=#{per_page}&page=2>; rel=\"next\""))
    get(:index, controller_params(:per_page => per_page, :page => 2))
    assert_response(200)
    expect((JSON.parse(response.body)["departments"].count == 1)).to be_truthy
    expect(response.headers["Link"]).to(be_nil)
  end
  it "index with query" do
    begin
      (dept_names = ["\u0627\u0633\u0645 \u0627\u0644\u0642\u0633\u0645", "\u90E8\u95E8\u540D\u79F0", "\u043D\u0430\u0437\u0432\u0430\u043D\u0438\u0435 \u043E\u0442\u0434\u0435\u043B\u0430", "\u90E8\u7F72\u540D", "Nom du d\u00E9partement", "hello's team", "name with < and this >", "&\"/asasfd*~123.,"]
      dept_names.each do |dept_name|
        department = create_department(:name => dept_name)
        allow(controller).to receive(:load_objects).and_return([department])
        controller.instance_variable_set(:@items, [department])
        get(:index, controller_params(:query => ("name:'#{dept_name}'")))
        assert_response(200)
        match_json(department_index_pattern([department]))
      end)
    ensure
      @account.departments.where(:name => (dept_names.map { |name| html_amp_sanitize(name) })).delete_all
    end
  end

  it 'should return specific departments when ids are passed in query param' do
    test_dept1 = create_department
    test_dept2 = create_department
    get(:index, params: controller_params(ids: [test_dept1.id, test_dept2.id].join(','))[:params])
    assert_response(200)
    match_json(department_index_pattern(Account.current.departments.where(id: [test_dept1.id, test_dept2.id])))
  end

  it 'should return empty array when invalid ids values are passed' do
    get(:index, params: controller_params(ids: ',')[:params])
    assert_response(200)
    match_json(department_index_pattern([]))
  end

  it 'allows access to index when custom agent has view_ci privilege' do
    stub_private_api
    view_ci_role = create_role(name: Faker::Name.name, privilege_list: ['view_ci'])
    view_ci_agent = add_test_agent(@account, role: view_ci_role.id)
    create_session(view_ci_agent)
    get(:index, params: controller_params[:params])
    expect(response).to have_http_status(:ok)
  end

  it 'denies access to index when custom agent does not have view_ci privilege' do
    stub_private_api
    non_view_ci_role = create_role(name: Faker::Name.name, privilege_list: ['manage_tickets'])
    non_view_ci_agent = add_test_agent(@account, role: non_view_ci_role.id)
    create_session(non_view_ci_agent)
    get(:index, params: controller_params[:params])
    expect(response).to have_http_status(:forbidden)
  end

  def text_index_with_non_matching_names
      (dept_name = Faker::Lorem.characters(number: 10)
      create_department(:name => dept_name)
      queries = ["name:'#{dept_name[(0..5)]}'", "name:' #{dept_name} '", "name:'#{dept_name}#{dept_name}'", "name:''"]
      queries.each do |query|
        get(:index, controller_params(:query => ("name:'#{query}'")))
        assert_response(200)
        match_json(department_index_pattern([]))
      end)
    ensure
      @account.departments.where(:name => dept_name).delete_all
  end
  it "index query validation" do
    queries = ["name:hei tur noda\u013Ca", "\"name\": \"something\"", "name: 'some name'", "name : some", "name : so'me", "'name': 'dept:nam''e'"]
    queries.each do |query|
      get(:index, controller_params(:query => query))
      assert_response(400)
      match_json([bad_request_error_pattern(:query, :invalid_query_format, :code => :invalid_value)])
    end
  end
  it "show department" do
    department = Itil::Department.first
    get(:show, construct_params(:id => department.id))
    assert_response(200)
    match_json(department_pattern(department))
  end
  it 'show department for msp mode' do
    allow_any_instance_of(Account).to receive(:msp?).and_return(true)
    department = Itil::Department.first
    get(:show, params: construct_params(id: department.id)[:params])
    assert_response(200)
    match_json(department_pattern(department))
  end
  it "handle show request for missing department" do
    max_id = Itil::Department.maximum(:id)
    get(:show, construct_params(:id => (max_id + 1)))
    assert_response(404)
    expect(response.body).to(eq(""))
  end
  it "handle show request for invalid department id" do
    get(:show, construct_params(:id => Faker::Lorem.words(number: 2).join))
    assert_response(404)
    expect(response.body).to(eq(""))
  end
  it "update department with null value for custom fields" do
    create_department_custom_field(:label => "text", :type => :custom_text)
    create_department_custom_field(:label => "phn", :type => :custom_phone_number)
    create_department_custom_field(:label => "para", :type => :custom_paragraph)
    dept = @account.departments.create(:name => Faker::Lorem.words(number: 2).join, :description => Faker::Lorem.sentence(word_count: 3))
    cf = { "text" => "aaa", "phn" => "1231232", "para" => "This is custom paragrah" }
    params_hash = { :custom_fields => cf }
    put(:update, construct_params({ :id => dept.id }, params_hash))
    dept.reload
    cf = { "text" => nil, "phn" => nil, "para" => nil }
    params_hash = { :custom_fields => cf }
    put(:update, construct_params({ :id => dept.id }, params_hash))
    dept.reload
    expect((dept.custom_field["text"] == nil)).to be_truthy
    expect((dept.custom_field["phn"] == nil)).to be_truthy
    expect((dept.custom_field["para"] == nil)).to be_truthy
    assert_response(200)
  end
  it "update department with null value for prime and head user id" do
    user = @account.technicians.where(:active => true).first
    dept = @account.departments.create(:name => Faker::Lorem.words(number: 2).join, :description => Faker::Lorem.sentence(word_count: 3), :department_users_attributes => ({ :head_id => user.id, :prime_user_id => user.id }))
    params_hash = { :head_user_id => nil, :prime_user_id => nil }
    put(:update, construct_params({ :id => dept.id }, params_hash))
    dept.reload
    expect((dept.head_id == nil)).to be_truthy
    expect((dept.prime_user_id == nil)).to be_truthy
    assert_response(200)
  end
  it "update department with no domains" do
    domain1 = "dept-#{SecureRandom.uuid}.example.com"
    domain2 = "dept-#{SecureRandom.uuid}.example.com"
    dept = @account.departments.create!(
      name: Faker::Lorem.words(number: 2).join,
      description: Faker::Lorem.sentence(word_count: 3),
      domain_names: "#{domain1},#{domain2}"
    )
    params_hash = { :domains => ([]) }
    put(:update, construct_params({ :id => dept.id }, params_hash))
    dept.reload
    expect(dept.department_domains.blank?).to(eq(true))
    assert_response(200)
  end
  it "department head details" do
    user = @account.technicians.where(:active => true).first
    dp = @account.departments.create(:name => Faker::Lorem.words(number: 2).join, :description => Faker::Lorem.sentence(word_count: 3), :department_users_attributes => ({ :head_id => user.id }))
    get(:department_head, construct_params(:id => dp.id))
    assert_response(200)
    match_json(department_head(dp))
  end
  it "department head details with invalid dp id" do
    get(:department_head, construct_params(:id => -1))
    assert_response(404)
    expect(response.body).to(eq(""))
  end
  it "department head details with no head id" do
    dp = create_department
    get(:department_head, construct_params(:id => dp.id))
    assert_response(204)
    expect(response.body).to(eq(""))
  end
  it "department head details without view_department privilege" do
    begin
      stub_private_api
      allow(controller).to receive(:esm_allowed?).and_return(false)
      dp = create_department
      get(:department_head, construct_params(:id => dp.id))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
  end
  it "department head details with ember source and helpdesk actions privilege" do
    begin
      (stub_private_api
      set_authorization_nil
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:helpdesk_actions).and_return(true)
      dp = create_department
      get(:department_head, construct_params(:id => dp.id))
      assert_response(204)
      expect(response.body).to(eq("")))
    ensure

      stub_public_api
    end
  end
  it "index api for department with permission in local workspace" do
    begin
      (
      account_admin_role = Role.find_by(:name => "Account Admin")
      primary_workspace = @account.workspaces.primary_workspace
      user = add_test_esm_agent(@account, :workspace_info => ([{ :workspace_id => primary_workspace.display_id, :roles => ([{ :role_id => account_admin_role.id, :scope => 0 }]) }]))
      login_as(user)
      get(:index, controller_params)
      assert_response(200)
      match_json(department_index_pattern(Account.current.departments.all)))
    ensure

    end
  end
  it "view api for department with permission in local workspace" do
    begin
      (
      account_admin_role = Role.find_by(:name => "Account Admin")
      primary_workspace = @account.workspaces.primary_workspace
      user = add_test_esm_agent(@account, :workspace_info => ([{ :workspace_id => primary_workspace.display_id, :roles => ([{ :role_id => account_admin_role.id, :scope => 0 }]) }]))
      login_as(user)
      department = Itil::Department.first
      get(:show, construct_params(:id => department.id))
      match_json(department_pattern(department))
      assert_response(200))
    ensure

    end
  end

  describe 'departments search' do
    let(:page) { 1 }
    let(:per_page) { 30 }
    let(:search_params) { { q: 'Toy', workspace_id: 1, order_by: 'name', order_type: 'asc', page: page, per_page: per_page} }  # Add necessary params
    dep1 = FactoryBot.build(:itil_department, workspace_id: 1, id: 1, name: 'Toys', description: 'This is a toys department', created_at: Time.now.iso8601, updated_at: Time.now.iso8601)
    let(:department_results) { [dep1].paginate(page: 1, per_page: 30) }
    let(:scoper) { instance_double('WorkspaceStrategies::Scoper') }

    context 'when search is successful' do
      it 'returns departments from search, with q' do
        stub_private_api
        allow_any_instance_of(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(department_results)
        get(:es_search, params: controller_params(search_params)[:params])
        expect(response).to be_successful
        match_json(department_index_pattern(department_results, true))
      end
    end

    context 'when search raises an exception' do
      it 'falls back to database' do
        stub_private_api
        allow_any_instance_of(Search::V2::AbstractController).to receive(:search).and_raise(StandardError, 'Elasticsearch error')
        get(:es_search, params: controller_params(search_params)[:params])
        assert_response(200)
      end
    end
  end

  describe 'department export' do
    before do
      stub_private_api
      allow(controller).to receive(:current_user).and_return(get_admin)
    end

    let(:valid_itsm_export_params) do
      { export_fields: { 'name': 'Department Name', 'description': 'Description' },
        custom_fields: {}, data_hash: [{ 'condition': 'workspace_state', 'operator': 'is', 'value': 1, 'type': 'default' }] }
    end
    let(:invalid_itsm_export_params) do
      { export_fields: { 'name': 'Department Name', 'description': 'Description', 'field_xxx': 'xxxx' },
        custom_fields: {}, data_hash: [{ 'condition': 'workspace_state', 'operator': 'is', 'value': 1, 'type': 'default' }] }
    end
    let(:valid_msp_export_params) do
      { export_fields: { 'workspace_id': 'Client ID', 'workspace_name': 'Client Name', 'name': 'Department Name', 'description': 'Description' },
        custom_fields: {}, data_hash: [{ 'condition': 'workspace_state', 'operator': 'is', 'value': 1, 'type': 'default' }] }
    end
    let(:invalid_msp_export_params) do
      { export_fields: { 'workspace_id': 'Client ID', 'workspace_name': 'Client Name', 'name': 'Department Name', 'field_xxx': 'xxxx' },
        custom_fields: {}, data_hash: [{ 'condition': 'workspace_state', 'operator': 'is', 'value': 1, 'type': 'default' }] }
    end

    context '#configure_export' do
      context 'when account mode is ITSM' do
        it 'should return the itsm specific department export fields in response' do
          get(:configure_export, params: controller_params({})[:params])
          assert_response(200)
        end
      end

      context 'when account mode is msp', account_mode: :msp do
        it 'should return the msp specific department export fields in response' do
          get(:configure_export, params: controller_params({})[:params])
          assert_response(200)
        end
      end

      context 'when locale is other than en' do
        let(:agent) { add_test_agent(@account, { language: 'fr' } ) }

        before do
          login_as(agent)
        end

        it 'should return the localized department export fields in response' do
          get(:configure_export, params: controller_params({})[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response['export_fields']).to include(hash_including('label' => 'Nom du département'))
        end
      end
    end

    context '#export' do
      context 'when account mode is ITSM' do
        before do
          stub_private_api
        end

        it 'returns an error for invalid export fields' do
          post :export, params: construct_params({}, invalid_itsm_export_params)[:params]
          expect(response.status).to eq(400)
          json_response = JSON.parse(response.body)
          expect(json_response['errors'].first['message']).to include('Unexpected/invalid field in request')
        end
      end

      context 'when account mode is msp', account_mode: :msp do
        before do
          stub_private_api
        end

        it 'enqueues export job for valid params' do
          @account.departments.create(name: Faker::Lorem.words(number: 2).join, description: Faker::Lorem.sentence(word_count: 3))
          Sidekiq::Testing.inline! do
            post :export, params: construct_params({}, valid_msp_export_params)[:params]
          end
          expect(response).to have_http_status(:accepted)
        end

        it 'uses host from fetch if available' do
          allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('host').and_return('https://fetched-host.com')
          post :export, params: construct_params({}, valid_msp_export_params)[:params]
          expect(response).to have_http_status(:accepted)
        end

        it 'falls back to current_account.host when fetch returns nil and main_portal? is true' do
          allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('host').and_return(nil)
          allow(ExportHelper).to receive(:main_portal?).and_return(true)
          allow(ExportHelper).to receive_message_chain(:current_account, :host).and_return('https://account-host.com')
          post :export, params: construct_params({}, valid_msp_export_params)[:params]
          expect(response).to have_http_status(:accepted)
        end

        it 'falls back to current_portal.portal_url when fetch returns nil and main_portal? is false' do
          allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('host').and_return(nil)
          allow(controller).to receive(:main_portal?).and_return(false)
          allow(controller).to receive_message_chain(:current_portal, :portal_url).and_return('https://portal-url.com')
          post :export, params: construct_params({}, valid_msp_export_params)[:params]
          expect(response).to have_http_status(:accepted)
        end

        it 'returns an error for invalid export fields' do
          post :export, params: construct_params({}, invalid_msp_export_params)[:params]
          expect(response.status).to eq(400)
          json_response = JSON.parse(response.body)
          expect(json_response['errors'].first['message']).to include('Unexpected/invalid field in request')
        end
      end
    end
  end

  describe '#get_department_by_ids' do
    before do
      allow(controller).to receive(:current_user).and_return(get_admin)
      allow(controller).to receive(:render) do
        controller.response_body = controller.instance_variable_get(:@json_response)
      end
    end
    let(:json_response) { JSON.parse(controller.instance_variable_get(:@json_response)) }

    context 'when ids param is blank' do
      it 'returns an empty results array and success true' do
        get :get_department_by_ids, params: { q: [] }

        expect(controller).to have_received(:render).with('/json_response')
        expect(json_response['success']).to eq(true)
        expect(json_response['results']).to eq([])
      end
    end

    context 'when valid ids are provided' do
      let(:ids) { %w[1 2] }
      let(:departments) do
        [{ id: 1, name: 'Finance' }, { id: 2, name: 'HR' }]
      end

      before do
        # Stub the internal call to department_names
        allow(controller).to receive(:department_names).with(ids).and_return(departments)
      end

      it 'returns department list successfully with q parameter as array' do
        get :get_department_by_ids, params: { q: ids }
        expect(controller).to have_received(:render).with('/json_response')
        parsed = JSON.parse(controller.instance_variable_get(:@json_response))
        expect(parsed['success']).to eq(true)
        expect(parsed['results']).to match_array([{ 'id' => 1, 'name' => 'Finance' }, { 'id' => 2, 'name' => 'HR' }])
      end

      it 'returns department list successfully with q parameter as comma-separated string' do
        ids_string = '1,2'
        ids_array = %w[1 2]
        allow(controller).to receive(:department_names).with(ids_array).and_return(departments)
        get :get_department_by_ids, params: { q: ids_string }
        expect(controller).to have_received(:render).with('/json_response')
        parsed = JSON.parse(controller.instance_variable_get(:@json_response))
        expect(parsed['success']).to eq(true)
        expect(parsed['results']).to match_array([{ 'id' => 1, 'name' => 'Finance' }, { 'id' => 2, 'name' => 'HR' }])
      end
    end
  end

  context 'when department_names returns nil' do
    let(:ids) { %w[3 4] }

    before do
      allow(controller).to receive(:current_user).and_return(get_admin)
      allow(controller).to receive(:render) do
        controller.response_body = controller.instance_variable_get(:@json_response)
      end
      allow(controller).to receive(:department_names).with(ids).and_return(nil)
    end

    let(:json_response) { JSON.parse(controller.instance_variable_get(:@json_response)) }

    it 'returns success true and empty results array' do
      get :get_department_by_ids, params: { q: ids }
      expect(controller).to have_received(:render).with('/json_response')
      expect(json_response['success']).to eq(true)
      expect(json_response['results']).to eq([])
    end
  end

  after do
    User.reset_current
    @account.department_domains.destroy_all
    @account.department_form_from_cache.custom_fields.each do |field|
      @account.department_form_from_cache.delete_field(field.id)
      @account.clear_department_form_from_cache
    end
  end
end
