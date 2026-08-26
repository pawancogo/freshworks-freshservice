# frozen_string_literal: true

class Ticket::BulkTicketActions < BaseWorker
  include Helpdesk::TagMethods

  sidekiq_options queue: :ticket_bulk_closure

  def perform(args)
    begin
    RequestStore.store[:bulk_tag_update] = true
    args = args.deep_symbolize_keys
    return if args[:ticket_ids].blank?
    @ticket_params = args[:ticket_params]
    @tags = args[:tags]
    set_current_user(args)
    items = load_items_for_update(args[:ticket_ids])
    I18n.locale = (User.current and User.current.language) ? User.current.language : Account.current.language
    closed_status = ::Ticket::TicketField::TicketStatus::CLOSED
    resolved_status = ::Ticket::TicketField::TicketStatus::RESOLVED
    items.find_each(batch_size: 30) do |ticket|
      begin
        ticket.skip_closure_rules = true
        is_closed_ticket = false
        @ticket_params.each do |key, value|
          if key.eql?(:status) && ((value.eql?(closed_status.to_s) && !ticket.status.eql?(closed_status)) || (value.eql?(resolved_status.to_s) && !ticket.status.eql?(resolved_status)))
            if value.eql?(closed_status.to_s)
              RequestStore.store[:ticket_bulk_closure] = true
              is_closed_ticket = true
            end
          end
          ticket.safe_send("#{key}=", value)  if value.present? || key.eql?(:sub_category) || key.eql?(:item_category)
        end
        if @tags
          tag_changes = update_tags(@tags, false, ticket)
          ticket.add_to_model_changes(tag_changes.select { |key| tag_changes[key].present? })
        end
        if ticket.save! && is_closed_ticket
          RequestStore.store[:ticket_bulk_closure] = false
          Helpdesk::Services::CloseTicket.new(ticket, args[:disable_notification], args[:action]).do
        end
      rescue => e
        NewRelic::Agent.notice_error(e)
      ensure
        RequestStore.store[:ticket_bulk_closure] = false
      end
    end
    process_tag_callbacks(@tags) if @tags.present?
    enqueue_replies(args) if args[:bulk_reply] && User.current.privilege?(:reply_ticket)
    ensure
      RequestStore.store[:bulk_tag_update] = false
    end
  end

  def load_items_for_update(ticket_ids)
      includes =  [ :requester,
                    :email_config,
                    :ticket_states,
                    {:group => [:business_calendar] },
                    :integrated_resources,
                    :responder,
                    :itil_ticket,
                    { :flexifield => [:flexifield_def] },
                    { :schema_less_ticket => [:sla_policy] },
                    :ticket_status
                    ]
      includes.concat([:subscriptions]) if @ticket_params && @ticket_params[:status]
      includes.concat([:tags, :tag_uses]) if @tags
    Account.current.tickets.includes(includes).where(display_id: ticket_ids) 
  end

  def enqueue_replies(args)
    reply_params = args[:reply_params]
    reply_params[:ticket_ids] = args[:ticket_ids]
    SidekiqWorker.enqueue(Workers::BulkReplyToTickets, reply_params)
  end

  def process_tag_callbacks(tag_names)
    tags = Account.current.tags.where(name: tag_names)
    tags.each do |tag|
      tag.update(tag_uses_count: tag.tag_uses.size)
    end
    Account.current.workspaces.each { |workspace| workspace.clear_tags_from_cache }
  end
end
