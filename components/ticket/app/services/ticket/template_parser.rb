# frozen_string_literal: true

module Ticket
  class TemplateParser < ::TemplateParser
    private

    def placeholder_hash
      { 'ticket' => item, 'service_desk_name' => current_account.portal_name }
    end
  end
end
