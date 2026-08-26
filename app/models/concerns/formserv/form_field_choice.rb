# frozen_string_literal: true
module Formserv
  module FormFieldChoice
	extend ActiveSupport::Concern

	included do
		extend Stores::FieldChoice
  		stores_field_choice
  		def value=(value)
			super(RailsFullSanitizer.sanitize(value))
		end
  end
  end
end
