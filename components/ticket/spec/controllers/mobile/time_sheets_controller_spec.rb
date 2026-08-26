require_relative '../../spec_helper'

describe Helpdesk::TimeSheetsController do
  include TicketHelper
  include MobileHelper
  include GroupHelper

  before do
    @account.reload
    api_login
    @test_ticket = create_ticket({ status: 2 }, create_group(@account, {name: 'Tickets'}))
  end

  it 'should create a timesheet' do
    user = add_test_agent(@account)
    post :create, format: :json, params: {
      'time_entry' => {
        'executed_at' => DateTime.now.strftime('%d %b, %Y'),
        'workable_id' => @test_ticket.id,
        'billable'    => '1',
        'note'        => 'Mobile',
        'user_id'     => user.id,
        'hhmm'        => '11:12'
      },
      'ticket_id' => @test_ticket.display_id
    }
    json_response.should include('success')
    json_response['success'].should be true
  end

  it 'should get timesheets for a ticket' do
    user = add_test_agent(@account)
    post :create, format: :json, params: {
      'time_entry' => {
        'executed_at' => DateTime.now.strftime('%d %b, %Y'),
        'workable_id' => @test_ticket.id,
        'billable'    => '1',
        'note'        => 'Mobile',
        'user_id'     => user.id,
        'hhmm'        => '11:12'
      },
      'ticket_id' => @test_ticket.display_id
    }
    json_response.should include('success')

    get :index, format: :json, params: {'ticket_id' => @test_ticket.display_id }
    json_response['item']['time_entry'].should include('billable', 'executed_at', 'id', 'note', 'start_time', 'timer_running', 'timespent', 'user')
  end

  it 'should delete a timesheet entry for a ticket' do
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            workable_id: @test_ticket.id,
                                            account_id: @account.id,
                                            billable: 1,
                                            note: 'Note for edit')
    time_sheet.save
    delete :destroy, format: :json, params: {'id' => "#{time_sheet.id}" }
    json_response['success'].should be true
  end

end
