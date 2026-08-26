# frozen_string_literal: true
module DevopsPlatform
  class SearchBusinessEntitiesService < ApplicationService
    include Constants
    attr_reader :search_args

    def initialize(_action, _change_id, args)
      @search_args = args
    end

    def call
      DevopsPlatform::ProxyService.new(payload, endpoint, :POST).perform
    end

    private

    def payload
      {
        business_entity_type: search_args[:type].to_s.downcase,
        devops_entities: search_args[:devops_entities]
      }
    end

    def endpoint
      CHANNEL_URL + ENDPOINTS[:filter_via_devops_association]
    end
  end
end
