module Helpdesk::ProcessByMessageId
  include Redis::RedisKeys
  include Redis::OthersRedis
   
MESSAGE_ID_REGEX = /<+([^>]+)/

  def message_id
    @message_id ||= begin
      if params[:message_id].present? && params[:message_id] =~ /#{MESSAGE_ID_REGEX}/i
        $1
      elsif params[:headers] =~ /^message-id:\s{1,}#{MESSAGE_ID_REGEX}/i
        $1
      elsif params[:headers] =~ /^x-ms-tnef-correlator:\s{1,}#{MESSAGE_ID_REGEX}/i
        $1
      elsif params[:headers] =~ /message-id:\s{1,}#{MESSAGE_ID_REGEX}/i
        Rails.logger.debug "Message-id match found in the middle of header text - #{$1}"
        $1
      end
    end
  end

  def zendesk_email
    (message_id =~ /@zendesk.com/ and in_reply_to =~ /@zendesk.com/) ? in_reply_to : nil
  end

  def set_ticket_id_with_message_id(account, ticket_key, ticket_list, workspace_id: nil, latest_msg_id: nil, acc_level_thread: false)
    latest_msg_id ||= zendesk_email || message_id
    WorkspaceStrategies::Helpers::EmailTicket.fetch(:set_ticket_value_for_message_id, account: account, ticket_key: ticket_key, ticket_list: ticket_list, latest_msg_id: latest_msg_id, workspace_id: workspace_id, acc_level_thread: acc_level_thread)
  end

  def in_reply_to
   if params[:in_reply_to].present? && params[:in_reply_to] =~ /#{MESSAGE_ID_REGEX}/i
     $1 if valid_message_id?($1)
   elsif params[:headers] =~ /in-reply-to:\s{1,}#{MESSAGE_ID_REGEX}/i
      $1 if valid_message_id?($1)
    end
  end

  private
    # Example format for redis mapping:
    #   {"workspace_id": "t1,t2,t2:m1"}, {"default": "t1:m1"}
    #
    # - t1, t2: Ticket IDs (e.g., 12345, 67890)
    # - t2:m1: Ticket ID t2 is associated with message ID m1
    #
    # Entries are comma-separated. Some entries may be just ticket IDs, while others may be in the form ticket_id:message_id.
    def tickets_from_headers(from_email, account, workspace_id)
      reply_to = in_reply_to
      all_keys = references
      all_keys << reply_to if reply_to
      return nil if all_keys.blank?
      all_keys = all_keys.reverse unless Account.current.esm_ws_email_collab_v1?
      all_keys.each do |ticket_key|
        ticket_ids, acc_level_thread = Ticket::EmailTicketHelper.get_ws_ticket_ids_and_level_from_redis(account, ticket_key, workspace_id.to_s)
        next if ticket_ids.blank?
        all_tickets = account.tickets.where(display_id: ticket_ids)
        next if all_tickets.blank?
        set_ticket_id_with_message_id(account, ticket_key, ticket_ids, workspace_id: workspace_id, acc_level_thread: acc_level_thread)
        return all_tickets
      end
      nil
    end

    def references
      email_references = params[:references].present? ? scan_quoted_message_ids(params[:references]) : (get_references || [])
      get_valid_message_ids(email_references)
    end

    def get_references
      headers = params[:headers]
      reference_text = ""
      headers.gsub("\r\n", "\n").split("\n").each do |line| 
        break if (reference_text.present? && line =~ /(.+): /)
        reference_text << ($1 || line) if line =~ /^references:\s{1,}(.+)/i or reference_text.present?
      end
      scan_quoted_message_ids(reference_text) if reference_text.present?
    end

    def scan_quoted_message_ids(text)
      text.squish.scan(/#{MESSAGE_ID_REGEX}/).flatten
    end

    def get_valid_message_ids(message_id_array)
      message_id_array.map do |msg_id|
        msg_id if valid_message_id?(msg_id)
      end.compact
    end

    def valid_message_id?(msg_id)
      return msg_id.present? && ( !(msg_id.strip.downcase == "null" || msg_id.strip.downcase == "nil") )
    end

end