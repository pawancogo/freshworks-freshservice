# frozen_string_literal: true
module DevopsPlatform
  class DisassociateEntityService < ApplicationService
    include Constants
    include Channel::Internal::CentralPayloadConcern
    attr_reader :item, :entity_id, :disassociate_entity_args

    def initialize(args)
      @disassociate_entity_args = args
      @item = args[:entity]
      @entity_id = args[:entity_id]
    end

    def call
      response = DevopsPlatform::ProxyService.new(disassociate_entity_args, endpoint, :POST).perform
      response_body = JSON.parse(response.body)
      push_disassociation_to_central(response_body.merge({ id: entity_id.to_s, module: item.class.name.demodulize.downcase }).deep_symbolize_keys!) if response.code.eql?(200) && response_body.is_a?(Hash)
      response.body
    end

    private

    def endpoint
      CHANNEL_URL + ENDPOINTS[:devops_disassociate] % { entity_id: entity_id }
    end
  end
end
