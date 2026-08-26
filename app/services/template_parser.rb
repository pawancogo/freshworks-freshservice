# frozen_string_literal: true

class TemplateParser < ApplicationService
  # Initializes a new TemplateParser instance.
  #
  # @param item The object for which the template is being parsed.
  # @param [String] content_html The HTML content to be parsed.
  def initialize(item, content_html)
    @item = item
    @content_html = content_html
  end

  # Parses the provided HTML content template and renders it with placeholders replaced.
  #
  # @return [String] The parsed and sanitized HTML content.
  def call
    Helpdesk::HtmlSanitizer.clean(parsed_template)
  end

  private

  attr_reader :item, :content_html

  # Parses the Liquid template with placeholders replaced by relevant values.
  #
  # @return [String] The rendered template.
  def parsed_template
    Liquid::TemplateWrapper.parse(content_html).render(placeholder_hash)
  end

  # Placeholder hash to be implemented in subclasses.
  #
  # This method should be overridden by subclasses to provide a hash of placeholders
  # and their corresponding values for template rendering.
  #
  # @return [Hash] A hash containing placeholders and their values.
  def placeholder_hash
    raise NotImplementedError, 'Subclasses must implement the placeholder_hash method.'
  end
end
