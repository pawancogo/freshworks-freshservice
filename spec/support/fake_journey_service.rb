# frozen_string_literal: true

require 'sinatra/base'

class FakeJourneyService < Sinatra::Base
  get '/api/channel/journeys/requests' do
    request_id = params['display_ids'] || params['ids']
    json_response(200, "#{request_id}.json")
  end

  private

  def json_response(response_code, file_name)
    content_type :json
    status response_code
    file_path = File.dirname(__FILE__) + '/../fixtures/journey_service/' + file_name
    File.exist?(file_path) ? File.open(file_path, 'rb').read : {}.to_json
  end
end
