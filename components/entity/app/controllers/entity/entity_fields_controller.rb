# frozen_string_literal: true

module Entity
  class EntityFieldsController < ApplicationController
    include FormService::ControllerMethods
    include DefaultLocaleConcern

    def index
      options = { view: view_name, root: :entity_form_fields }
      render_view(blueprint, active_fields, :ok, options)
    end

    private

    def allowed_to_access?
      return true if super

      # Allow index access to ember/mobile clients with helpdesk_actions privilege even without
      # view_entities, since the frontend needs to parse entity fields for display.
      ember_or_native_mobile? && current_action?('index') && api_current_user.privilege?(:helpdesk_actions)
    end

    def scoper
      current_account.entity_form_from_cache
    end

    def active_fields
      private_api? ? scoper.fields : scoper.active_fields
    end

    def blueprint
      EntityFormFieldBlueprint
    end

    def view_name
      private_api? ? :private_api : :public_api
    end
  end
end
