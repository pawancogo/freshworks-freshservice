# frozen_string_literal: true
module DevopsPlatform
  class DevopsService < ApplicationService
    include Constants
    attr_reader :args, :action, :change_id

    def initialize(action, change_id, args)
      @action = action
      @args = args
      @change_id = change_id
    end

    def call
      begin
        devops_service_response = HANDLER_CLASS_BY_ENTITY_KEY[args[:entity_type].to_sym].call(action, change_id, args)
        JSON.parse(devops_service_response)
      rescue JSON::ParserError => e
        Rails.logger.error("Error occurred while parsing response with message #{Account.current.id} -> #{e.message}")
      end
    end
  end
end
