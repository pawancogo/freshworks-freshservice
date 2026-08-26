# frozen_string_literal: true
class Helpdesk::FdTicketsController < ApplicationController
  include Freshdesk::IntegrationMethods

  before_action :load_base_ticket, only: [:fd_ticket, :fd_notes]
  before_action :validate_fd_pre_req, only: [:fd_ticket, :fd_notes]

  # rubocop:disable Metrics/AbcSize
  def fd_ticket
    begin
      fd_id = @item.fd_tkt_id
      fd_configs = current_account.freshdesk_account&.configs&.dig(:inputs)
      fd_domain = fd_configs.dig(:fd_domain)
      response = request_client(FD_TICKET_URL % {domain: fd_domain, id: fd_id}, {}, jwt_header(fd_domain)).get
      if response.body && response.status.between?(200, 299)
        @fd_ticket = response.body.deep_symbolize_keys!
        Rails.logger.info("Freshdesk Ticket:: #{@fd_ticket.inspect}")
        conv_visibility = fd_configs.dig(:fd_conversation_visibility)
        note_response = load_fd_note_info(fd_domain, fd_id, conv_visibility) unless conv_visibility == 'NONE'
        if note_response && note_response.body && note_response.status.between?(200, 299)
          notes = note_response.body
          @fd_ticket[:notes] = notes
          @fd_ticket[:next_link] = note_response.headers['Link']
        end
      else
        @fd_ticket = {}
      end
      respond_to do |format|
        format.html do
          render partial: 'helpdesk/fd_tickets/fd_sidebar', locals: { fd_ticket: @fd_ticket }
        end
      end
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error While getting freshdesk ticket details - #{e.message}")
      head :ok
    end
  end
  # rubocop:enable Metrics/AbcSize

  def fd_notes
    begin
      fd_configs = current_account.freshdesk_account&.configs&.dig(:inputs)
      conv_visibility = fd_configs.dig(:fd_conversation_visibility)
      fd_domain = fd_configs.dig(:fd_domain)
      if conv_visibility == 'NONE'
        render partial: 'helpdesk/fd_tickets/fd_notes_view', locals: { notes: [], next_link: nil }
      else
        response = load_fd_note_info(fd_domain, @item.fd_tkt_id, conv_visibility)
        if response.body && response.status.between?(200, 299)
          notes = response.body
          render partial: 'helpdesk/fd_tickets/fd_notes_view', locals: { notes: notes, next_link: response.headers['Link'] }
        end
      end
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error While getting freshdesk ticket notes - #{e.message}")
      head :ok
    end
  end

  private

  def load_base_ticket
    @ticket = @item = current_account.tickets.permissible(current_user).find_by(display_id: params[:id])
    access_denied unless @ticket
  end

  def validate_fd_pre_req
    return if current_account.freshdesk_linked? && @item.freshdesk_ticket.present?
    respond_to do |format|
      format.json { render json:{message: 'Freshdesk ticket is not available'}.to_json, status: :bad_request and return }
    end
  end

  def load_fd_note_info(fd_domain, fd_id, visibility)
    if params[:next_link].present?
      url = params[:next_link][/\<(.*?)\>/, 1]
    elsif visibility == 'REPLIES_AND_PUBLIC_NOTES'.freeze
      url = FD_PUBLIC_NOTES_URL % {domain: fd_domain, id: fd_id, per_page: RECORDS_PAGE_LOAD, page: PAGE_START, private_replies: false}
    else
      url = FD_NOTES_URL % {domain: fd_domain, id: fd_id, per_page: RECORDS_PAGE_LOAD, page: PAGE_START}
    end
    request_client(url, {}, jwt_header(fd_domain)).get
  end
end
