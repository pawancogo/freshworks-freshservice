# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Msteams
      class AgentFilterTicket
        include ServiceBot::Helpers::TicketHelper
        include ServiceBot::Helpers::AccountDomainHelper
        include ServiceBot::ExperienceHandler::Msteams::PayloadHelper

        def initialize(params:)
          @params = params
        end

        def call
          (valid_agent? && tickets.present?) ? ticket_list : error_response
        end

        private

        def valid_agent?
          User.current.agent? && User.current.privilege?(:manage_tickets)
        end

        def error_response
          ServiceBot::Actions::MessagePayloadFactory.new(
            template: :_simple_message_msteams,
            template_params: { message: error_message, weight: 'Default' }
          ).card_response_payload
        end

        def ticket_list
          ServiceBot::Actions::MessagePayloadFactory.new(
            template: :_msteams_agent_ticket_list,
            template_params: template_params
          ).card_response_payload
        end

        def tickets
          group_scope? ? group_tickets : dm_tickets
        end

        def template_params
          ::Ticket::TicketBlueprint.render_as_hash(tickets, view: :channel_agent_list, root: :tickets, meta: { tickets_count: tickets.length, account_domain: account_domain, message: filter_message, event_type: payload_value['event_type'], action_id: "FS_SERVICE_BOT_MSTEAMS_FETCH_TICKET_IN_#{scope}" })
        end

        def build_query_condition
          @_build_query_condition ||= begin
                                        query_conditions = {}
                                        [:status, :priority].each do |q|
                                          query_conditions[q.to_sym] = payload_value[q].split(',').map(&:to_i) if payload_value[q].present?
                                        end
                                        query_conditions
                                      end
        end

        def filter_message
          return I18n.t('answer_bot.no_filter_applied') if build_query_condition.empty?
          filter_texts = applied_filters_message(build_query_condition)
          "#{I18n.t('answer_bot.applied_filters')} #{filter_texts.join(" | ")}"
        end

        def applied_filters_message(query_conditions)
          filter_texts = []
          filter_texts << "#{I18n.t('answer_bot.templates.priority')}: **#{query_conditions[:priority].map { |v| TicketConstants.translate_priority_name(v) }.join(", ")}**" if query_conditions[:priority].present?
          filter_texts << "#{I18n.t('answer_bot.templates.status')}: **#{Helpdesk::TicketStatus.status_names_by_key(Account.current).values_at(*query_conditions[:status]).join(", ")}**" if query_conditions[:status].present?
          filter_texts
        end

        def error_message
          case
          when !valid_agent?
            I18n.t('answer_bot.lost_privilege')
          when group_scope? && group_channel_mapping.blank?
            I18n.t('answer_bot.no_channel_associated')
          else
            I18n.t('answer_bot.no_ticket_to_list')
          end
        end

        def dm_tickets
          Account.current.tickets.select([:id, :display_id, :subject, :ticket_type, :workspace_id]).assigned_to(User.current).visible
                 .where(build_query_condition).order(id: :desc).limit(AGENT_TICKET_LIST_SIZE)
        end

        def group_tickets
          return unless group_channel_mapping
          Account.current.groups.find(group_channel_mapping.mappable_id).tickets.select([:id, :display_id, :subject, :ticket_type, :workspace_id]).visible.where(build_query_condition).order(id: :desc).limit(AGENT_TICKET_LIST_SIZE)
        end

        def group_channel_mapping
          @_group_channel_mapping ||= Account.current.servicebot_mappings.msteams.find_by(external_group_id: channel_id)
        end

        def scope
          @params[:action_block][:group_id] ? 'GROUP' : 'DM'
        end

        def group_scope?
          scope.eql?('GROUP')
        end
      end
    end
  end
end
