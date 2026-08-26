#frozen_string_literal: true
class Cmdb::VendorFieldBlueprint < ApplicationBlueprint
  view :private_api do
    fields :id, :name, :default, :position, :deleted, :required, :visible, :label, :placeholder, :type, :choices, :fields, :field_options, :dom_type, :column_name, :custom

    field :choices_hash do |obj|
      {}.tap { |h| obj.choices.each{|ch| h[ch.id] = ch.value} }
    end
  end

  view :central_skeleton do
    fields :label, :field_type, :name, :column_name, :required, :default, :deleted, :parent_id, :field_options
    field :form_id do |field, _options|
      field._parent_form.id
    end
  end
end
