# frozen_string_literal: true
module Ocs
  module Channel
    module DmScopePreview
      class PreviewTemplateParamsBuilder < Ocs::Channel::DmScope::TemplateParamsBuilder
        def ticket_created_params
          test_template = get_ticket_created_test_template.tap do |hsh|
            hsh[:ocs_agent_actions] = ocs_agent_actions
            hsh[:callback_meta] = callback_meta
            hsh[:shift_name] = params[:shift_name]
          end
          Rails.logger.info("Test Template Params: #{test_template}")
          test_template
        end

        def transformed_action_id
          params[:action_id]
        end

        def resolve_case?
          false
        end

        def ticket_updated_params
          get_ticket_created_test_template.tap do |hsh|
            hsh[:action_id] = transformed_action_id
            hsh[:performer_name] = params[:performer_name]
            hsh[:action_response_code] = params[:action_response_code] if params[:action_response_code]
            hsh[:error] = params[:error] if params[:error]
            hsh[:callback_meta] = callback_meta if params[:callback_meta]
          end
        end

        def get_ticket_created_test_template
          Rails.logger.info("Generating test template with params: #{params}")
          Blueprint::TestTemplateBluePrint.render_as_hash(params, view: :default)
        end
      end
    end
  end
end
