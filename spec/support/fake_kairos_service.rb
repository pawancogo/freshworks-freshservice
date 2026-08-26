# frozen_string_literal: true

require 'sinatra/base'
require 'json'

class FakeKairosService < Sinatra::Base
  post '/schedules/' do
    status 202
    headers 'Content-Type' => 'application/json'
    body('"Accepted"')
  end

  delete '/schedules/:group_name/:job_id' do
    status 200
    headers 'Content-Type' => 'application/json'
    body('"Deleted"')
  end

  get '/schedules/:group_name/:job_id' do
    status 200
    headers 'Content-Type' => 'application/json'
    body({
      'job_id' => params[:job_id],
      'schedule_time' => Time.zone.now.utc.iso8601,
      'group' => params[:group_name],
      'processedTime' => (Time.zone.now - 3600).utc.iso8601
    }.to_json)
  end
end

=begin

Specs can override this mocking behavior by stubbing requests as shown in the example below.
In this case, 'sandbox_destroy' is the key used in the jobs configuration. You should replace it with the appropriate job key for your tests.

Example:
  it 'should handle job deletion failure' do
    # Define the URL for the job endpoint
    scheduled_url = "#{KairosConfig['schedule_url']}#{KairosConfig['group']}/#{KairosConfig['jobs']['sandbox_destroy']['job_id']}_#{@account.id}_#{@account.id}"
    stub_request(:delete, scheduled_url)
      .to_return(status: 500, body: { 'Status' => 'Error', 'Message' => 'Deletion failed' }.to_json, headers: { 'Content-Type' => 'application/json' })
    args = {id: @account.id, partition: KairosWrapper::RECURRING, webhook_params: { to_invoke: 'sandbox_destroy' }}
    expect { KairosWrapper.deque_job(args) }.to raise_error(Kairos::Errors::UnknownException)
  end

=end
