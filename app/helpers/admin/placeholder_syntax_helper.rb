# frozen_string_literal: true
module Admin
  module PlaceholderSyntaxHelper
    def check_for_placeholder_syntax(content) # to check if placeholer brackets are missed at end either single or double based on how Liquid::Template parses
      errors_in_placeholder = []
      contents = content.split(Liquid::TemplateParser)
      index = 0
      while index < contents.length
        value = contents[index]
        if value.start_with?('{{') && !value.ends_with?('}}')
          if value == '{{'
            errors_in_placeholder << ((index != contents.length - 1) ? (contents[index + 1].gsub(/[{\u00A0]/, ' ').strip.split(' ')[0] || ' ') : ' ')
          else
            errors_in_placeholder << nested_error(value)
          end
        end
        index += 1
      end
      errors_in_placeholder.uniq!
      return errors_in_placeholder
    end

    def nested_error(value)
      check_within_nested = value.split('{')
      get_length = check_within_nested.length
      (check_within_nested[get_length - 1].gsub(/[}\u00A0]/, ' ').strip.split(' ')[0] || ' ')
    end
  end
end
