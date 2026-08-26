# frozen_string_literal: true

module Communication
  module ActivityTransformer
    private

    # Constants for payload types related to communication activities.
    COMMUNICATION_PAYLOAD_TYPES = %w(communication_create communication_update).freeze

    private_constant :COMMUNICATION_PAYLOAD_TYPES

    # Transforms a communication activity.
    #
    # @param activity [Hash] The activity data.
    # @return [Hash] The transformed activity data.
    def communications_activity_transformer(activity)
      actor = transform_actor(activity)
      safe_send(activity.dig(:payload_type), actor, activity)
    end

    # Transforms a communication creation activity.
    #
    # @param actor [Hash] The actor performing the activity.
    # @param activity [Hash] The activity data.
    # @return [Hash] The transformed activity data.
    def communication_create(actor, activity)
      activity_properties = activity.dig(:content, :properties)
      channel_communications = activity_properties.dig(:channel_communications)&.first
      case channel_communications.dig(:channel_type, :name)
      when 'email'
        # We need to truncate the subject to display 50 characters.
        # We're providing the separator option to truncate the by identifying spaces so that they provide some meaning.
        #
        # Example with separator
        # 'Once upon a time in a world far far away'.truncate(10, separator: ' ') => "Once..."
        #
        # Example without separator
        # 'Once upon a time in a world far far away'.truncate(10)  => "Once up..."
        email_subject = activity_properties.dig(:subject).truncate(50, separator: ' ')
        if Account.current.features_included?(:major_incident) && Account.current.communications.exists?(id: activity_properties.dig(:id))
          email_link = generate_email_link(email_subject, activity_properties.dig(:id))
          content = I18n.t('ticket_activities.communications.email.create', email_subject: email_link, names: get_names(channel_communications.dig(:notifiers)))
        else
          content = I18n.t('ticket_activities.communications.email.create', email_subject: email_subject, names: get_names(channel_communications.dig(:notifiers)))
        end
      when 'zoom'
        meeting_id = channel_communications.dig(:meta_info, :meeting_id)
        content = I18n.t('ticket_activities.communications.zoom.create', meeting_id: meeting_id)
      end
      { content: content, sub_contents: nil, actor: actor }
    end

    # Transforms a communication update activity.
    #
    # @param actor [Hash] The actor performing the activity.
    # @param activity [Hash] The activity data.
    # @return [Hash] The transformed activity data.
    def communication_update(actor, activity)
      activity_properties = activity.dig(:content, :properties)
      channel_communications = activity_properties.dig(:channel_communications)[0]
      if channel_communications.dig(:channel_type, :name).eql? 'zoom'
        meeting_id = channel_communications.dig(:meta_info, :meeting_id)
        content = I18n.t("ticket_activities.communications.zoom.#{channel_communications.dig(:meta_info, :status)}", meeting_id: meeting_id)
      end
      { content: content, sub_contents: nil, actor: actor }
    end

    # Generates a link to an email communication.
    #
    # @param email_subject [String] The subject of the email.
    # @param communication_id [Integer] The ID of the communication.
    # @return [String] The generated link.
    def generate_email_link(email_subject, communication_id)
      generate_link(
        type: :email_communications,
        email_subject: email_subject,
        id: communication_id
      )
    end

    # Gets names of notifiers involved in the email communication.
    #
    # @param notifiers [Array] An array of notifiers.
    # @return [String] Comma-separated names of notifiers.
    def get_names(notifiers)
      names = []
      notifiers[0..1].each do |notifier|
        if notifier.dig(:type, :name).eql? 'email'
          names << notifier.dig(:address)
        else
          names << send("get_#{notifier.dig(:type, :name)}_name", notifier.dig(:id))
        end
      end
      names = names.join(', ')
      names = names + " #{I18n.t('ticket_activities.communications.more_users', count: notifiers.size - 2)}" if notifiers.size > 2
      names
    end

    # Gets the name of an agent by ID.
    #
    # @param id [Integer] The ID of the agent.
    # @return [String] The name of the agent. Returns the user's name from DB if present, else returns as Forgotten User if the user doesn't exist.
    #                  We delete users from DB when the haven't performed any actions in FS.
    def get_agent_name(id)
      Account.current.users.find_by(id: id)&.name || I18n.t('ticket_activities.forgotten_user')
    end

    # Gets the name of a requester by ID.
    #
    # @param id [Integer] The ID of the requester.
    # @return [String] The name of the requester.
    def get_requester_name(id)
      get_agent_name(id)
    end

    # Gets the name of an agent group by ID.
    #
    # @param id [Integer] The ID of the agent group.
    # @return [String] The name of the agent group.
    def get_agent_group_name(id)
      Account.current.groups_from_cache.detect { |group| group.id == id }&.name || I18n.t('ticket_activities.forgotten_group')
    end

    # Gets the name of a requester group by ID.
    #
    # @param id [Integer] The ID of the requester group.
    # @return [String] The name of the requester group.
    def get_requester_group_name(id)
      Account.current.requester_groups.find_by(id: id)&.name || I18n.t('ticket_activities.forgotten_group')
    end
  end
end
