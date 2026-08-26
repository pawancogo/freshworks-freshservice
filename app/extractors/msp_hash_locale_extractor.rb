# frozen_string_literal: true
class MspHashLocaleExtractor < HashLocaleExtractor
  include MspContentChange
  # This class is defined to cover translations when object is passed as a hash to blueprinter and we need to handle cases for MSP entities.
  # Usage eg : field :label, extractor: MspHashLocaleExtractor

  MSP_ENTITIES = %w(requester department).freeze

  private

  def translate_field(object, locale_options, column, i18n_path = 'en')
    key = object[column].underscore.parameterize('_').downcase
    return object[column] if key.empty?
    key = msp_content(key) if MSP_ENTITIES.include?(key)

    i18n_of(i18n_path, key, locale_options)
  end
end
