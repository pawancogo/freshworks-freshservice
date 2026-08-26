# frozen_string_literal: true

module ServiceBot
  module Services
    class A3RequestHandler
      # Mapping configuration: resource_scope -> resource_name -> { controller, action }
      ROUTE_MAPPING = {
        'solutions' => {
          'categories' => {
            controller: Solution::CategoriesV2Controller,
            action: :index
          }
        },
        'service' => {
          'categories' => {
            controller: Catalog::ApiCategoriesController,
            action: :index
          }
        }
      }.with_indifferent_access.freeze

      def initialize(resource_scope:, resource_name:, action:, params:, request:, response:)
        @resource_scope = resource_scope
        @resource_name = resource_name
        @action = action
        @params = params
        @request = request
        @response = response
      end

      def execute
        mapping = find_mapping
        return render_not_found unless mapping

        controller_class = mapping[:controller]
        action_method = mapping[:action]

        forward_to_controller(controller_class, action_method)
      end

      private

      def find_mapping
        ROUTE_MAPPING.dig(@resource_scope, @resource_name)
      end

      def forward_to_controller(controller_class, action_method)
        controller_instance = controller_class.new
        controller_instance.request = @request
        controller_instance.response = @response

        new_params = @params.dup
        new_params[:controller] = controller_class.controller_path
        new_params[:action] = action_method.to_s
        controller_instance.params = ActionController::Parameters.new(new_params)

        setup_controller_context(controller_instance)
        # Override validate_filter_params to skip validation when forwarding from A3RequestHandler
        controller_instance.define_singleton_method(:validate_filter_params) { true }
        controller_instance.process(action_method)
      end

      def setup_controller_context(controller_instance)
        if Account.current
          controller_instance.instance_variable_set(:@current_account, Account.current)
          controller_instance.instance_variable_set(:@current_portal, Account.current.main_portal_from_cache)
        end
        User.current && controller_instance.instance_variable_set(:@current_user, User.current)
      end

      def render_not_found
        @response.status = :not_found
        @response.body = { error: 'Resource not found' }.to_json
        @response.content_type = 'application/json'
        nil
      end
    end
  end
end
