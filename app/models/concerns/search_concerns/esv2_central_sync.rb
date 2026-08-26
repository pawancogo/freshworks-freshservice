# frozen_string_literal: true
module SearchConcerns
  module Esv2CentralSync
    extend ActiveSupport::Concern

    included do
      after_commit :generate_event_uuid, if: -> { (respond_to?(:ticket) || is_a?(Helpdesk::Ticket)) }
    end

    def send_to_esv2_and_central(force_count_write = false)
      self.event_uuid ||= generate_event_id
      send_to_esv2(force_count_write)
      push_to_central_v2
    end

    private

    def generate_event_uuid
      entity = respond_to?(:ticket) ? ticket : self
      entity.event_uuid ||= generate_event_id
    end
  end
end
