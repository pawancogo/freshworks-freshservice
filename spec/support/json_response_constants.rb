# frozen_string_literal: true

module JsonResponseConstants
  # Standard Content-Type for JSON API responses (Rack / ActionDispatch default with charset).
  # Used by FS-363080 converted request specs only; other specs keep the literal inline.
  JSON_UTF8_CONTENT_TYPE = 'application/json; charset=utf-8'
end
