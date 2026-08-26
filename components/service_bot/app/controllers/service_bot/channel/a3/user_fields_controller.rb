# frozen_string_literal: true

module ServiceBot
  module Channel
    module A3
      class UserFieldsController < ServiceBot::ApplicationController
        include ServiceBot::AuthorizationHelper

        skip_before_action :check_privilege, :verify_authenticity_token, :authenticate, :build_object, :validate_filter_params, raise: false

        def index
          @response_data = user_fields_response
          render '/response', status: :ok
        end

        private

        def user_fields_response
          ContactFieldBlueprint.render_as_hash(scoper, view: :channel_api)
        end

        def scoper
          current_account.contact_form.contact_fields.reject { |f| f.field_group == ContactField::FIELD_GROUPS_ENUM[:agent_only] }
        end
      end
    end
  end
end
