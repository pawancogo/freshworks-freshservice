# frozen_string_literal: true
module Communication
  module ZoomConstants
    ENDPOINTS = {
      install_token: '/api/v2/oauth/install_token?with=install_url',
      collab_callback: '/api/v2/webhook/zoom/oauth',
      fs_callback: '/integrations/zoom/install',
      create_meeting: '/api/v2/channels/%{channel_id}/meetings'
    }.freeze

    MEETING_TYPE = {
      instant: 'INSTANT'
    }.freeze

    ZOOM_LIVE_MEETINGS_LIMIT = 5
    ZOOM_NON_DELETED_MEETINGS_LIMIT = 50
    ZOOM_MEETING_CREATED_STATUS = 'created'.freeze
    ZOOM_MEETING_STARTED_STATUS = 'started'.freeze
    ZOOM_MEETING_ENDED_STATUS = 'ended'.freeze
    ZOOM_MEETING_DELETED_STATUS = 'deleted'.freeze
    ZOOM_MEETING_CREATE_ACTION = 'create'.freeze
    ZOOM_MEETING_UPDATE_ACTION = 'update'.freeze
    ZOOM_MEETING_DELETE_ACTION = 'delete'.freeze
    ZOOM_CHANNEL_TYPE = 'zoom'.freeze
    MEETINGS_LIMIT_EXCEEDED_CODE = 'meetings_limit_exceeded'.freeze
    LIVE_MEETINGS_LIMIT_EXCEEDED_CODE = 'live_meetings_limit_exceeded'.freeze
    ZOOM_RTS_EVENT_TYPE = 'send'.freeze
    ZOOM_RTS_EVENT_TRACE_ID_PREFIX = 'itom_mim_zoom_'.freeze
    ZOOM_RTS_EVENT_NOTIFICATION_TYPE = 'zoom_meeting_status'.freeze
    ZOOM_RTS_EVENT_CONTEXT_TYPE = 'itom_mim_zoom'.freeze
    ZOOM_RTS_EVENT_TRANSCRIPT_AVAILABLE_TYPE = 'transcript_available'.freeze
    ZOOM_RTS_EVENT_CREATE_TYPE = 'created'.freeze
    ZOOM_RTS_EVENT_UPDATE_TYPE = 'updated'.freeze
    ZOOM_RTS_EVENT_DELETE_TYPE = 'deleted'.freeze
    MEETING_STARTED_EVENT_TYPE = 'MEETING_STARTED'.freeze
    MEETING_ENDED_EVENT_TYPE = 'MEETING_ENDED'.freeze
    RTS_CHANNEL_NAME = 'fs_ticket_update_'.freeze
    COMM_RTS_CHANNEL_NAME = 'fs_tkt_comm_update_'.freeze
    TRANSCRIPT_COUNT_KEY_NAME = 'transcript_count'.freeze
    META_INFO_STATUS_KEY = 'status'.freeze
    RANDOM_HEX_STRING_LENGTH = 4
    TICKET_MODULE_TYPE = 'ticket'.freeze
    MEETING_RESOURCE_TYPE = 'meeting'.freeze
    COMMUNICATION_CHANNEL_META_INFO_TRANSCRIPT_COUNT = 'transcript_count'
    MAX_ZOOM_TRANSCRIPT_COUNT = 5
    MAX_ZOOM_TRANSCRIPT_FILE_SIZE = 10 * 1024 * 1024 # 10 MB in bytes
    MAX_HTTP_REDIRECTS = 5

    # Artifact Processing Worker Constants
    ARTIFACT_PROCESSING_QUEUE = :communication_artifact_processing
    ARTIFACT_PROCESSING_RETRY_COUNT = 3
    TRANSCRIPT_CONTENT_TYPE = 'text/vtt'.freeze
    ATTACHABLE_TYPE_ACCOUNT = 'Account'.freeze
    MILLISECONDS_TO_SECONDS_DIVISOR = 1000
    SECONDS_TO_MILLISECONDS_MULTIPLIER = 1000
    REDIS_KEY_ZOOM_TRANSCRIPT_CREATION = :zoom_transcript_creation_in_process_count
  end
end
