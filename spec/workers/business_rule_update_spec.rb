# frozen_string_literal: true
require 'spec_helper'

describe BusinessRuleUpdate do
  include TicketHelper

  setup :activate_authlogic
  it { is_expected.to be_retryable 3 }
  it { is_expected.to be_processed_in :scripts }

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @br = create_app_biz_rule
    @ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
  end

  before(:each) do
    log_in(@agent)
  end

  describe 'BusinessRuleUpdate' do
    it 'should enqueue a job' do
        BusinessRuleUpdate.clear
        expect(BusinessRuleUpdate.jobs.size).to be_eql(0)
        SidekiqWorker.enqueue(BusinessRuleUpdate, {mod: 'Helpdesk::Ticket', id: @ticket.id, events: [:update_status]})
        expect(BusinessRuleUpdate.jobs.size).to be_eql(1)
        BusinessRuleUpdate.clear
        expect(BusinessRuleUpdate.jobs.size).to be_eql(0)
      end
    it 'should update' do
      BusinessRuleUpdate.clear
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(BusinessRuleUpdate, {mod: 'Helpdesk::Ticket', id: @ticket.id, events: [:update_status]}) }
      expect(@ticket.reload.status).to be_eql(::Ticket::TicketField::TicketStatus::OPEN)
      BusinessRuleUpdate.clear
    end
  end

  def create_app_biz_rule
    slack_update = @account.account_va_rules.build(name: 'slack_update', description: 'This rule posts data to slack on ticket update',
      match_type: 'all', filter_data: [{ name: 'any', operator: 'is', value: 'any', action_performed:
        {entity: 'Helpdesk::Ticket', action: :update_status}}],
        action_data: [{name: 'Integrations::Slack::SlackUtil', value: 'post_to_slack_on_ticket_update', action: 'status_update'}],
        rule_type: Va::Config::INSTALLED_APP_BUSINESS_RULE, active: 1)
    slack_update.save
    slack_update
  end
end
