# frozen_string_literal: true

class Board::BoardBlueprint < ApplicationBlueprint
  view :skeleton do
    field :id do |obj|
      obj.default? ? obj.name : obj.id
    end
    field :name do |obj|
      obj.default? ? obj.translated_name : obj.name
    end
    field :default?, name: :default
    field :editable do |obj|
      obj.default? ? false : obj.can_manage?(User.current)
    end
    field :module_type
    field :visibility do |obj|
      obj.accessible.visibility
    end
    field :user_id, if: ->(obj, _options) { !obj.default? } do |obj|
      obj.accessible.user_id
    end
    field :group_id, if: ->(obj, _options) { !obj.default? } do |obj|
      obj.accessible.group_id
    end
    field :workspace_id, if: -> (_obj, _options) { Workspace.multi_workspace_mode? }
    field :data_hash_data, name: :query_hash
    field :wf_order_data, name: :order_by
    field :wf_order_type_data, name: :order_type
    field :column_type_data, name: :column_type
    field :wip_limit_data, name: :wip_limit
    field :column_order_data, name: :column_order
    field :custom_sort
  end
end
