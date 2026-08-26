# frozen_string_literal: true
require 'spec_helper'
require 'sidekiq/testing'

RSpec.describe MspDashboardController do
  include TicketHelper
  setup :activate_authlogic

  before_all do
    @agent.make_current
  end

  before(:each) do
    login_admin
    @agent.make_current
  end

  def create_org_account(account)
    organisation = Organisation.create(name: Faker::Lorem.word, msp_org: true, org_uid: Faker::Lorem.characters(number: 15) )
    OrgAccount.create(account_id: account.id, org_id: organisation.id)
  end

  it 'should redirect to custom dashboard page when Multi account msp feature not available' do
    get :index
    response.should be_redirect
    response.body =~ %r{#{@account.full_domain}\/helpdesk\/dashboard}
  end

  it 'should hit index action' do
    @account.make_current
    @account.reload.add_feature(:multi_account_msp)
    create_org_account(@account)
    get :index
    response.body =~ /msp_dashboard/
  ensure
    @account.reload.remove_feature(:multi_account_msp)
  end

  it 'should fetch all accounts from msp organisation' do
    @account.reload.add_feature(:multi_account_msp)
    create_org_account(@account)
    get :accounts
    res = JSON.parse(response.body)[0]
    expect(res['full_domain']).to eql @account.full_domain
    expect(res['name']).to eql @account.name
    expect(res['url']).to eql helpdesk_formatted_dashboard_url(host: @account.host)
  ensure
    @account.reload.remove_feature(:multi_account_msp)
  end

  it 'should fetch accounts summary for MSP dashboard' do
    @account.make_current
    @account.reload.add_feature(:multi_account_msp)
    create_org_account(@account)
    get :summary, params: { domain: @account.full_domain }
    res = JSON.parse(response.body)
    expect(res['tickets']).to_not be_nil
  ensure
    @account.reload.remove_feature(:multi_account_msp)
  end

  it 'assert MSP dashboard breached first response sla count and fr_overdue tickets page count' do
    @account.make_current
    @account.reload.add_feature(:multi_account_msp)
    create_org_account(@account)
    date_string = Time.zone.now.to_s
    Sidekiq::Testing.inline! do
      # resolution: false — no resolution note (avoids setting first_response_time at creation).
      @test_ticket = create_ticket({ subject: date_string, status: 2, account_id: @account.id, resolution: false })
    end
    @test_ticket.reload
    # frDueBy must be >= created_at (frDueBy_validation). Backdate created_at so frDueBy can be in the past
    # for :fr_overdue; assigning frDueBy via save() alone fails validation and never persists.
    @test_ticket.update_columns(created_at: 2.hours.ago, updated_at: 2.hours.ago)
    @test_ticket.update_columns(frDueBy: 1.hour.ago, due_by: 1.day.from_now)
    @test_ticket.ticket_states.reload.update_columns(first_response_time: nil, resolved_at: nil)
    expect(@account.tickets.find_by(subject: date_string)).to_not be_nil
    # Expected count must match MspDashboardController#filter_count; compute before get :summary
    # (summary resets Account.current, which .permissible needs).
    usr = @account.technicians.where(email: @agent.email).first || @agent
    @account.make_current
    tickets_count = ::Ticket::TicketsFilter.filter_records(
      :fr_overdue,
      usr,
      @account.tickets.permissible(usr)
    ).unresolved.count
    get :summary, params: { domain: @account.full_domain }
    dashboard_fr_overdue_res = JSON.parse(response.body)['tickets']
    expect(tickets_count).to be > 0
    expect(dashboard_fr_overdue_res['breached_first_response_sla']['count']).to eql tickets_count
  ensure
    @account.reload.remove_feature(:multi_account_msp)
  end

end
