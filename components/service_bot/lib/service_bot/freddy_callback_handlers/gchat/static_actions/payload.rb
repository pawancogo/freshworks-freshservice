# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module StaticActions
        module Payload
          include ServiceBot::Message::Scope
          include ArchivalConcern
          include ServiceBot::Helpers::TicketHelper
          include ServiceBot::Message::Gchat::StreamingMessageHandler

          REQUESTER_LIST_SIZE = 6
          TICKET_CREATED_AT_FORMAT = '%a, %d %b, %Y at %I:%M %p'

          TEMPLATE_MAP = {
            educate_user: :gchat_educate_user,
            greeting_with_educate_user: :gchat_educate_user,
            report_incident: :gchat_static_raise_a_ticket,
            show_my_tickets: :gchat_ticket_list,
            show_my_closed_tickets: :gchat_ticket_list,
            show_my_pending_tickets: :gchat_ticket_list,
            show_specific_ticket: :gchat_ticket_list,
            filter_my_tickets: :gchat_ticket_list,
            show_my_approvals: :gchat_approval_list
          }.with_indifferent_access
          TEMPLATE_MAP.default = :cant_find_anything_template_gchat

          def post_message
            post_or_update_message(message_payload)
          end

          def message
            conv_summary_from_freddy if action.eql?('report_incident')
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: template,
              template_params: template_params
            )
          end

          def template
            return :gchat_simple_message if @_gchat_raise_a_ticket_for_empty
            TEMPLATE_MAP[action]
          end

          def action
            @params[:responses][0][:intent_meta][:action]
          end

          def template_params
            params = base_template_params
            return params.merge(show_my_tickets_params) if action.eql?('show_my_tickets') || action.eql?('filter_my_tickets') || action.eql?('show_specific_ticket')
            return params.merge(show_my_closed_tickets_params) if action.eql?('show_my_closed_tickets')
            return params.merge(show_my_pending_tickets_params) if action.eql?('show_my_pending_tickets')
            return params.merge(show_my_approvals_params) if action.eql?('show_my_approvals')
            return params.merge(
              message: I18n.t('integrations.service_bot.gchat.static_raise_a_ticket'),
              raise_ticket_portal_url: ServiceBot::Gchat::RaiseTicketPortalUrl.build(
                user: User.current,
                query_text: @params[:query_text],
                trace_id: trace_id,
                conversation_id: conversation_id,
                is_helpful: true
              )
            ) if action.eql?('report_incident')
            params.merge(message: I18n.t('answer_bot.templates.raise_a_ticket_message'))
          end

          def base_template_params
            {
              user_name: user_name,
              trace_id: trace_id,
              query_text: @params[:query_text].to_s[0..500],
              conversation_id: conversation_id,
              channel_unique_id: @params[:channel_context][:channel_unique_id],
              feedback_controls: feedback_controls,
              raise_ticket_portal_url: ServiceBot::Gchat::RaiseTicketPortalUrl.build(
                user: User.current,
                query_text: @params[:query_text],
                trace_id: trace_id,
                conversation_id: conversation_id,
                is_helpful: false
              )
            }
          end

          def feedback_controls
            {}
          end

          def show_my_tickets_params
            show_tickets(scope: :unresolved, status: :open)
          end

          def show_my_closed_tickets_params
            show_tickets(scope: :resolved_and_closed_tickets, status: :resolved)
          end

          def show_my_pending_tickets_params
            show_tickets(scope: :unresolved, status: :pending)
          end

          def show_tickets(scope:, status:)
            tickets_list = tickets_for_gchat(scope)
            return empty_tickets_template_params if tickets_list.empty?

            tickets_list_params(tickets_list: tickets_list, status: status)
          end

          def empty_tickets_template_params
            @_gchat_raise_a_ticket_for_empty = true
            base_template_params.merge(message: I18n.t('integrations.service_bot.gchat.static_empty_results'))
          end

          def tickets_list_message_text(status:, count:)
            if status == :resolved
              I18n.t('integrations.service_bot.gchat.show_my_closed_tickets_message', count: count)
            else
              I18n.t('integrations.service_bot.gchat.show_my_open_tickets_message', count: count)
            end
          end

          def tickets_list_params(tickets_list:, status:)
            {
              message: tickets_list_message_text(status: status, count: tickets_list.size),
              tickets: tickets_list,
              tickets_count: tickets_list.size
            }
          end

          def tickets_for_gchat(scope)
            tickets = User.current.tickets.exclude_archived_ws.visible
                        .includes(:responder, :ticket_status, :department)
                        .non_onboarding
                        .send(scope)
                        .order(id: :desc)
                        .limit(REQUESTER_LIST_SIZE)
            tickets.map do |ticket|
              {
                id: ticket.human_display_id,
                subject: ticket.subject,
                status: ticket.ticket_status&.name || ticket.status_name,
                assigned_to: ticket.responder&.name || 'None',
                created_at: ticket.created_at.strftime(TICKET_CREATED_AT_FORMAT),
                ticket_url: ServiceBot::Helpers::Ticket::UrlHelper.support_ticket_url(ticket)
              }
            end
          end

          def show_my_approvals_params
            approval_list_data(scope: :requested_approvals, status: :pending)
          end

          def approval_list_data(scope:, status:)
            approvals = Account.current.approvals_writes_to_service? ? approvals_list_from_service(status: status) : approvals_list_from_db(scope: scope)
            return base_template_params.merge(approval_list_empty_params) if approvals.blank?

            approvals_list = format_approvals_to_gchat_rows(approvals)
            base_template_params.merge(
              message: I18n.t('answer_bot.approvals_show_message', user_name: User.current.first_name(strip: true)),
              approvals: approvals_list,
              approvals_count: approvals_list.size
            )
          end

          def approval_list_empty_params
            {
              message: I18n.t('integrations.service_bot.gchat.static_empty_approvals'),
              approvals: [],
              approvals_count: 0
            }
          end

          def format_approvals_to_gchat_rows(approvals)
            approval_hashes = approval_blueprint_hashes(approvals)
            approvals_to_gchat_rows(approval_hashes: approval_hashes, approvals: approvals)
          end

          def approval_blueprint_hashes(approvals)
            # Match Teams show_my_approvals: :channel_list only (no default_fields / Slack user-info path).
            Itil::ApprovalBlueprint.render_as_hash(
              approvals,
              view: :channel_list,
              root: :approvals,
              meta: { approvals_count: approvals.length }
            ).dig(:approvals) || []
          end

          def approvals_to_gchat_rows(approval_hashes:, approvals:)
            approval_list = approvals.respond_to?(:to_ary) ? approvals.to_ary : approvals
            approval_hashes.zip(approval_list).map do |h, approval|
              approval_row_for_gchat(approval_hash: h, approval: approval)
            end
          end

          def approval_row_for_gchat(approval_hash:, approval:)
            approvable = approval.try(:approvable)
            created_at_val = approval.respond_to?(:created_at) ? approval.created_at : nil
            created = format_approval_created_at(created_at_val)
            assigned_to = assigned_to_for_approval(approval_hash: approval_hash, approvable: approvable)
            {
              approval_id: approval_hash[:approval_id],
              human_display_id: approval_hash[:human_display_id],
              subject: approval_hash[:subject],
              created_at: created,
              ticket_url: gchat_approval_public_url(approval),
              requested_for_name: gchat_approval_requested_for_name(approvable),
              approval_requested_by: approval.try(:user)&.name&.strip,
              assigned_to: assigned_to
            }.compact
          end

          def gchat_approval_public_url(approval)
            Account.current.approvals_writes_to_service? ? approval.public_url : approval.public_url(approval.delegatee_id == User.current.id)
          end

          def gchat_approval_requested_for_name(approvable)
            return unless approvable.is_a?(Helpdesk::Ticket)

            approvable.requested_for_user&.name&.strip
          end

          def assigned_to_for_approval(approval_hash:, approvable:)
            return approval_hash[:assigned_to] if approval_hash.key?(:assigned_to)
            return if approvable.blank?

            approvable.respond_to?(:responder) ? approvable.responder&.name : nil
          end

          def format_approval_created_at(created_at)
            return nil unless created_at
            time = created_at.is_a?(String) ? Time.zone.parse(created_at) : created_at
            time&.strftime(TICKET_CREATED_AT_FORMAT)
          end

          def approvals_list_from_service(status:)
            ServiceBot::Approval::ServiceHandler.new(options: { per_page: REQUESTER_LIST_SIZE }).pending_approvals_with_meta[:approvals]
          end

          def approvals_list_from_db(scope:)
            Account.current.approvals.newest.itil_approvals(User.current.id).includes(approvable: :responder).send(scope).limit(REQUESTER_LIST_SIZE)
          end

          def user_name
            User.current.name
          end

          def trace_id
            @params[:message_id]
          end

          def conversation_id
            @params[:conversation_id]
          end

          def conv_summary_from_freddy
            ServiceBot::Freddy::ConvSummary.new(params: @params).call
          end
        end
      end
    end
  end
end
