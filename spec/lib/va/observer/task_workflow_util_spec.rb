# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Va::Observer::TaskWorkflowUtil do
  include TicketHelper

  setup :activate_authlogic

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @ticket = create_ticket
  end

  before(:each) do
    login_admin
  end

  it 'fetches doer' do
    # manual user
    @test_object = Object.new.extend(Va::Observer::TaskWorkflowUtil)
    result = @test_object.doer_id
    current_user_id = User.current.id
    expect(result).to be(current_user_id)

    # system user without feature
    Thread.current[:observer_doer_id] = current_user_id
    allow(User).to receive(:current).and_return(nil)
    allow(@test_object).to receive(:taskable_id).and_return(rand(1..10))
    allow(@test_object).to receive(:taskable).and_return(@ticket)
    Thread.current[:observer_type] = RuleEngine::Performer::SYSTEM_PERFORMER_LIST[:event_workflows]
    Current.wf_process_id = SecureRandom.uuid
    result = @test_object.doer_id
    expect(result).to be(nil)

    # system user with feature
    @account.features.system_trigger_workflow.create
    result = @test_object.doer_id
    expect(result).to be(Account.current.system_user_from_cache.id)

    allow_any_instance_of(Helpdesk::Ticket).to receive(:major_ticket).and_return(@ticket)
    Thread.current[:"va_action_#{@ticket.id}_#{@account.id}"] = true
    result = @test_object.doer_id
    expect(result).to be(current_user_id)
  ensure
    @account.features.system_trigger_workflow.destroy
  end

end
