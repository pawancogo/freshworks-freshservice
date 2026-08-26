# frozen_string_literal: true

module Channel
  module Itam
    module Internal
      class AssociationsCheckController < ::Itam::ApplicationController
        include ::Channel::Internal::InternalServicesConcern

        skip_before_action :load_object
        before_action :validate_params

        def associations_check
          service = ::Channel::AssociationsCheckService.new(
            type: @validator.type,
            type_id: @validator.type_id
          )

          result = service.call

          if result[:error]
            render_error_and_return(result[:error].to_sym, :not_found)
          else
            @response_data = result
            render '/response'
          end
        end

        private

        def validate_params
          @validator = ::Channel::AssociationsCheckValidation.new(params, nil, true)
          return if @validator.valid?
          render_custom_errors(@validator, true)
        end
      end
    end
  end
end
