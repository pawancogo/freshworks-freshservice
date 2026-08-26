# frozen_string_literal: true
class LocaleExtractor < Blueprinter::Extractor
  # This class is defined to cover translations when accept-language header is received from UI.
  # Usage eg : field :label, extractor: LocaleExtractor, i18n_path: 'ticket_fields.form_fields'
  # If api_translate is enabled, we translate the field based on the `i18n_path` provided to the extractor options.
  # Use column parameter to customize the key used for translation.
  # eg : field :label, extractor: LocaleExtractor, column: :xxx, i18n_path: 'ticket_fields.form_fields'

  def extract(field, object, _local_options, options = {})
    return object.send(field) if !Current.api_translate?
    translate_field(object, options[:locale_options] || { default: object.send(field) }, options[:column] || :name, options[:i18n_path])
  end

  private

  def translate_field(object, locale_options, column, i18n_path = '')
    i18n_of(i18n_path, object.send(column), locale_options)
  end

  def i18n_of(i18n_path, key, locale_options)
    locale_options[:default] = CGI.unescapeHTML(locale_options[:default]) if locale_options[:default]

    CustomTranslate.by_strategy("#{i18n_path}.#{key}", **locale_options)
  end
end
