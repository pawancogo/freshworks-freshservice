# frozen_string_literal: true

module Itil
  module Template
  extend ActiveSupport::Concern
  include SanitizeSerializeValues

  PARENT_TEMPLATES = { ticket: 1, change: 2, onboarding: 3, offboarding: 4 }.freeze

  included do
    self.table_name = :form_templates    
    self.primary_key = :id

    belongs_to_account

    serialize :template_data, Hash
  end
  end
end
