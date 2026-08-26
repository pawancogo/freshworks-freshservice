# frozen_string_literal: true
class MspLocaleExtractor < LocaleExtractor
  include MspContentChange
  # This class extends the base locale class LocaleExtractor to handle for MSP usecases alone.
  # Uasge eg : field :label, extractor: MspLocaleExtractor, i18n_path: 'ticket_fields.form_fields'
  # define corresponding "_msp" key in locale file under the specified i18n_path for keys specific to MSP.

  MSP_ENTITIES = %w(requester department).freeze

  private

  def translate_field(object, locale_options, column, i18n_path = 'en')
    key = object.send(column)
    key = msp_content(key) if MSP_ENTITIES.include?(key)
    i18n_of(i18n_path, key, locale_options)
  end
end
