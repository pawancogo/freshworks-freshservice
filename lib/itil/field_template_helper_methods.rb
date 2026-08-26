# frozen_string_literal: true
module Itil::FieldTemplateHelperMethods
  def form_fields
    @category_choices = category_picklist_json
    @workspaces = (User.current.user_workspaces_exclude_global(:view_admin, {order_by: "position"})).to_json(root: false)
  end

  private

  def category_picklist_json
    category_field = Account.current.ticket_fields_from_cache.detect { |field| field.field_type.eql?('default_category') }
    return [].to_json if category_field.blank?
    ActiveRecord::Associations::Preloader.new(records: Array(category_field), associations: [:field_choice_ws_mappings]).call
    (category_field.nested_choices_hash || []).to_json
  end
end
