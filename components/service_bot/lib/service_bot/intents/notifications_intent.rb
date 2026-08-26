module ServiceBot::Intents
  class NotificationsIntent < Intent
    include ServiceBot::Helpers::TicketHelper
    include ServiceBot::Helpers::ApprovalHelper
    def initialize(args)
      super(args)
      @notification_type = args[:notification_type]
      @message = args[:message]
      @object = args[:object]
      @arguments = args[:arguments]
    end

    def construct_response_data
      Sharding.run_on_replica do
        send(@notification_type)
      end
    end

    def template
      case @notification_type.to_sym
      when :ticket_note_requester, :ticket_note_agent
        :ticket_note_notification
      when :ticket_agent_update, :ticket_property_update
        :ticket_card
      else
        "#{@notification_type}_notification".to_sym
      end
    end

    def ticket_status_change
      @response_hash[:values] = ::Ticket::TicketBlueprint.render_as_hash(@object, view: :channel_notification, root: :ticket)
      @response_hash[:translations] = translations([:reply, :add_a_comment, :submit, :more_details])
      @response_hash[:template] = template
    end

    def ticket_agent_update
      build_ticket_response(@object)
    end

    def ticket_property_update
      build_ticket_response(@object)
      @response_hash[:values][:ticket][:status] = @arguments[:status] if @arguments[:status]
      @response_hash[:values][:ticket][:priority] = @arguments[:priority] if @arguments[:priority]
    end

    def ticket_note_requester
      @response_hash[:values] = ::Ticket::NoteBlueprint.render_as_hash(@object, view: :channel_notification, root: :note, meta: {show_private_note: false, show_reply: true})
      @response_hash[:translations] = translations([:comment, :reply, :more_details, :add_a_comment, :submit])
      # single note_type for requester_note_notifications: :comment
      @response_hash[:translations][:note_type] = @response_hash[:translations].delete(:comment)
      @response_hash[:template] = template
    end

    def ticket_note_agent
      agent_reply_privilege = User.current.privilege?(:reply_ticket) || @object.notable.requester_id.eql?(User.current.id)
      agent_private_note_privilege = Account.current.tickets.permissible(User.current).find_by(id: @object.notable_id).present?
      @response_hash[:values] = ::Ticket::NoteBlueprint.render_as_hash(@object, view: :channel_notification, root: :note, meta: {show_private_note: agent_private_note_privilege, show_reply: agent_reply_privilege})
      # note_type can be :reply, :private or :public
      note_type = @arguments[:note_type]
      @response_hash[:translations] = translations(["#{note_type}_note", :reply, :add_private_note, :more_details, :add_a_comment, :private_note_comment, :submit])
      @response_hash[:translations][:note_type] = @response_hash[:translations].delete("#{note_type}_note")
      @response_hash[:template] = template
    end

    def collaborator_approval
      note_action = add_action_button?(@object)
      @response_hash[:values] = Itil::ApprovalBlueprint.render_as_hash(@object, view: :channel_detail, root: :approval, meta: {reply_note: note_action[:reply_note], private_note: note_action[:private_note]})
      @response_hash[:translations] = translations(ServiceBot::Intents::InteractiveActionIntent::APPROVAL_I18N_KEYS, {human_display_id: @object.approvable.human_display_id, status: Itil::Approval.translate_status_by_key(@object.approval_status)&.downcase})
      @response_hash[:template] = :approval_detail
    end
  end
end
