# frozen_string_literal: true
module Ticket
  class OutgoingEmailFailuresController < Ticket::ApplicationController
    include Ticket::AssociationCommonMethods

    skip_before_action :load_object
    around_replica_for(actions: %i[index])
    before_action :validate_params, only: [:dismiss]
    before_action :load_ticket, :verify_permission, only: [:index, :dismiss]
    before_action :load_note, only: [:index, :dismiss], if: -> { params[:note_id].present? }
    before_action :assign_object

    def index
      @response_data = { email_failure_details: construct_response_data }
      render '/response'
    end

    def dismiss
      deleted_count = delete_outgoing_email_failures
      update_schema_less_ticket_or_note if deleted_count > 0 && !@object.outgoing_email_failures.exists?
      head :ok
    end

    private

    def validate_filter_params
      super(%w(ticket_id note_id))
    end

    def validate_params
      params[cname].permit(*(%w(ids note_id)))
    end

    def load_note
      @note = @ticket.notes.find_by(id: params[:note_id])
      log_and_render_404 unless @note
    end

    def assign_object
      @object = (@note || @ticket)
    end

    def delete_outgoing_email_failures
      @object.outgoing_email_failures.where('id in (?)', params[cname][:ids]).delete_all
    end

    def update_schema_less_ticket_or_note
      if @object.email_notification_failure?
        @object.header_info.delete(:email_notification_failure)
        @object.schema_less_ticket.update_columns(text_tc01: @object.header_info)
      elsif @object.email_conversation_failure?
        @object.header_info.delete(:email_conversation_failure)
        @object.schema_less_note.update_columns(text_nc01: @object.header_info)
        unless account.outgoing_email_failures.where(failable_id: @ticket.notes.where(deleted: false).ids).exists?
          @ticket.header_info.delete(:email_conversation_failure)
          @ticket.schema_less_ticket.update_columns(text_tc01: @ticket.header_info)
        end
      end
    end

    def construct_response_data
      results = []
      to_emails, cc_emails, bcc_emails = @object.to_cc_bcc_emails if @object.is_a?(Helpdesk::Note)
      @object.outgoing_email_failures.order(created_at: :desc).group_by(&:failure_reason).each do |failure_reason, records|
        to_list, cc_list, bcc_list = [], [], []
        records.each do |rec|
          h = { id: rec.id, email: rec.email }
          if @object.is_a?(Helpdesk::Note)
            to_list << h if to_emails.include?(rec.email)
            cc_list << h if cc_emails.include?(rec.email)
            bcc_list << h if bcc_emails.include?(rec.email)
          else
            to_list << h
          end
        end
        results << { "#{failure_reason}": { to_list: to_list, cc_list: cc_list, bcc_list: bcc_list} }
      end
      results
    end
  end
end
