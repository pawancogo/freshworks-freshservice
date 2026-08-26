# frozen_string_literal: true

if Rails.env.test?
  RSpecJUnitFormatter.class_eval do
    private

    # Force UTF-8 encoding while replacing any invalid or undefined binary characters (e.g., from PDF data)
    # This prevents Encoding::UndefinedConversionError when non-UTF-8 binary data (ASCII-8BIT) like "\xE2" is encountered
    def escape(text)
      text.to_s.encode(Encoding::UTF_8, invalid: :replace, undef: :replace, replace: '?').gsub(RSpecJUnitFormatter::ILLEGAL_REGEXP, RSpecJUnitFormatter::ILLEGAL_REPLACEMENT).gsub(RSpecJUnitFormatter::DISCOURAGED_REGEXP, RSpecJUnitFormatter::DISCOURAGED_REPLACEMENTS)
    end
  end
end
