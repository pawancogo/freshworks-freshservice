# frozen_string_literal: true
module CatalogConcerns
  module ItemFormFieldTranslation
    def translated_label
      return label unless ::MultiLingual::TranslationService.should_translate?
      translation_method = content_field? ? 'translate_content_field_label' : 'translate_field_label'
      translation_context.send(translation_method, self) || label
    end

    def translated_content_field_label
      content_field_label_name = field_options['content_name']
      return content_field_label_name unless ::MultiLingual::TranslationService.should_translate?
      translation_context.translate_field_label(self) || content_field_label_name
    end

    def translated_placeholder
      return placeholder unless ::MultiLingual::TranslationService.should_translate?
      translation_context.translate_field_placeholder(self) || placeholder
    end

    def translate_choice_value(choice_value: value)
      return choice_value unless ::MultiLingual::TranslationService.should_translate?
      translation_context.translate_field_choice(self, choice_value) || choice_value
    end
  end
end
