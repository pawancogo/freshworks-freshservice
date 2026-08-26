# frozen_string_literal: true
class ServiceBot::NotificationsWorker < BaseWorker
  sidekiq_options queue: :freshchannel_message

  include ::Ticket::TicketField::TicketStatus
  include ServiceBot::MessageHelper

  def perform(args)
    args.deep_symbolize_keys!
    Account.current.main_portal_from_cache.make_current
    @v2_account = v2_account?(args.dig(:options, :workspace_id))
    push_to_channels(args)
  end

  private

  def push_to_channels(args)
    newrelic_begin_rescue do
      json_response = send(args.delete(:notification_type).to_sym, args.delete(:object_id), args.delete(:options) || {})
      push_response_to_channels(json_response) if json_response && !@v2_account
    end
  end

  def ticket_status_change(ticket_id, options = {})
    ticket = Account.current.tickets.find_by(id: ticket_id)
    return unless ticket
    ticket.requester.make_current
    set_locale
    message =  User.current.agent? ? I18n.t('answer_bot.ticket_status_change',  status: status_name(ticket.status) ) : status_name(ticket.status)
    params = { object: ticket, message: message, workspace_id: options[:workspace_id] }
    @v2_account ? send_v2_ticket_status_change_notification(params) : build_response(:ticket_status_change, ticket, message, ticket.requester_info)
  end

  def ticket_agent_update(ticket_id, options = {})
    ticket = Account.current.tickets.find_by(id: ticket_id)
    return unless ticket
    ticket.responder.make_current
    set_locale
    message = I18n.t('answer_bot.ticket_agent_update', user_name: User.current.first_name(strip: true))
    params = { ticket: ticket, message: message, workspace_id: options[:workspace_id] }
    @v2_account ? send_v2_ticket_update_notification(params) : build_response(:ticket_agent_update, ticket, message, ticket.responder.get_info)
  end

  def ticket_property_update(ticket_id, options = {})
    ticket = Account.current.tickets.find_by(id: ticket_id)
    return unless ticket
    ticket.responder.make_current
    set_locale
    update_property , transition_states = construct_property_message(options[:properties])
    message = I18n.t('answer_bot.ticket_property_update',  event_performer: options[:event_performer], properties: update_property )
    params = {  ticket: ticket, message: message, arguments: transition_states, workspace_id: options[:workspace_id] }
    @v2_account ? send_v2_ticket_update_notification(params) : build_response(:ticket_property_update, ticket, message, ticket.responder.get_info, transition_states)
  end

  def construct_property_message(ticket_properties)
    ticket_properties.delete_if { |_key, value| value.nil? }
    title_message = ticket_properties.keys.map { |key| I18n.t("answer_bot.templates.#{key.to_s}") }.to_sentence
    property_update_hash = {}
    property_update_hash[:status] = I18n.t('answer_bot.ticket_property_transition',  previous_state: status_name(ticket_properties[:status].first), current_state: status_name(ticket_properties[:status].last) ) if ticket_properties.key?(:status)
    property_update_hash[:priority] = I18n.t('answer_bot.ticket_property_transition',  previous_state: TicketConstants.translate_priority_name(ticket_properties[:priority].first), current_state: TicketConstants.translate_priority_name(ticket_properties[:priority].last) ) if ticket_properties.key?(:priority)
    return title_message , property_update_hash
  end

  def status_name(status_id)
    @ticket_status ||= Helpdesk::TicketStatus.status_names_from_cache(Account.current).to_h
    @ticket_status[status_id]
  end

  def ticket_note_requester(note_id, options = {})
    note = Account.current.notes.find_by(id: note_id)
    ticket = note&.notable
    return unless ticket
    ticket.requester.make_current
    set_locale
    message = I18n.t('answer_bot.ticket_note_requester', user_name: note.user.first_name(strip: true))
    params = { object: note, message: message, workspace_id: options[:workspace_id] }
    @v2_account ? send_v2_ticket_note_notification(params) : build_response(:ticket_note_requester, note, message, ticket.requester_info)
  end

  def ticket_note_agent(note_id, options = {})
    note = Account.current.notes.find_by(id: note_id)
    ticket = note&.notable
    return unless ticket && options[:user_id]
    Account.current.users.find_by(id: options[:user_id]).make_current
    set_locale
    # note_type can be :reply, :private or :public
    note_type = note_source(note)
    message = I18n.t("answer_bot.ticket_note_#{note_type}", user_name: note.user.first_name(strip: true))
    params = { object: note, message: message, arguments: {note_type: note_type}, workspace_id: options[:workspace_id] }
    @v2_account ? send_v2_ticket_note_notification(params) : build_response(:ticket_note_agent, note, message, User.current.get_info, { note_type: note_type})
  end

  def note_source(note)
    if note.email?
      :reply
    elsif note.note?
      note.private_note? ? :private : (note.incoming ? :reply : :public)
    end
  end

  def collaborator_approval(approval_id, options = {})
    approval = Account.current.approvals_writes_to_service? ? approval_from_service(approval_id) : approval_from_db(approval_id)
    approvable = approval&.approvable
    return unless approvable
    metrics_action_id = approvable.is_a?(Helpdesk::Ticket) ? :sr_approval : :change_approval
    track_approval_metrics(metrics_action_id)
    approver_id = options[:approver_id]
    approver = Account.current.users.find_by(id: approver_id).make_current
    set_locale
    message = I18n.t('answer_bot.collaborator_approval', approval_requester_name: approval.user.first_name(strip: true))
    params = {approval: approval, approver: approver, message: message, workspace_id: options[:workspace_id]}
    @v2_account ? send_v2_approval_notification(params) : build_response(:collaborator_approval, approval, message, approver.email)
  end

  def ticket_survey(user_id, options = {})
    set_current_user({ current_user_id: user_id })
    set_locale
    ServiceBot::Msteams::Notifications::TicketSurveyIframeNotification.new(options).call
  end

  def build_response(notification_type, object, message, requester_info, arguments = nil)
    intent = ServiceBot::IntentFactory.build(:notification, {notification_type: notification_type, object: object, message: message, arguments: arguments})
    response_data = intent.build_response
    message = ServiceBot::ChannelMessage.new(message_params(requester_info))
    message.add_response_data(response_data)
    ServiceBot::MessageBlueprint.render_as_hash(message, view: message.blueprint_view).to_json
  end

  def message_params(receiver_email)
    {
        client: {
            accountId: Account.current.id,
            channelId: channel_id
        },
        appUser: {
            profile: {
                profileUniqueId: receiver_email
            }
        },
        channelType: 'MS_TEAMS'
    }
  end

  # Check if msteams account is installed with v2 version
  def v2_account?(tenant_id = nil)
    ServiceBot::Msteams::CurrentTenant.new(tenant_id: tenant_id).msteams_v2_account?
  end

  def send_v2_ticket_status_change_notification(params)
    ServiceBot::Msteams::Notifications::TicketStatusChangeNotification.new(params).call
  end

  def send_v2_ticket_update_notification(params)
    ServiceBot::Msteams::Notifications::TicketUpdateNotification.new(params).call
  end

  def send_v2_ticket_note_notification(params)
    ServiceBot::Msteams::Notifications::TicketNoteNotification.new(params).call
  end

  def send_v2_approval_notification(params)
    ServiceBot::Msteams::Notifications::ApprovalNotification.new(params: params).call
  end

  def channel_id
    @_channel_id ||= Account.current.installed_app_data(:msteams).configs[:inputs][:channel_id]
  end

  def track_approval_metrics(metrics_action_id)
    VirtualAgent::Metrics.new(type: metrics_action_id, params: nil, source: :ms_teams).call
  end

  def set_locale
    @v2_account && Helpdesk::Utils::LocaleMethods.set_locale
  end

  def approval_from_db(approval_id)
    Account.current.approvals.by_service_id_or_id(id: approval_id).first
  end

  def approval_from_service(approval_id)
    params = {
              scopes: [ { name: 'by_product_id_or_id', arguments: { id: approval_id } } ]
            }
    approval_resp = ::Approval::ApprovalActionService.call(params: params, action: :filter_single_approval).response
    approval_resp[:approval].present? ? ::Approval::Record::Base.call(response: approval_resp[:approval]) : nil
  end
end
