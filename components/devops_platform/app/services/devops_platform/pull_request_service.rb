# frozen_string_literal: true
module DevopsPlatform
  class PullRequestService < ApplicationService
    include Constants
    attr_reader :pull_request_args, :pull_request_action, :change_id

    def initialize(action, change_id, args)
      @pull_request_args = args
      @pull_request_action = action
      @change_id = change_id
    end

    def call
      ACTION_CLASS_BY_NAME[pull_request_action].call(pull_request_payload)
    end

    private

    def pull_request_payload
      case pull_request_action
      when :associate
        {
          application_type: pull_request_args[:application_type],
          connection_id: pull_request_args[:connection_id].to_i,
          entity_id: change_id.to_i,
          associate_urls: pull_request_args[:pull_request_urls],
          associate_entity_type: pull_request_args[:entity_type],
          application_config: construct_application_config
        }
      when :disassociate
        {
          disassociate_entity_type: pull_request_args[:entity_type],
          disassociate_ids: pull_request_args[:disassociate_ids],
          entity_id: change_id.to_i,
          entity: pull_request_args[:entity]
        }
      else
        {
          action: pull_request_action,
          type: pull_request_args[:entity_type],
          entity_id: change_id.to_i,
          page: pull_request_args[:page],
          per_page: pull_request_args[:per_page]
        }
      end
    end

    def construct_application_config
      application_config = {}
      application_config[:org_name] = pull_request_args[:application_config][:org_name]
      key = pull_request_args[:application_type].eql?(SUPPORTED_APPLICATION_TYPES[0]) ? :repo : :project
      application_config[key] = pull_request_args[:application_config][key]
      application_config
    end
  end
end
