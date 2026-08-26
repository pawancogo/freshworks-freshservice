# frozen_string_literal: true
class Software::FormFieldBlueprint < ApplicationBlueprint
  view :private_api do
    fields :id, :name, :default, :position, :deleted, :required, :visible, :label, :placeholder, :type, :choices, :fields, :field_options, :dom_type, :column_name, :custom
    field :choices_hash do |obj|
      {}.tap { |h| obj.choices.each { |ch| h[ch.id] = ch.value } }
    end
  end

  view :application_private_api do
    include_view :private_api
    field :hint
  end
end
