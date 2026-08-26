# frozen_string_literal: true

module Ocs
  module MsTeams
    module DmScope
      class TemplateParamsBuilder < Channel::DmScope::TemplateParamsBuilder
        def ticket_created_params
          super.tap do |hsh|
            hsh[:shift_name] = params[:shift_name]
            hsh[:ocs_user_scope] = params[:ocs_user_scope] if stakeholder?
          end
        end

        def ticket_updated_params
          super.tap do |hsh|
            hsh[:ocs_agent_actions] = ocs_agent_actions_teams
            hsh[:error] = params[:error]
            hsh[:shift_name] = params[:shift_name]
            hsh[:private_note_text] = params[:private_note_text]
            hsh[:action_response_code] = params[:action_response_code]
            hsh[:already_escalated_user_name] = params[:already_escalated_user_name]
          end
        end

        def ocs_agent_actions_teams
          return [] if resolve_case? || show_buttons?
          ocs_agent_actions
        end

        def show_buttons?
          params[:action_id].eql?('escalate') || params[:action_id].eql?('message') || params[:action_id].eql?('acknowledge')
        end
      end
    end
  end
end
