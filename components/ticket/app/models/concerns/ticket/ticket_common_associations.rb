# frozen_string_literal: true

# used for both ticket and archived ticket
module Ticket
  module TicketCommonAssociations
  extend ActiveSupport::Concern
  include TicketConstants

  #TODO: dependent: :destroy should not be called for mapping table
  included do
    belongs_to :group
    belongs_to :responder, -> { where('users.helpdesk_agent = true') }, class_name: 'User'
    belongs_to :responder_fetch_selected_only, -> { select([:id, :name, :email, :last_name, :deleted, :mobile, :phone, :delta]).where('users.helpdesk_agent = true') }, class_name: 'User', foreign_key: :responder_id

    belongs_to :requester, class_name: 'User'
    delegate :location_id, :location_name, :department_ids, :requester_group_ids, to: :requester, prefix: true
    belongs_to :requester_only_fetch_name, -> { only_essential_info }, class_name: 'User', foreign_key: :requester_id
    belongs_to :department, class_name: "Itil::Department", foreign_key: 'department_id_value'
    belongs_to :ticket_status, class_name: 'Helpdesk::TicketStatus', foreign_key: "status", primary_key: "status_id"
    has_many :attachment_mappings
    has_many :linked_attachments, through: :attachment_mappings, source: :attachment
  end

  def requested_for_user
    itil_ticket && itil_ticket.requested_for_user
  end

  %w[priority urgency impact].each do |field|
    define_method "#{field}_name" do
      TicketConstants.send("translate_#{field}_name", send("#{field}"))
    end
  end

  def get_cc_emails(type)
    cc_email ? cc_email[type] : []
  end

  def approval_status_value
    service_request? ? Itil::Approval::APPROVAL_TOKEN_BY_KEY[approval_status] : nil
  end

  def group_name
    group.nil? ? "No Group" : group.name
  end

  def approval_status_name
    Itil::Approval.translate_status_by_key(self.approval_status)
  end

  def status_name
    Helpdesk::TicketStatus.translate_status_name(ticket_status)
  end

  def responder_name
    responder.nil? ? 'No Agent' : responder.name
  end

  def requester_summary
    requester_id ? { id: requester_id, name: requester.try(:name), email: requester.try(:email) } : nil
  end

  def unescaped_status_hash
    { id: status, name: CGI.unescapeHTML(Helpdesk::TicketStatus.translate_status_name(ticket_status, 'name'.freeze)) }
  end

  %i[status priority source urgency impact].each do |method|
    define_method "#{method}_hash" do
      { id: send(method), name: send("#{method}_name") }
    end
  end

  def status_stop_sla_timer
    ticket_status.stop_sla_timer
  end

  def requester_info
    requester.get_info if requester
  end
  end
end
