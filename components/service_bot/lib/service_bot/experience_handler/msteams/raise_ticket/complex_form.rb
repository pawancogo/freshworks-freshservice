# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Msteams
      module RaiseTicket
        class ComplexForm
          include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
          include ServiceBot::WorkspaceHelper

          def initialize(params:)
            @params = params
            @account = Account.current
          end

          def call
            open_complex_form
          end

          def open_complex_form
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :raise_incident_in_portal_ms,
              template_params: {
                url: support_ticket_url,
                query_text: payload['description'],
                workspace_id: workspace.try(:display_id),
                workspace_name: workspace.try(:name),
                scope: scope,
                workspace_label: workspace_label
              }
            ).task_fetch_payload
          end

          def support_ticket_url
            Rails.application.routes.url_helpers.new_support_ticket_url(url_params)
          end

          def workspace
            Workspace.current if workspace_id
          end

          def scope
            @params[:action_block][:scope].eql?('personal') ? 'DM' : 'GROUP'
          end

          def workspace_id
            payload['workspace_id']
          end

          def url_params
            (@account.support_v2? && workspace_id.present? && workspace.try(:active?)) ? common_url_params.merge!({ workspace_id: workspace_id }) : common_url_params
          end

          def common_url_params
            {
              host: @account.host,
              protocol: 'https',
              query_text: payload['description'],
              trace_id: payload['trace_id'],
              conversation_id: payload['conversation_id'],
              is_helpful: payload['is_helpful'],
              description: payload['description']
            }
          end
        end
      end
    end
  end
end
