# frozen_string_literal: true

require_relative './construct_helper'

module Payloads
  module ConstructPayloadHelper
    include Payloads::ConstructHelper

    def approval_created
      @approval_created if defined?(@approval_created)
      @approval_created = construct_payload('spec/helpers/payloads/approval_service_payloads/approval_create_payload.erb')
    end

    def approval_updated
      @approval_updated if defined?(@approval_updated)
      @approval_updated = construct_payload('spec/helpers/payloads/approval_service_payloads/approval_update_payload.erb')
    end

    def approval_set_updated
      @approval_set_updated if defined?(@approval_set_updated)
      @approval_set_updated = construct_payload('spec/helpers/payloads/approval_service_payloads/approval_set_update_payload.erb')
    end

    def approval_set_created
      @approval_set_created if defined?(@approval_set_created)
      @approval_set_created = construct_payload('spec/helpers/payloads/approval_service_payloads/approval_set_update_payload.erb')
      @approval_set_created = @approval_set_created.tap do |hsh|
        hsh['data']['account_id'] = 1
        hsh['data']['payload_type'] = 'approval_set_create'
        hsh['data']['payload']['model_properties']['current_approval'] = nil
        hsh['data']['payload']['changes']['model_changes']['status'] = [nil, 0]
        hsh['data']['payload']['model_properties']['status'] = 0
      end
    end
  end
end
