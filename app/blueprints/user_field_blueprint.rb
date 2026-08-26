# frozen_string_literal: true
class UserFieldBlueprint < ApplicationBlueprint
  extend ::Support::BlueprintHelpers::UserField

  view :support do
    fields :id, :name, :field_type
    field :label_in_portal, name: :label
    field :editable_in_portal, name: :editable
    field :required_in_portal, name: :required
    field :dom_type, name: :type
    field :default_field?, name: :default
    field(:value) { |field, options| value(field, options[:user]) }
    field :choices, if: ->(_field_name, obj, _options) { [:dropdown, :dropdown_blank].include?(obj.dom_type) } do |obj|
      choices(obj)
    end
    field :user_field_group_id, if: ->(_user_field, options) { options[:current_account] && !options[:current_account].old_sandbox? }
  end
end
