# frozen_string_literal: true
class HashLocaleExtractor < LocaleExtractor
  # This class is defined to cover translations when object is passed as a hash to blueprinter.
  # Usage eg : field :label, extractor: HashLocaleExtractor

  def extract(field, object, _local_options, options = {})
    return object[field] if !Current.api_translate?
    return CustomTranslate.unescaped_label(object[field]) unless object[:default]
    translate_field(object, options[:locale_options] || { default: object[field] }, options[:column] || :name, options[:i18n_path])
  end

  private

  def translate_field(object, locale_options, column, i18n_path = 'en')
    key = object[column].underscore.parameterize('_').downcase

    i18n_of(i18n_path, key, locale_options)
  end
end
