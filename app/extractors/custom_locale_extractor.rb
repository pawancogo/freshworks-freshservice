# frozen_string_literal: true
class CustomLocaleExtractor < MspLocaleExtractor
  # This class is explicitly used for handling Custom Translations for attributes based on certain conditions.
  # To use this, define a `custom_translatable?` method in the model which checks if the object needs Custom Translation based on custom checks.

  def extract(field, object, _local_options, options = {})
    return object.public_send(field) if !Current.api_translate?
    return CustomTranslate.unescaped_label(object.send(field)) if object.custom_translatable?
    translate_field(object, options[:locale_options] || { default: object.send(field) }, options[:column] || :name, options[:i18n_path])
  end
end
