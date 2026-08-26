# frozen_string_literal: true

module FormFieldsScopeConcern
  extend ActiveSupport::Concern

  FIELD_ENABLED = true

  included do
    default_scope { where(active: FIELD_ENABLED) }
    scope :include_inactive, -> { unscope(where: :active) }
  end
end
