# frozen_string_literal: true
require Rails.root.join('spec/support/group_helper.rb')
require_relative '../../../../app/delegators/ola_delegator'

RSpec.describe SlaPolicyDelegator, v2_controller: true do
  include(SlaPoliciesTestHelper)

  def set_current_account
    @account = create_test_account
    @account.make_current
    activate_authlogic
    login_admin
    @agent.make_current
  end

  before do
    set_current_account
    @agent = add_test_agent(@account)
  end

  it('when condition is empty') do
    sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.words(number: 5).join, description: Faker::Lorem.paragraph, account_id: @account.id,
    conditions: {})
    allow_any_instance_of(Account).to(receive(:companies).and_return(Account.current.departments))
    sla_delegator = SlaPolicyDelegator.new(sla_policy)
    expect(sla_delegator.valid?).to be_falsey
  end

  it('when condition is not empty') do
    cond_data = {all: [{name: 'department_id', operator: 'includes', value: %w[5 2 7], evaluate_on: 'ticket'}, {name: 'ticket_type', operator: 'includes', value: ['Incident', 'Service Request'], field_type: 'custom_operator_list', subcondition_data: {all: [{name: 'requested_parent_catalog_item', parent_name: 'service_request', operator: 'includes', value: %w[33 34], evaluate_on: 'ticket'}]}, evaluate_on: 'ticket'}]}
    sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.words(number: 5).join, description: Faker::Lorem.paragraph, account_id: @account.id,
    conditions: cond_data)
    allow_any_instance_of(Account).to(receive(:companies).and_return(Account.current.departments))
    sla_delegator = SlaPolicyDelegator.new(sla_policy)
    expect(sla_delegator.valid?).to be_truthy
  end

  it('when company is not valid') do
    sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.words(number: 5).join, description: Faker::Lorem.paragraph, account_id: @account.id,
    conditions: { company_id: [Account.current.departments.ids.sort.last + 1] })
    allow_any_instance_of(Account).to(receive(:companies).and_return(Account.current.departments))
    sla_delegator = SlaPolicyDelegator.new(sla_policy)
    expect(sla_delegator.valid?).to be_falsey
  end

  it('when company is valid') do
    sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.words(number: 5).join, description: Faker::Lorem.paragraph, account_id: @account.id,
    conditions: { company_id: [Account.current.departments.first.id] })
    allow_any_instance_of(Account).to(receive(:companies).and_return(Account.current.departments))
    sla_delegator = SlaPolicyDelegator.new(sla_policy)
    expect(sla_delegator.valid?).to be_truthy
  end

  it('when one of the company id is valid') do
    sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.words(number: 5).join, description: Faker::Lorem.paragraph, account_id: @account.id,
    conditions: { company_id: [Account.current.departments.first.id, Account.current.departments.ids.sort.last + 1] })
    allow_any_instance_of(Account).to(receive(:companies).and_return(Account.current.departments))
    sla_delegator = SlaPolicyDelegator.new(sla_policy)
    expect(sla_delegator.valid?).to be_falsey
  end

end
