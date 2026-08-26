# frozen_string_literal: true
module JourneyService
  class Response
    attr_accessor :data, :response_object, :code

    delegate :headers, :code, :timed_out?, :request, :body, to: :response_object

    def initialize(response)
      @response_object = response
      @data = response.body.blank? ? [] : get_valid_json(response.body)
    end

    private

    def get_valid_json(data)
      begin
        JSON.parse(data)
      rescue JSON::ParserError
        {}
      end
    end
  end
end
