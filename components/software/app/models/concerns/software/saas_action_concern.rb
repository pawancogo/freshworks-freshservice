# frozen_string_literal: true
module Software::SaasActionConcern
  extend ActiveSupport::Concern

  def to_formserv_format(fields)
    return [] unless fields
    fields.map do |field|
      field.except!(:item, :col_type, :name)
      field[:field_options] = { visible_in_portal: !(field.delete(:visible_in_portal).zero?) }
      field[:type] = Catalog::ItemFormField.get_type_from_db_type(field.delete :field_type)
      if field[:choices]
        choices = field[:choices].flatten.each.with_index(1).collect { |value, indx| { value: value, position: indx } }
        field[:choices] = choices
      end
    end
    fields
  end

  def api_name (field_name)
    return field_name.split('_').values_at(0..-2).join('_') unless field_name.start_with?('cf_')
    return field_name.split('_').values_at(1..-2).join('_')
  end
end
