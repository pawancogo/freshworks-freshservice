# frozen_string_literal: true
class FieldLabelExtractor < CustomLocaleExtractor
  # This class is explicitly used in handling translations for field label

  def extract(field, object, _local_options, options = {})
    key = object.public_send(field)
    return i18n_of(options[:i18n_path], key.downcase, { default: key }) if Current.api_translate? && object.custom_label?

    # skip custom field translate if skip_custom_field_translation is true
    return CGI.unescapeHTML(key) if options[:skip_custom_field_translation] && object.custom_translatable?
    super
  end
end
