# frozen_string_literal: true

class EmployeeOnboarding::DynamicSectionTransformer < Blueprinter::Transformer
  def transform(result_hash, object, options = {})
    return if options[:render_dynamic_section] == false || !object.dropdown?
    has_dynamic_sections, sections = object.has_section?, []
    if(has_dynamic_sections)
      section_info = JSON.parse(object.field_options['section_info'])
      fields = object.fields.index_by(&:id)
      section_info.each do |section_info|
        section_fields = fields.values_at(*section_info['sectionFields']).compact
        section_fields_hash = ServiceFormFieldBlueprint.render_as_hash(section_fields, {view: :public_api_show, render_dynamic_section: false})
        sections << {section_shown_for: section_info['sectionChoices'], section_fields: section_fields_hash }
      end
    end
    result_hash.merge!({has_dynamic_sections: has_dynamic_sections, sections: sections})
   end
end
