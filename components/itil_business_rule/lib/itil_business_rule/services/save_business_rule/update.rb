# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module SaveBusinessRule
      class Update < Base
        def initialize(params:, config_id: nil)
          @params = params
          @config_id = config_id
          super(current_module: params[:module_type])
        end

        def call
          validation_result = validate_params
          return validation_result unless validation_result[:success]

          @params = sanitize_params
          item = assign_params(load_object)

          delegator_result = delegator_validation(item)
          delegator_result[:success] ? save_item(item) : delegator_result
        end

        private

        def load_object
          scoper.find_by(id: @config_id)
        end
      end
    end
  end
end
