# frozen_string_literal: true

module Task
  module Services
    module BusinessRule
      class PreProcessor
        attr_reader :context, :response_builder_class, :feature_validator_class, :serializer_service_class

        def initialize(context:,
                       response_builder_class: ::ItilBusinessRuleCore::ValidationResult,
                       feature_validator_class: ::ItilBusinessRuleCore::FeatureValidator,
                       serializer_service_class: ::Task::Services::BusinessRule::SerializerService)
          @context = context
          @response_builder_class = response_builder_class
          @feature_validator_class = feature_validator_class
          @serializer_service_class = serializer_service_class
        end

        def execute
          return empty_response unless business_rules_enabled?

          serializer_response = serializer_service.execute
          handle_response(serializer_response)
        end

        private

        def business_rules_enabled?
          feature_validator.validate
        end

        def feature_validator
          @feature_validator ||= feature_validator_class.new(options)
        end

        def serializer_service
          @serializer_service ||= serializer_service_class.new(
            entity,
            request_params,
            current_user,
            options
          )
        end

        def handle_response(response)
          response_builder_class.new(
            success: success?(response),
            response: response.except(:errors),
            errors: response[:errors],
            private_api: private_api?
          )
        end

        def empty_response
          handle_response({})
        end

        def entity
          context[:entity]
        end

        def request_params
          context[:params]
        end

        def options
          {
            action: context[:action],
            is_mobile: !!context[:is_mobile],
            module_type: context[:module_type],
            private_api: context[:private_api],
            parent_model: parent_model
          }
        end

        def parent_model
          context[:entity].taskable_type.demodulize.downcase.to_sym
        end

        def private_api?
          context[:private_api]
        end

        def current_user
          User.current
        end

        def success?(response)
          (response[:errors] || []).empty?
        end
      end
    end
  end
end
