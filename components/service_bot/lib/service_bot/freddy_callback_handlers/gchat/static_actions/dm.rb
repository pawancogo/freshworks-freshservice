# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module StaticActions
        class Dm
          include ServiceBot::Message::Scope
          include ArchivalConcern
          include ServiceBot::Helpers::TicketHelper
          include Tickets
          include Approvals
          include ServiceBot::Message::Gchat::StreamingMessageHandler

          ACTION_TEMPLATE_MAP = {
            educate_user: :gchat_educate_user,
            greeting_with_educate_user: :gchat_educate_user,
            report_incident: :gchat_static_raise_a_ticket,
            show_my_tickets: :gchat_ticket_list,
            filter_my_tickets: :gchat_ticket_list,
            show_specific_ticket: :gchat_ticket_list,
            show_my_closed_tickets: :gchat_ticket_list,
            show_my_pending_tickets: :gchat_ticket_list,
            show_my_approvals: :gchat_approval_list
          }.with_indifferent_access

          DEFAULT_TEMPLATE = :cant_find_anything_template_gchat

          def initialize(params:)
            @params = params
          end

          def call
            post_message
          end

          # Group::ContextSwitch posts the same DM template after a channel notice.
          def build_dm_post_payload
            message_payload
          end

          private

          def post_message
            post_or_update_message(message_payload)
          end

          def message_payload
            conv_summary_from_freddy if action.eql?('report_incident')
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: template,
              template_params: template_params
            ).dm_payload
          end

          def conv_summary_from_freddy
            ServiceBot::Freddy::ConvSummary.new(params: @params).call
          end

          def template
            return :gchat_simple_message if @_gchat_raise_a_ticket_for_empty
            ACTION_TEMPLATE_MAP[action] || DEFAULT_TEMPLATE
          end

          def template_params
            params = base_template_params
            merge_method =
              case action
              when 'educate_user', 'greeting_with_educate_user'
                :gchat_educate_user_template_extras
              when 'report_incident'
                :report_incident_template_extras
              else
                "#{action}_params".to_sym
              end
            return params.merge(send(merge_method)) if respond_to?(merge_method, true)
            params.merge(message: I18n.t('answer_bot.templates.raise_a_ticket_message'))
          end

          def action
            @params[:responses][0][:intent_meta][:action]
          end

          def gchat_educate_user_template_extras
            {
              message: I18n.t('answer_bot.templates.raise_a_ticket_message')
            }.merge(gchat_educate_user_quick_action_parameter_values)
          end

          def gchat_educate_user_quick_action_parameter_values
            EducateUserQuickActionParameters.template_parameter_values(@params)
          end

          def report_incident_template_extras
            {
              message: I18n.t('integrations.service_bot.gchat.static_raise_a_ticket'),
              raise_ticket_portal_url: ServiceBot::Gchat::RaiseTicketPortalUrl.build(
                user: User.current,
                query_text: @params[:query_text],
                trace_id: @params[:message_id],
                conversation_id: @params[:conversation_id],
                is_helpful: true
              )
            }
          end

          def base_template_params
            {
              user_name: User.current.name,
              trace_id: @params[:message_id],
              query_text: @params[:query_text].to_s[0..500],
              conversation_id: @params[:conversation_id],
              channel_unique_id: @params[:channel_context][:channel_unique_id],
              feedback_controls: {},
              raise_ticket_portal_url: ServiceBot::Gchat::RaiseTicketPortalUrl.build(
                user: User.current,
                query_text: @params[:query_text],
                trace_id: @params[:message_id],
                conversation_id: @params[:conversation_id],
                is_helpful: false
              )
            }
          end

          # Group::ContextSwitch passes through channel_context with scope GROUP; native DM uses scope DM.
          # Only the former should show the articles-style context line above list templates.
          def gchat_context_switch_list_extras
            return {} unless group_scope?

            suffix = ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder.new(params: @params).call
            return {} if suffix.blank?

            {
              context_switch_message: suffix,
              user_handle: "@#{User.current.email.split('@').first}"
            }
          end
        end
      end
    end
  end
end
