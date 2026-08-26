# frozen_string_literal: true

class Support::Tickets::AddPeopleService < Support::ApplicationService
  include ::Helpdesk::Permission::Ticket
  attr_reader :params, :removed_emails, :added_emails
  def initialize(ticket:, params:)
    @ticket = ticket
    @params = params
    @dropped_emails = ''
    @removed_emails = []
    @added_emails = []
  end

  # ERM cleanup, rewrite as add_cc && add_sharer_information
  def call
    add_cc && add_sharer_information
  end

  def dropped_emails
    @dropped_emails
  end

  def dropped_emails_list
    @dropped_emails.to_s.split(',')
  end

  def added_sharers
    @added_sharers ||= begin
      if current_account.ticket_sharing_department_search?
        current_account.users.joins(:departments).where(id: passed_sharers_to_add, itil_departments: { id: current_user.departments&.ids}).ids.uniq
      else
        passed_sharers_to_add
      end
    end
  end

  private

  # TODO: Refactor
  def add_cc
    old_cc_hash ||= @ticket.cc_email_hash.dup
    cc_params = params[:helpdesk_ticket][:cc_email][:cc_emails].downcase.split(/,/)
    return nil if cc_params.length > TicketConstants.max_email_count
    @ticket.cc_email = @ticket.cc_email_hash
    if !current_user.agent?
      new_emails      = new_emails_from_reply_cc(cc_params)
      parsed_emails   = permissible_user_emails(new_emails)
      @dropped_emails = parsed_emails[:dropped_emails]
    end
    @ticket.cc_email[:cc_emails] = (cc_params - @dropped_emails.to_s.split(",")).delete_if { |x| !valid_email?(x) }
    update_reply_cc @ticket.cc_email, old_cc_hash
    @ticket.save
  end

  def update_reply_cc(cc_hash, old_cc_hash)
    if cc_hash[:reply_cc]
      @removed_emails = cc_hash[:reply_cc] - cc_hash[:cc_emails]
      @added_emails = cc_hash[:cc_emails] - old_cc_hash[:cc_emails]
      cc_hash[:reply_cc] = cc_hash[:reply_cc] - @removed_emails + @added_emails
    else
      cc_hash[:reply_cc] = cc_hash[:cc_emails]
    end
  end

  def new_emails_from_reply_cc(cc_emails)
    cc_emails - fetch_valid_emails(@ticket.cc_email[:reply_cc])
  end

  def add_sharer_information
    return true if params[:helpdesk_ticket][:sharer_ids].blank?

    restricted_sharers = []
    added_sharers.each do |sharer_id|
      sharer = current_account.users.find(sharer_id)
      if current_account.account_additional_settings.additional_settings[:ticket_sharing_restricted_group_or_workspace] || restricted_entity_access(sharer)
        @ticket.sharer_subscriptions.create(user_id: sharer_id)
      else
        restricted_sharers << sharer_id
      end
    end
    @added_sharers -= restricted_sharers
    user_emails = @ticket.shared_users.where(id: @added_sharers).pluck(:email)
    Ticket::AddCcEmail.new(user_emails, @ticket, [:cc_emails, :reply_cc]).call
    notify_sharers_via_email
    true
  end

  def restricted_entity_access(user)
    user.ticket_group_access?(@ticket) && user.object_workspace_access?(@ticket)
  end

  def passed_sharers_to_add
    passed_sharer_ids - @ticket.sharer_subscriptions.pluck(:user_id)
  end

  def passed_sharer_ids
    params[:helpdesk_ticket][:sharer_ids].to_s.split(',').map(&:strip).map(&:to_i)
  end

  def notify_sharers_via_email
    Helpdesk::TicketNotifier.send_with_sidekiq(:send_sharer_email, ticket_id: @ticket.id, user_id: User.current.id, shared_user_ids: added_sharers) if added_sharers.present?
  end
end
