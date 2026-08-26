# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module SaveBusinessRule
      class ToggleState < Base
        def initialize(params:, config_id: nil)
          @params = params
          @config_id = config_id
          super(current_module: params[:module_type])
        end

        def call
          @params = sanitize_params
          item = assign_params(load_object)
          save_item(item)
        end

        private

        def sanitize_params
          state_value = @params[:state] ? ItilBusinessRule::Constants::STATE[:active] : ItilBusinessRule::Constants::STATE[:inactive]
          @params[:state] = state_value
          @params
        end

        def assign_params(item)
          item.state = @params[:state]
          item
        end

        def load_object
          scoper.find_by(id: @config_id)
        end
      end
    end
  end
end
