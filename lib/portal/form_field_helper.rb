module Portal::FormFieldHelper
  def dropdown_selected(dropdown_values, selected_value)
    selected_text = ""
    dropdown_values.each do |i|
      if (i[1] == selected_value)
         selected_text = i[0]
         break
      end
    end
    selected_text
  end

  def validate_label
    field_prefix = Import::CustomField::PREFIX_KEY_FIELDS.values.map { |prefix| prefix.gsub('_', '') }
    errors.add(:base, I18n.t("js_translations.msf_prefix_message", prefix_used: field_prefix.uniq)) if label.present? && field_prefix && label.downcase.start_with?(*field_prefix)
  end
end
