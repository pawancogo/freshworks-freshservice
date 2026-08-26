# frozen_string_literal: true
module Communication
  module Constants
    CHANNEL_HANDLERS = {
      'email' => {
        'create' => 'Communication::Channels::Email::EmailCommunicationService'
      },
      'zoom' => {
        'create' => 'Communication::Channels::Zoom::CreateMeetingService'
      }
    }.deep_freeze

    NOTIFIER_TYPES_BY_ID = {
      1 => 'agent',
      2 => 'requester',
      3 => 'agent_group',
      4 => 'requester_group',
      5 => 'email'
    }.deep_freeze

    NOTIFIER_TYPES_BY_NAME = NOTIFIER_TYPES_BY_ID.invert.deep_freeze

    CONTROLLER_INDEX_ATTRIBUTES = %i[channel_type module_type module_id].freeze

    CONTROLLER_CREATE_ATTRIBUTES = %i[
       sender_id sender_email notifiers channels attachments shared_attachments message subject object_id object_type channel_type
    ].freeze

    COMMUNICATION_CREATE_PARAMS = %i[sender_id sender_email subject object_id object_type]

    NOTIFIER_CREATE_ATTRIBUTES = %w[id type address].freeze
    CHANNEL_CREATE_ATTRIBUTES = %w[notifiers channel_type].freeze

    BLUEPRINTER_VIEW_MAP = {
      email: {
        index: :email_index,
        preview: :email_create,
        show: :email_show_or_create,
        create: :email_create,
      },
      zoom: {
        index: :zoom_index,
        show: :zoom_show
      }
    }.deep_freeze

    BLUEPRINTER_PUBLIC_VIEW_MAP = {
      email: {
        index: :email_index_public,
        show: :email_show_or_create_public
      },
      zoom: {
        index: :zoom_public,
        show: :zoom_public
      }
    }.deep_freeze

    TICKETS_MODULE_TYPE = 'tickets'.freeze
    VALID_MODULES = [TICKETS_MODULE_TYPE].freeze

    MAX_COMMUNICATIONS_COUNT = 100

    EMAIL_CHANNEL_TYPE = 'email'.freeze

    MAX_NOTIFIERS = 25

    extend self

    # using object_display_id to avoid clash with kernel#object_id
    def object_communication_paths(account_id:, workspace_id:, object_display_id:, object_type:)
      "#{workspace_path(account_id: account_id, workspace_id: workspace_id)}#{object_type}/#{object_display_id}/"
    end

    def workspace_path(account_id:, workspace_id:)
      "#{account_prefix(account_id: account_id)}#{workspace_id}/"
    end

    def object_path(account_id:, workspace_id:, object_type:, object_display_id:, id:)
      obj_comms_path = object_communication_paths(account_id: account_id, workspace_id: workspace_id, object_display_id: object_display_id, object_type: object_type)
      "#{obj_comms_path}comm/#{id}/msg.json"
    end

    def account_prefix(account_id:)
      "#{account_id}/"
    end
  end
end
