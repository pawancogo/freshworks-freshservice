RSpec.describe AgentValidation do
  before do
    account = Account.new
    account.contact_form = ContactForm.new
    allow(Account).to(receive(:current).and_return(account))
  end
  it "valid" do
    group_ids = [1, 2, 3]
    roles = [{ :role_id => 1, :assignment_scope => "entire_helpdesk" }, { :role_id => 2, :assignment_scope => "specified_groups", :groups => ([2]) }]
    begin
      (stub_access_control
      agent_item = Agent.new
      agent_item.user = User.new
      agent = AgentValidation.new({ :first_name => Faker::Name.first_name, :phone => Faker::PhoneNumber.phone_number, :mobile => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email, :time_zone => "Central Time (US & Canada)", :language => "hu", :occasional => false, :signature_html => Faker::Lorem.paragraph, "roles" => roles, :group_ids => group_ids, :job_title => Faker::Name.name }, agent_item, false)
      expect(agent.valid?).to(eq(true)))
    ensure

    end
  end
  it "groups with invalid assignment scope" do
    group_ids = [1, 2, 3]
    assignment_scopes = ["entire_helpdesk", "member_groups", "assigned_items"]
    groups = [[1, 2, 3], nil, true, ""]
    assignment_scopes.zip(groups).each do |assignment_scope, group|
      agent_item = Agent.new
      agent_item.user = User.new
      roles = [{ :role_id => 1, :assignment_scope => assignment_scope, :groups => group }]
      agent = AgentValidation.new({ :first_name => Faker::Name.first_name, :phone => Faker::PhoneNumber.phone_number, :mobile => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email, :time_zone => "Central Time (US & Canada)", :language => "hu", :occasional => false, :signature_html => Faker::Lorem.paragraph, "roles" => roles, :group_ids => group_ids, :job_title => Faker::Name.name }, agent_item, false)
      expect(agent.valid?).to be_falsey
      errors = agent.errors.sort.to_h
      error_options = agent.error_options.sort.to_h
      expect(errors).to(eq(:roles => ({ :message => :groups_invalid_for_assignment_scope, :code => :invalid_value, :nested_field => :groups })))
      expect(error_options).to(eq(:email => ({}), :first_name => ({}), :group_ids => ({}), :job_title => ({}), :language => ({}), :mobile => ({}), :occasional => ({}), :phone => ({}), :roles => ({}), :signature_html => ({}), :time_zone => ({}), :vip_user => ({})))
    end
  end
  it "invalid with duplicate roles" do
    group_ids = [1, 2, 3]
    roles_array = [[{ :role_id => 1, :assignment_scope => "entire_helpdesk" }, { :role_id => 2, :assignment_scope => "specified_groups", :groups => ([2]) }, { :role_id => 2, :assignment_scope => "entire_helpdesk" }], [{ :role_id => 23, :assignment_scope => "entire_helpdesk" }, { :role_id => 23, :assignment_scope => "assigned_items" }]]
    roles_array.each do |roles|
      begin
        (stub_access_control
        agent_item = Agent.new
        agent_item.user = User.new
        agent = AgentValidation.new({ :first_name => Faker::Name.first_name, :phone => Faker::PhoneNumber.phone_number, :mobile => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email, :time_zone => "Central Time (US & Canada)", :language => "hu", :occasional => false, :signature_html => Faker::Lorem.paragraph, "roles" => roles, :group_ids => group_ids, :job_title => Faker::Name.name }, agent_item, false)
        expect(agent.valid?).to(eq(false))
        errors = agent.errors.sort.to_h
        error_options = agent.error_options.sort.to_h
        expect(errors).to(eq(:roles => ({ :message => :invalid_roles_combination, :code => :invalid_value, :nested_field => :role_id })))
        expect(error_options).to(eq(:email => ({}), :first_name => ({}), :group_ids => ({}), :job_title => ({}), :language => ({}), :mobile => ({}), :occasional => ({}), :phone => ({}), :roles => ({}), :signature_html => ({}), :time_zone => ({}), :vip_user => ({}))))
      ensure

      end
    end
  end
  it "invalid" do
    agent_item = Agent.new
    agent_item.user = User.new
    agent = AgentValidation.new({ :first_name => nil, :phone => 3534653, :mobile => 6756868, :email => Faker::Name.name, :time_zone => "Cntral Time (US & Canada)", :language => "huty", :occasional => "yes", :signature_html => 123, :role_ids => (["test", "y"]), :group_ids => (["test", "y"]), :job_title => 234 }, agent_item, false)
    expect(agent.valid?).to(eq(false))
    errors = agent.errors.sort.to_h
    error_options = agent.error_options.sort.to_h
    expect(errors).to(eq(:email => :invalid_format, :first_name => :blank, :group_ids => :array_datatype_mismatch, :job_title => :datatype_mismatch, :language => :not_included, :mobile => :datatype_mismatch, :occasional => :datatype_mismatch, :phone => :datatype_mismatch, :role_ids => :array_datatype_mismatch, :signature_html => :datatype_mismatch, :time_zone => :not_included))
    expect(error_options).to(eq(:email => ({ :accepted => :"valid email address" }), :first_name => ({}), :group_ids => ({ :expected_data_type => :"Positive Integer", :code => :datatype_mismatch }), :job_title => ({ :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Integer) }), :language => ({ :list => I18n.available_locales.map(&:to_s).join(",") }), :mobile => ({ :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Integer) }), :occasional => ({ :expected_data_type => "Boolean", :prepend_msg => :input_received, :given_data_type => (String) }), :phone => ({ :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Integer) }), :role_ids => ({ :expected_data_type => :"Positive Integer", :code => :datatype_mismatch }), :signature_html => ({ :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Integer) }), :time_zone => ({ :list => ActiveSupport::TimeZone.all.map(&:name).join(",") }), :vip_user => ({})))
  end
  it "agent with blank mandatory fields" do
    agent_item = Agent.new
    agent_item.user = User.new
    agent = AgentValidation.new({ :first_name => "", :email => "", :time_zone => "", :language => "", :occasional => nil, :role_ids => ([]) }, agent_item, false)
    expect(agent.valid?).to(eq(false))
    errors = agent.errors.sort.to_h
    error_options = agent.error_options.sort.to_h
    expect(errors).to(eq(:email => :blank, :language => :not_included, :first_name => :blank, :occasional => :datatype_mismatch, :role_ids => ({ :message => :blank }), :time_zone => :not_included))
    expect(error_options).to(eq(:email => ({ :expected_data_type => (String) }), :first_name => ({}), :language => ({ :list => I18n.available_locales.map(&:to_s).join(",") }), :occasional => ({ :expected_data_type => "Boolean", :prepend_msg => :input_received, :given_data_type => "Null" }), :role_ids => ({}), :time_zone => ({ :list => ActiveSupport::TimeZone.all.map(&:name).join(",") }), :vip_user => ({})))
  end
  it "agent with length valid" do
    agent_item = Agent.new
    agent_item.user = User.new
    agent = AgentValidation.new({ :first_name => Faker::Lorem.characters(number: 300), :job_title => Faker::Lorem.characters(number: 300), :mobile => Faker::Lorem.characters(number: 300), :email => ("#{Faker::Lorem.characters(number: 23)}@#{Faker::Lorem.characters(number: 300)}.com"), :phone => Faker::Lorem.characters(number: 300) }, agent_item, false)
    expect(agent.valid?).to(eq(false))
    errors = agent.errors.sort.to_h
    error_options = agent.error_options.sort.to_h
    expect(errors).to(eq(:email => :too_long, :first_name => :too_long, :job_title => :too_long, :mobile => :too_long, :phone => :too_long, :roles => ({ :message => :blank, :code => :missing_field }), :time_zone => :not_included))
    expect(error_options).to(eq(:email => ({ :max_count => 255, :current_count => 328, :element_type => :characters, :min_count => 0 }), :first_name => ({ :min_count => 0, :max_count => 255, :current_count => 300, :element_type => :characters }), :job_title => ({ :min_count => 0, :max_count => 255, :current_count => 300, :element_type => :characters }), :language => ({}), :mobile => ({ :min_count => 0, :max_count => 255, :current_count => 300, :element_type => :characters }), :phone => ({ :min_count => 0, :max_count => 255, :current_count => 300, :element_type => :characters }), :time_zone => ({ :list => ActiveSupport::TimeZone.all.map(&:name).join(",") }), :vip_user => ({})))
  end
  it "agent needs roles with access control" do
    agent_item = Agent.new
    agent_item.user = User.new
    agent = AgentValidation.new({ :first_name => Faker::Name.name, :phone => Faker::PhoneNumber.phone_number, :mobile => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email, :time_zone => "Central Time (US & Canada)", :language => "hu", :occasional => false, :signature_html => Faker::Lorem.paragraph, :group_ids => ([1, 2, 3]), :job_title => Faker::Name.name }, agent_item, false)
    expect(agent.valid?).to(eq(false))
    errors = agent.errors.sort.to_h
    error_options = agent.error_options.sort.to_h
    expect(errors).to(eq(:roles => ({ :message => :blank, :code => :missing_field })))
    expect(error_options).to(eq(:email => ({}), :first_name => ({}), :group_ids => ({}), :job_title => ({}), :language => ({}), :mobile => ({}), :occasional => ({}), :phone => ({}), :signature_html => ({}), :time_zone => ({}), :vip_user => ({})))
  end
  it "agent invalid roles role id" do
    ["3", -10, "xys", true, false, nil].each do |role_id|
      group_ids = [1, 2, 3]
      roles = [{ :role_id => role_id, :assignment_scope => "entire_helpdesk" }, { :role_id => 2, :assignment_scope => "specified_groups", :groups => group_ids }]
      agent_item = Agent.new
      agent_item.user = User.new
      begin
        (stub_access_control
        agent = AgentValidation.new({ :first_name => Faker::Name.name, :phone => Faker::PhoneNumber.phone_number, :mobile => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email, :time_zone => "Central Time (US & Canada)", :language => "hu", :occasional => false, :signature_html => Faker::Lorem.paragraph, "roles" => roles, :group_ids => group_ids, :job_title => Faker::Name.name }, agent_item, false)
        expect(agent.valid?).to(eq(false))
        errors = agent.errors.sort.to_h
        error_options = agent.error_options.sort.to_h
        expect(errors).to(eq(:roles => ({ :message => :datatype_mismatch, :nested_field => :role_id, :expected_data_type => "Positive Integer", :code => :datatype_mismatch })))
        expect(error_options).to(eq(:email => ({}), :first_name => ({}), :group_ids => ({}), :job_title => ({}), :language => ({}), :mobile => ({}), :occasional => ({}), :phone => ({}), :roles => ({}), :signature_html => ({}), :time_zone => ({}), :vip_user => ({}))))
      ensure

      end
    end
  end
  it "agent invalid roles group id" do
    ["3", -10, "xys", true, false].each do |group_id|
      group_ids = [1, 2, 3]
      roles = [{ :role_id => 4, :assignment_scope => "entire_helpdesk" }, { :role_id => 2, :assignment_scope => "specified_groups", :groups => Array.wrap(group_id) }]
      begin
        (stub_access_control
        agent_item = Agent.new
        agent_item.user = User.new
        agent = AgentValidation.new({ :first_name => Faker::Name.name, :phone => Faker::PhoneNumber.phone_number, :mobile => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email, :time_zone => "Central Time (US & Canada)", :language => "hu", :occasional => false, :signature_html => Faker::Lorem.paragraph, "roles" => roles, :group_ids => group_ids, :job_title => Faker::Name.name }, agent_item, false)
        expect(agent.valid?).to(eq(false))
        errors = agent.errors.sort.to_h
        error_options = agent.error_options.sort.to_h
        expect(errors).to(eq(:roles => ({ :message => :datatype_mismatch, :nested_field => :groups, :expected_data_type => "Positive Integer", :code => :datatype_mismatch })))
        expect(error_options).to(eq(:email => ({}), :first_name => ({}), :group_ids => ({}), :job_title => ({}), :language => ({}), :mobile => ({}), :occasional => ({}), :phone => ({}), :roles => ({}), :signature_html => ({}), :time_zone => ({}), :vip_user => ({}))))
      ensure

      end
    end
  end
  it "agent invalid scope" do
    ["entire_hepldesk", " entire_helpdesk "].each do |scope|
      group_ids = [1, 2, 3]
      roles = [{ :role_id => 4, :assignment_scope => scope }]
      agent_item = Agent.new
      agent_item.user = User.new
      agent = AgentValidation.new({ :first_name => Faker::Name.name, :phone => Faker::PhoneNumber.phone_number, :mobile => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email, :time_zone => "Central Time (US & Canada)", :language => "hu", :occasional => false, :signature_html => Faker::Lorem.paragraph, "roles" => roles, :group_ids => group_ids, :job_title => Faker::Name.name }, agent_item, false)
      expect(agent.valid?).to be_falsey
      errors = agent.errors.sort.to_h
      error_options = agent.error_options.sort.to_h
      expect(errors).to(eq(:roles => ({ :message => :not_included, :list => ("#{User::SCOPE_MAPPING_BY_TOKEN.keys.join(", ")}"), :nested_field => :assignment_scope })))
      expect(error_options).to(eq(:email => ({}), :first_name => ({}), :group_ids => ({}), :job_title => ({}), :language => ({}), :mobile => ({}), :occasional => ({}), :phone => ({}), :roles => ({}), :signature_html => ({}), :time_zone => ({}), :vip_user => ({})))
    end
  end
  it "agent invalid roles" do
    group_ids = Group.all.pluck(:id).shuffle.take(4)
    roles = [{ :assignment_scope => "entire_helpdesk" }, { :role_id => -2, :assignment_scope => "specifed_groups", :groups => group_ids.take(2) }]
    begin
      (stub_access_control
      agent_item = Agent.new
      agent_item.user = User.new
      agent = AgentValidation.new({ :first_name => Faker::Name.first_name, :phone => Faker::PhoneNumber.phone_number, :mobile => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email, :time_zone => "Central Time (US & Canada)", :language => "hu", :occasional => false, :signature_html => Faker::Lorem.paragraph, "roles" => roles, :group_ids => group_ids, :job_title => Faker::Name.name }, agent_item, false)
      expect(agent.valid?).to(eq(false))
      errors = agent.errors.to_hash.reject { |key, value| value.blank? }
      error_options = agent.error_options.sort.to_h
      expect(errors).to(eq(:roles => ([{ :message => :missing_field, :nested_field => :role_id, :code => :missing_field }, { :message => :datatype_mismatch, :nested_field => :role_id, :expected_data_type => "Positive Integer", :code => :datatype_mismatch }, { :message => :not_included, :list => ("#{User::SCOPE_MAPPING_BY_TOKEN.keys.join(", ")}"), :nested_field => :assignment_scope }])))
      expect(error_options).to(eq(:email => ({}), :first_name => ({}), :group_ids => ({}), :job_title => ({}), :language => ({}), :mobile => ({}), :occasional => ({}), :phone => ({}), :roles => ({}), :signature_html => ({}), :time_zone => ({}), :vip_user => ({}))))
    ensure
      
    end
  end
  it "agent invalid datatype roles" do
    group_ids = Group.all.pluck(:id).shuffle.take(4)
    roles = [[], { :role_id => 2, :assignment_scope => "specified_groups", :groups => ({}) }]
    begin
      (stub_access_control
      agent_item = Agent.new
      agent_item.user = User.new
      agent = AgentValidation.new({ :first_name => Faker::Name.first_name, :phone => Faker::PhoneNumber.phone_number, :mobile => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email, :time_zone => "Central Time (US & Canada)", :language => "hu", :occasional => false, :signature_html => Faker::Lorem.paragraph, "roles" => roles, :group_ids => group_ids, :job_title => Faker::Name.name }, agent_item, false)
      expect(agent.valid?).to(eq(false))
      errors = agent.errors.to_hash.reject { |key, value| value.blank? }
      error_options = agent.error_options.sort.to_h
      expect(errors).to(eq(:roles => ([{ :message => :datatype_mismatch, :code => :datatype_mismatch, :expected_data_type => "Hash" }, { :message => :datatype_mismatch, :expected_data_type => "Array", :nested_field => :groups, :code => :datatype_mismatch }])))
      expect(error_options).to(eq(:email => ({}), :first_name => ({}), :group_ids => ({}), :job_title => ({}), :language => ({}), :mobile => ({}), :occasional => ({}), :phone => ({}), :roles => ({}), :signature_html => ({}), :time_zone => ({}), :vip_user => ({}))))
    ensure

    end
  end
  it "roles without advanced access control" do
    roles = [{ :role_id => 12, :assignment_scope => "entire_helpdesk" }, { :role_id => 23, :assignment_scope => "specified_groups", :groups => ([1, 2]) }]
    group_ids = [1, 2, 3]
    agent_item = Agent.new
    agent_item.user = User.new
    agent = AgentValidation.new({ :first_name => Faker::Name.first_name, :phone => Faker::PhoneNumber.phone_number, :mobile => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email, :time_zone => "Central Time (US & Canada)", :language => "hu", :occasional => false, :signature_html => Faker::Lorem.paragraph, "roles" => roles, :group_ids => group_ids, :job_title => Faker::Name.name }, agent_item, false)
    expect(agent.valid?).to be_falsey
    errors = agent.errors.sort.to_h
    error_options = agent.error_options.sort.to_h
    expect(errors).to(eq(:roles => ({ :message => :require_feature_for_attribute, :code => :inaccessible_field, :attribute => :roles, :nested_field => :assignment_scope, :feature => :advanced_access_control })))
    expect(error_options).to(eq(:email => ({}), :first_name => ({}), :group_ids => ({}), :job_title => ({}), :language => ({}), :mobile => ({}), :occasional => ({}), :phone => ({}), :roles => ({}), :signature_html => ({}), :time_zone => ({}), :vip_user => ({})))
  end
  it "roles with multiple hash errors" do
    roles = [{ :role_id => 1, :assignment_scope => "entire_helpdesk", :groups => ([]) }, { :role_id => 1, :assignment_scope => "member_groups", :groups => ([]) }]
    group_ids = [1, 2, 3]
    agent_item = Agent.new
    agent_item.user = User.new
    agent = AgentValidation.new({ :scoreboard_level_id => 1, :first_name => Faker::Name.first_name, :phone => Faker::PhoneNumber.phone_number, :mobile => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email, :time_zone => "Central Time (US & Canada)", :language => "hu", :occasional => false, :signature_html => Faker::Lorem.paragraph, "roles" => roles, :group_ids => group_ids, :job_title => Faker::Name.name }, agent_item, false)
    stub_access_control
    expect(agent.valid?).to(eq(false))

    errors = agent.errors.to_hash.reject { |key, value| value.blank? }
    error_options = agent.error_options.sort.to_h
    expect(errors).to(eq(:roles => ([{ :message => :groups_invalid_for_assignment_scope, :code => :invalid_value, :nested_field => :groups }, { :message => :invalid_roles_combination, :code => :invalid_value, :nested_field => :role_id }])))
    expect(error_options).to(eq(:email => ({}), :first_name => ({}), :group_ids => ({}), :job_title => ({}), :language => ({}), :mobile => ({}), :occasional => ({}), :phone => ({}), :roles => ({}), :signature_html => ({}), :time_zone => ({}), :vip_user => ({})))
  end
  it "roles with single and hash error" do
    roles = [{ :role_id => 1, :assignment_scope => "entire_helpdesk", :groups => ([]) }, { :role_id => 1, :assignment_scope => "member_groups", :groups => ([]) }]
    group_ids = [1, 2, 3]
    agent_item = Agent.new
    agent_item.user = User.new
    agent = AgentValidation.new({ :scoreboard_level_id => 1, :first_name => Faker::Name.first_name, :phone => Faker::PhoneNumber.phone_number, :mobile => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email, :time_zone => "Central Time (US & Canada)", :language => "hu", :occasional => false, :signature_html => Faker::Lorem.paragraph, :role_ids => ([]), "roles" => roles, :group_ids => group_ids, :job_title => Faker::Name.name }, agent_item, false)
    stub_access_control
    allow(agent).to(receive(:should_check_limit?).and_return(true))
    allow(ApiUserHelper).to(receive(:agent_limit_reached?).and_return([true, 100]))
    expect(agent.valid?).to(eq(false))



    errors = agent.errors.to_hash.reject { |key, value| value.blank? }.sort.to_h
    error_options = agent.error_options.sort.to_h
    expect(errors).to(eq(:occasional => ([:max_agents_reached]), :role_ids => ([{ :message => :blank }]), :roles => ([{ :message => :groups_invalid_for_assignment_scope, :code => :invalid_value, :nested_field => :groups }, { :message => :invalid_roles_combination, :code => :invalid_value, :nested_field => :role_id }])))
    expect(error_options).to(eq(:email => ({}), :first_name => ({}), :group_ids => ({}), :job_title => ({}), :language => ({}), :mobile => ({}), :occasional => ({ :max_count => 100, :code => :incompatible_value }), :phone => ({}), :role_ids => ({}), :roles => ({}), :signature_html => ({}), :time_zone => ({}), :vip_user => ({})))
  end
  it "roles with empty roles array" do
    roles = [{ :role_id => 1, :assignment_scope => "specified_groups", :groups => ([]) }]
    agent_item = Agent.new
    agent_item.user = User.new
    agent = AgentValidation.new({ :scoreboard_level_id => 1, :first_name => Faker::Name.first_name, :phone => Faker::PhoneNumber.phone_number, :mobile => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email, :time_zone => "Central Time (US & Canada)", :language => "hu", :occasional => false, :signature_html => Faker::Lorem.paragraph, "roles" => roles, :job_title => Faker::Name.name }, agent_item, false)
    stub_access_control
    expect(agent.valid?).to(eq(false))

    errors = agent.errors.sort.to_h
    error_options = agent.error_options.sort.to_h
    expect(errors).to(eq(:roles => ({ :message => :blank, :nested_field => :groups })))
    expect(error_options).to(eq(:email => ({}), :first_name => ({}), :job_title => ({}), :language => ({}), :mobile => ({}), :occasional => ({}), :phone => ({}), :roles => ({}), :signature_html => ({}), :time_zone => ({}), :vip_user => ({})))
  end
  it "roles should show unique errors" do
    roles = [{ :role_id => 0, :assignment_scope => "entire_helpdesk" }, { :assignment_scope => "assigned_items" }, { :assignment_scope => "specified_groups" }, { :role_id => 2, :assignment_scope => "specified_groups" }]
    group_ids = [1, 2, 3]
    agent_item = Agent.new
    agent_item.user = User.new
    agent = AgentValidation.new({ :scoreboard_level_id => 1, :first_name => Faker::Name.first_name, :phone => Faker::PhoneNumber.phone_number, :mobile => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email, :time_zone => "Central Time (US & Canada)", :language => "hu", :occasional => false, :signature_html => Faker::Lorem.paragraph, "roles" => roles, :group_ids => group_ids, :job_title => Faker::Name.name }, agent_item, false)
    stub_access_control
    expect(agent.valid?).to(eq(false))

    errors = agent.errors.to_hash.reject { |key, value| value.blank? }
    error_options = agent.error_options.sort.to_h
    expect(errors).to(eq(:roles => ([{ :message => :datatype_mismatch, :nested_field => :role_id, :expected_data_type => "Positive Integer", :code => :datatype_mismatch }, { :message => :missing_field, :nested_field => :role_id, :code => :missing_field }, { :message => :groups_mandatory_for_assignment_scope, :code => :missing_field, :nested_field => :groups }])))
    expect(error_options).to(eq(:email => ({}), :first_name => ({}), :group_ids => ({}), :job_title => ({}), :language => ({}), :mobile => ({}), :occasional => ({}), :phone => ({}), :roles => ({}), :signature_html => ({}), :time_zone => ({}), :vip_user => ({})))
  end
end
