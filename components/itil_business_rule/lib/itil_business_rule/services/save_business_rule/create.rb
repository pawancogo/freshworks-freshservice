# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module SaveBusinessRule
      class Create < Base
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
          assign_dynamic_attributes(item)

          delegator_result = delegator_validation(item)
          delegator_result[:success] ? save_item(item) : delegator_result
        end

        private

        def assign_dynamic_attributes(item)
          item.position = scoper.maximum(:position).to_i + 1
        end

        def load_object
          scoper.new
        end
      end
    end
  end
end
