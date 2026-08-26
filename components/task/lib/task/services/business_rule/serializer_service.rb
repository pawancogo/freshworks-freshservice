# frozen_string_literal: true

module Task
  module Services
    module BusinessRule
      class SerializerService < ::ItilBusinessRuleCore::UnifiedStructureSerializer
        private

        def entity_serializer
          Task::Services::BusinessRule::Serializers::EntitySerializer.new(
            entity: entity,
            options: options
          )
        end

        def request_params_serializer
          Task::Services::BusinessRule::Serializers::ParamsSerializer.new(
            params: params,
            options: options,
          )
        end

        def meta_info_serializer
          Task::Services::BusinessRule::Serializers::MetaInfoSerializer.new(
            entity: modified_entity,
            options: options
          )
        end
      end
    end
  end
end
