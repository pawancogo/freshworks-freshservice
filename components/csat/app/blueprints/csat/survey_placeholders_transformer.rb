# frozen_string_literal: true
module Csat
  class SurveyPlaceholdersTransformer < Blueprinter::Transformer
    def transform(result_hash, object, options = {})
      return if options[:placeholders].blank?
      place_holder_object = options[:ticket] || object
      render_hash = { 'service_desk_name_source' => { entity: place_holder_object } }
      render_hash.merge!(options[:scheduled] ? scheduled_placeholder_hash(place_holder_object) : { 'ticket' => options[:ticket], 'approval' => options[:ticket]&.get_final_approval })
      result_hash[:placeholders] = options[:placeholders].index_with { |placeholder| Liquid::TemplateWrapper.parse(placeholder).render(render_hash) }
    end

    private

    def scheduled_placeholder_hash(contact)
      yes = I18n.t('js_translations.text_yes')
      no = I18n.t('js_translations.text_no')
      {
        'contact' => contact,
        'department_names' => contact.get_department_names&.join(','),
        'vip_user' => contact.vip_user ? yes : no,
        'department_head' => contact.department_head ? yes : no,
        'change_department_head' => contact.change_department_head ? yes : no,
        'time_format' => contact.time_format,
        'location_id' => contact.get_location_name,
        'language' => Language.by_code(contact.language)&.name
      }
    end
  end
end
