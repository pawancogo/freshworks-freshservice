# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Slack
      class OpenTicketOtherDetailsModal
        def initialize(params:)
          @params = params
        end

        def call
          if ticket.nil? || ticket.is_a?(Helpdesk::Archived::Ticket) || ticket.deleted || ticket.spam
            error_view_for_archived_ticket
          else
            open_ticket_other_details_modal
          end
        end

        def user_access_check
          @_user_access_check ||= ticket.restricted_in_helpdesk?(User.current) || !User.current.has_ticket_permission?(ticket) || ticket.schema_less_ticket.try(:trashed)
        end

        private

        def open_ticket_other_details_modal
          {
            "type": ServiceBot::Collaboration::Constants::VIEW_UPDATE,
            "view": SlackBlockKitBuilder.new(params: template_params, template: :slack_ticket_other_details_modal).render
          }
        end

        def error_view_for_archived_ticket
          {
            "type": ServiceBot::Collaboration::Constants::VIEW_UPDATE,
            "view": SlackBlockKitBuilder.new(template: :archived_ticket_collaboration).render
          }
        end

        def template_params
          pagy, items = paginated_results
          {
            view_all_fields: items,
            ticket: ticket_info,
            title: title,
            meta: {
              show_next_button: pagy.next.present?,
              show_previous_button: pagy.prev.present?,
              to: pagy.to, from: pagy.from,
              prev_page: pagy.prev || 0,
              next_page: pagy.next,
              page_count: pagy.pages,
              total_size: view_all_fields.size,
              attachment_size: attachments_size
            },
            ticket_type: ticket_info[:ticket_type],
            ticket_id: ticket.display_id
          }
        end

        def attachments
          ticket_info[:attachments]
        end

        def default_fields
          ticket_info[:default_fields]
        end

        def view_all_fields
          attachments + ticket_fields
        end

        def ticket_fields
          default_fields + custom_fields
        end

        def paginated_results
          @_paginated_results ||= ServiceBot::Approval::PaginateCustomFields.new(items: view_all_fields, page_number: page_number, per_page: ServiceBot::MAX_SLACK_MODAL_OTHER_DETAILS).call
        end

        def page_number
          preserved_context['page_number'] || 1
        end

        def attachments_size
          items = paginated_results[1]
          cf_index = items.index { |cf| cf[:link].nil? }
          cf_index
        end

        def title
          if attachments.present? && ticket_fields.present?
            I18n.t('answer_bot.templates.all_details')
          else
            I18n.t('accounts.other_details')
          end
        end

        def custom_fields
          ticket_info[:custom_fields]
        end
      end
    end
  end
end
