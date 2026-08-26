# frozen_string_literal: true
module DevopsPlatform
  class ListAssociatedEntityService < ApplicationService
    include Constants
    attr_reader :entity_id, :list_args

    def initialize(args)
      @entity_id = args[:entity_id]
      @list_args = args
    end

    def call
      DevopsPlatform::ProxyService.new(list_args, endpoint, :GET).perform
    end

    private

    def endpoint
      (list_args[:action] == :associated_urls) ? get_associated_urls_endpoint : get_list_associated_entity_endpoint
    end

    def get_list_associated_entity_endpoint
      CHANNEL_URL + ENDPOINTS[:list_endpoint] % query_params
    end

    def get_associated_urls_endpoint
      CHANNEL_URL + ENDPOINTS[:associated_urls] % query_params
    end

    def query_params
      { type: ENTITY_TYPES_FOR_URL[list_args[:type].to_sym], entity_id: entity_id, page: page, per_page: per_page }
    end

    def per_page
      list_args[:per_page] || DEFAULT_PAGE_SIZE
    end

    def page
      list_args[:page] || DEFAULT_PAGE_NO
    end
  end
end
