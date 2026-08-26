# frozen_string_literal: true
module DevopsPlatform
  class AssociateEntityService < ApplicationService
    include Constants
    attr_reader :entity_id, :associate_entity_args

    def initialize(args)
      @entity_id = args[:entity_id]
      @associate_entity_args = args
    end

    def call
      DevopsPlatform::ProxyService.new(associate_entity_args, endpoint, :POST).perform
    end

    private

    def endpoint
      CHANNEL_URL + ENDPOINTS[:devops_associate] % { entity_id: entity_id }
    end
  end
end
