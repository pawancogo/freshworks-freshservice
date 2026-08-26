# frozen_string_literal: true

require 'sinatra/base'
require 'json'

class FakeHypertrailService < Sinatra::Base
  class << self
    attr_accessor :activities, :links, :status_code, :last_query_string, :last_query_params

    def reset!
      @activities = []
      @links = []
      @status_code = 200
      @last_query_string = nil
      @last_query_params = nil
    end
  end

  reset!

  before do
    self.class.last_query_string = env['QUERY_STRING'].presence || request.query_string
    self.class.last_query_params = Rack::Utils.parse_query(self.class.last_query_string)
  end

  get '/api/v2/activities/account/:account_id/:object_type/:object_id' do
    content_type :json
    status self.class.status_code
    { 'data' => self.class.activities, 'links' => self.class.links }.to_json
  end

  get '/api/v2/activities/filtered/account/:account_id/:object_type/:object_id' do
    content_type :json
    status self.class.status_code
    { 'data' => self.class.activities, 'links' => self.class.links }.to_json
  end
end
