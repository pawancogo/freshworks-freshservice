# frozen_string_literal: true

module ItilBusinessRuleCore
  class UnifiedStructureSerializer
    attr_reader :entity, :params, :current_user, :options

    def initialize(entity, params, current_user, options = {})
      @entity = entity
      @params = params
      @current_user = current_user
      @options = options
    end

    def execute
      {
        saved_entity: saved_entity,
        modified_entity: modified_entity,
        meta_info: serialize_meta_info
      }
    end

    private

    def saved_entity
      @saved_entity ||= entity_serializer.as_json
    end

    def serialize_request_params
      request_params_serializer.as_json
    end

    def serialize_meta_info
      meta_info_serializer.meta_info
    end

    def modified_entity
      @modified_entity ||= saved_entity.merge(serialize_request_params || {})
    end

    def entity_serializer
      raise NotImplementedError, "Subclass must implement #entity_serializer"
    end

    def request_params_serializer
      raise NotImplementedError, "Subclass must implement #request_params_serializer"
    end

    def meta_info_serializer
      raise NotImplementedError, "Subclass must implement #meta_info_serializer"
    end
  end
end
