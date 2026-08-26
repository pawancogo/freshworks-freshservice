# frozen_string_literal: true

module Articles
  class AttachmentAssociationHandlerV2
    delegate :valid?, :call, to: :handler

    def initialize(params:)
      @params = params
    end

    private

    def handler
      @handler ||= begin
        if private_api?
          Articles::PrivateAttachmentHandler.new(params: @params)
        else
          Articles::PublicAttachmentHandler.new(params: @params)
        end
      end
    end

    def private_api?
      Current.private_api? || Current.private_api?.nil?
    end
  end
end
