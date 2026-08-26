# frozen_string_literal: true

# Stable prefix avoids reserved prefixes (msf/lf) on Itil::ChangeField and Helpdesk::TicketField
# — see Portal::FormFieldHelper#validate_label + Import::CustomField::PREFIX_KEY_FIELDS.
module SafeCustomFieldLabel
  module_function

  PREFIX = 'cf_'.freeze

  def generate
    "#{PREFIX}#{SecureRandom.hex(6)}"
  end
end
