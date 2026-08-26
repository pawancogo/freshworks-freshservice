# frozen_string_literal: true
module Formserv
  module Form
	extend ActiveSupport::Concern

	# CUSTOM_DB_COLUMNS - can be customized at the form level

	CUSTOM_FIELDS_SUPPORTED = [
	    :custom_text,
	    :custom_dropdown,
	    :custom_email,
	    :custom_checkbox,
	    :custom_paragraph,
	    :custom_date_time,
	    :custom_number,
	    :custom_decimal,
	    :custom_big_number,
	    :custom_url,
	    :custom_static_rich_text
 	].freeze

	CUSTOM_METADATA_VALUES = {}

	FORM_OPTIONS = {
	    unique_attributes: 'name, label'
	}.freeze

	included do
		belongs_to_account
	end
  end
end
