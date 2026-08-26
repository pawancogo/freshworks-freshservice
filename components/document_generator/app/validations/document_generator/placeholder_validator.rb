# frozen_string_literal: true

module DocumentGenerator
  class PlaceholderValidator
    include DocTemplate::Constants

    def validate_placeholders(placeholders)
      errors = {}
      errors[:placeholders_limit_exceeded] = nil if validate_placeholder_limits(placeholders)
      placeholders.each do |placeholder|
        placeholder_errors = validate_single_placeholder(placeholder)
        placeholder_errors.each do |error|
          (errors[error] ||= []) << placeholder
        end
      end

      return Result.failure(errors.map { |code, details| Result::Error.new(code:, details:) }) if errors.present?
      Result.success(placeholders)
    end

    private

    def validate_single_placeholder(placeholder)
      text = extract_inner_placeholder_text(placeholder)
      errors = []
      errors << :placeholder_character_limit_exceeded if invalid_placeholder_length?(text)
      errors << :invalid_characters if invalid_placeholder_characters?(text)
      errors.compact
    end

    def validate_placeholder_limits(placeholders)
      placeholders.size > PLACEHOLDER_MAX_COUNT || placeholders.size < PLACEHOLDER_MIN_COUNT
    end

    def extract_inner_placeholder_text(placeholder)
      # regex capture group to extract text inside double curly braces
      match = placeholder.match(EXTRACT_PLACEHOLDER_REGEX)
      match ? match[1] : placeholder
    end

    def invalid_placeholder_length?(text)
      text.length > PLACEHOLDER_MAX_LENGTH || text.length < PLACEHOLDER_MIN_LENGTH
    end

    def invalid_placeholder_characters?(text)
      text.match?(INVALID_PLACEHOLDER_CHARS_REGEX)
    end
  end
end
