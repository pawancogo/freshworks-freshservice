# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Export::TicketsExport do
  include(::Ticket::TicketsTestHelper)

  class Response
    attr_accessor :code, :body, :status

    def initialize(code = 200, body = {}, status = 200)
      @code = code
      @body = body
      @status = status
    end
  end

  def stub_search_response
    ticket_ids = []
    2.times do
      ticket = create_ticket
      (ticket_ids << ticket.id)
    end
    result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids }.to_json
    req_client = Response.new('')
    req_client.status = 200
    req_client.body = result_hash
    allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
  end

  def export_params_constructor
    { format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
  end

  it 'should perform tickets export' do
    stub_search_response
    @agent.make_current
    Sidekiq::Testing.fake! do
      described_class.new.perform(export_params_constructor)
      assert_equal 1, Export::TicketsBatchExport.jobs.size
    end
  end
end
