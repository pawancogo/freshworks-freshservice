require Rails.root.join("spec/support/group_helper.rb")
require_relative '../../../../app/delegators/ola_delegator'

RSpec.describe OlaDelegator, v2_controller: true do
  include(GroupHelper)
  include(DepartmentsTestHelper)
  include(OlaPoliciesTestHelper)

  def set_current_account
    @account = create_test_account
    @account.make_current
    activate_authlogic
    login_admin
    @agent.make_current
  end

  before do
    set_current_account
    Account.current.ola_policies.destroy_all
    @agents = (@agents or create_test_agents(10))
    @groups = (@groups or create_test_groups(10))
    agent_ids = @agents.map(&:id)
    group_ids = @groups.map(&:id)
    with_options = { :escalation => ({ :resolution => ({ 1 => ({ :time => 3600, :agents_id => agent_ids }), 2 => ({ :time => 6600, :agents_id => ([-1, 0, -2, -3]), :ag_list => group_ids }), 3 => ({ :time => 9600, :agents_id => ([-1]) }) }) }) }
    @ola_policy = create_ola_policy(with_options)
  end
  it("invalid agents should be cleared from request params") do
    invalid_agent_id = get_invalid_agent_id
    escalation_params_with_invalid_agent_id = get_escalation_params_with_invalid_agent_id(invalid_agent_id)
    delegator_params = { :escalation => escalation_params_with_invalid_agent_id }
    ola_delegator = OlaDelegator.new(delegator_params, nil, :create)
    ola_delegator.sanitize_escalations_params_for_invalid_agent_and_group_data
    expect(escalation_params_with_invalid_agent_id[:resolution][1][:agents_id].include?(invalid_agent_id)).to be_falsey
  end
  it("invalid groups should be cleared from request params") do
    invalid_group_id = get_invalid_group_id
    escalation_params_with_invalid_group_id = get_escalation_params_with_invalid_group_id(invalid_group_id)
    delegator_params = { :escalation => escalation_params_with_invalid_group_id }
    ola_delegator = OlaDelegator.new(delegator_params, nil, :create)
    ola_delegator.sanitize_escalations_params_for_invalid_agent_and_group_data
    expect(escalation_params_with_invalid_group_id[:resolution][1][:ag_list].include?(invalid_group_id)).to be_falsey
  end
  it("invalid agents should be cleared from request params and object") do
    invalid_agent_id = get_invalid_agent_id
    escalation_params_with_invalid_agent_id = get_escalation_params_with_invalid_agent_id(invalid_agent_id)
    delegator_params = { :escalation => escalation_params_with_invalid_agent_id }
    deleted_agent_id = delete_last_agent_and_return_id
    ola_delegator = OlaDelegator.new(delegator_params, @ola_policy, :update)
    ola_delegator.sanitize_escalations_params_for_invalid_agent_and_group_data
    expect(escalation_params_with_invalid_agent_id[:resolution][1][:agents_id].include?(invalid_agent_id)).to be_falsey
    expect(@ola_policy.escalations[:resolution][1][:agents_id].include?(deleted_agent_id)).to be_falsey
    (-3..0).each do |generic_agent_id|
      expect(@ola_policy.escalations[:resolution][2][:agents_id].include?(generic_agent_id)).to(eq(true))
    end
  end
  it("invalid groups should be cleared from request params and object") do
    invalid_group_id = get_invalid_group_id
    escalation_params_with_invalid_group_id = get_escalation_params_with_invalid_group_id(invalid_group_id)
    delegator_params = { :escalation => escalation_params_with_invalid_group_id }
    deleted_group_id = delete_last_group_and_return_id
    ola_delegator = OlaDelegator.new(delegator_params, @ola_policy, :update)
    ola_delegator.sanitize_escalations_params_for_invalid_agent_and_group_data
    expect(escalation_params_with_invalid_group_id[:resolution][1][:ag_list].include?(invalid_group_id)).to be_falsey
    expect(@ola_policy.escalations[:resolution][2][:ag_list].include?(deleted_group_id)).to be_falsey
  end
  it("active parms false should be accepted for rule based ola policy in create") do
    delegator_params = { :active => false }
    ola_delegator = OlaDelegator.new(delegator_params, Helpdesk::OlaPolicy.new(:active => false), :create)
    expect(ola_delegator.valid?).to(eq(true))
  end
  it("name unqiness invalid") do
    delegator_params = { :name => Faker::Lorem.characters(number: 30) }
    create_ola_policy(:name => delegator_params[:name])
    ola_policy = create_ola_policy(name: Faker::Lorem.characters(number: 30), validate: true)
    ola_delegator = OlaDelegator.new(delegator_params, ola_policy, :create)
    result = ola_delegator.valid?
    expect(false).to(eq(result))
  end
  it("name unqiness valid") do
    delegator_params = { :name => Faker::Lorem.characters(number: 30) }
    ola_policy = create_ola_policy(:name => Faker::Lorem.characters(number: 30))
    create_ola_policy(:name => Faker::Lorem.characters(number: 30))
    ola_delegator = OlaDelegator.new(delegator_params, ola_policy, :create)
    result = ola_delegator.valid?
    expect(true).to(eq(result))
  end
  it("positive name unqiness") do
    delegator_params = { :name => " " }
    ola_policy = create_ola_policy(:name => Faker::Lorem.characters(number: 30))
    create_ola_policy(:name => Faker::Lorem.characters(number: 30))
    ola_delegator = OlaDelegator.new(delegator_params, ola_policy, :create)
    result = ola_delegator.valid?
    expect(true).to(eq(result))
  end
  it("name unqiness not present") do
    delegator_params = { :escalation => nil }
    ola_policy = create_ola_policy(:name => Faker::Lorem.characters(number: 30))
    ola_delegator = OlaDelegator.new(delegator_params, ola_policy, :create)
    result = ola_delegator.valid?
    expect(true).to(eq(result))
  end

  it("active parms true should be accepted for rule based ola policy in create") do
    delegator_params = { :active => true }
    ola_delegator = OlaDelegator.new(delegator_params, Helpdesk::OlaPolicy.new(active: true), :create)
    expect(ola_delegator.valid?).to(eq(true))
  end
  it("active parms false should be accepted for rule based ola policy in update") do
    delegator_params = { :active => false }
    ola_delegator = OlaDelegator.new(delegator_params, @ola_policy, :update)
    expect(ola_delegator.valid?).to(eq(true))
  end
  it("active parms true should be accepted for rule based ola policy in update") do
    delegator_params = { :active => true }
    ola_delegator = OlaDelegator.new(delegator_params, @ola_policy, :update)
    expect(ola_delegator.valid?).to(eq(true))
  end
  it("active parms true should be accepted for default ola policy in update") do
    default_ola_policy = create_ola_policy(:is_default => true, :active => false)
    expect(default_ola_policy.active).to be_falsey
    delegator_params = { :active => true }
    ola_delegator = OlaDelegator.new(delegator_params, default_ola_policy, :update)
    expect(ola_delegator.valid?).to(eq(true))
  end
  it("default ola activate should work when rule based ola are absent") do
    Account.current.reload.ola_policies.destroy_all
    default_ola_policy = create_ola_policy(:is_default => true, :active => true)
    expect(default_ola_policy.active).to(be_truthy)
    delegator_params = { :active => false }
    expect(OlaDelegator.new(delegator_params, default_ola_policy, :update).valid?).to(eq(true))
  end
  it("default ola activate should work when rule based ola are inactive") do
    Account.current.reload.ola_policies.active.destroy_all
    (1..5).each { create_ola_policy(:active => false) }
    default_ola_policy = create_ola_policy(:is_default => true, :active => true)
    expect(default_ola_policy.active).to(be_truthy)
    delegator_params = { :active => false }
    expect(OlaDelegator.new(delegator_params, default_ola_policy, :update).valid?).to(eq(true))
  end
  it("default ola activate should not work when rule based ola are active") do
    default_ola_policy = create_ola_policy(:is_default => true, :active => true)
    expect(default_ola_policy.active).to(be_truthy)
    delegator_params = { :active => false }
    expect(OlaDelegator.new(delegator_params, default_ola_policy, :update).valid?).to be_falsey
  end
  private
  def create_test_agents(number_of_agent_to_be_created)
    agents = []
    (0...number_of_agent_to_be_created).each do
      (agents << add_agent_to_account(Account.current, :role => Role.find_by(:name => "Account Admin").id, :active => true))
    end
    agents
  end
  def create_test_groups(number_of_groups_to_be_created)
    groups = []
    (0...number_of_groups_to_be_created).each do
      (groups << create_group(Account.current))
    end
    groups
  end
  def get_invalid_agent_id
    agent_ids = Account.current.users.technicians.visible.map(&:id)
    agent_ids.sort!
    ((agent_ids.last or 0) + 1000)
  end
  def get_invalid_group_id
    db_group_ids = Account.current.groups_from_cache.collect { |group| group.id }
    db_group_ids.sort!
    ((db_group_ids.last or 0) + 1000)
  end
  def get_escalation_params_with_invalid_agent_id(invalid_agent_id)
    ActionController::Parameters.new(:resolution => ({ 1 => ({ :level => 1, :agents_id => ([invalid_agent_id, @agents.first.id]), :escalation_time => 5000 }) }))
  end
  def get_escalation_params_with_invalid_group_id(invalid_group_id)
    ActionController::Parameters.new(:resolution => ({ 1 => ({ :level => 1, :ag_list => ([invalid_group_id, @groups.first.id]), :escalation_time => 5000 }) }))
  end
  def delete_last_agent_and_return_id
    last_agent = @agents.pop
    last_agent.user.deactivate_agent!
    last_agent.id
  end
  def delete_last_group_and_return_id
    last_group = @groups.pop
    last_group_id = last_group.id
    last_group.destroy
    Account.current.instance_variable_set("@groups_from_cache", nil)
    last_group_id
  end
end
