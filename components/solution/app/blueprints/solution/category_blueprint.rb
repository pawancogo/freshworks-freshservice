# frozen_string_literal: true
class Solution::CategoryBlueprint < ApplicationBlueprint
  view :skeleton do
    field :translated_name, name: :name
    field :translated_description, name: :description
    field :is_default, name: :default_category
    field :get_position, name: :position
    fields :translations, :workspace_id
    field :get_portal_ids, name: :visible_in_portals, if: ->(_obj, _options) { Account.current.msp_enabled? }, account_mode: :itsm
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :workspace_association, if: ->(category, options) { options[:associate_workspace] && category.workspace_id.present? }
    field :name, name: :untranslated_name
    field :deleted
    field :deleted_by, name: :updated_by, if: ->(_obj, _options) { Current.private_api? }
  end

  view :support do
    field :id
    field :translated_name, name: :name
  end

  view :support_home do
    include_view :support
    field(:folders_count) do |category, options|
      options[:folders_count][category.id].to_i
    end
  end
end
