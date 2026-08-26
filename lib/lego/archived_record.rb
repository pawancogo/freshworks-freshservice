# frozen_string_literal: true
module Lego
  class ArchivedRecord
    extend Inherits::Record
    inherits_record_properties
    extend Lego::ArchivedAuth
  end
end
