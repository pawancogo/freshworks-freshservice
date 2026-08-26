# frozen_string_literal: true
module RequestedItem
  class AttachmentRequestParams
    PORTAL_TYPES = {
      agent: RequestedItem::AttachmentParams::AgentPortal,
      support: RequestedItem::AttachmentParams::SupportPortal
    }

    def initialize(params: nil, portal_type: nil)
      @params = params
      @type = portal_type
    end

    delegate :attachments, to: :handler

    delegate :cloud_attachments, to: :handler

    private

    def handler
      @_handler ||= PORTAL_TYPES[@type].new(@params)
     end
  end
end
