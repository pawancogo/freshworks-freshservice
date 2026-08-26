# frozen_string_literal: true

module Ticket
  class CommunicationNotesValidation < ApiValidation
    attr_accessor :body, :private, :user_id, :notify_emails, :note_action_type, :communication, :cc_emails, :bcc_emails, :item, :id
    validates :note_action_type, data_type: { rules: String, allow_nil: true }

    def initialize(request_params, item, allow_string_param = false, action_name = nil)
      super(request_params, item, allow_string_param)
      @action_name = action_name
      @item = item
    end
  end
end
