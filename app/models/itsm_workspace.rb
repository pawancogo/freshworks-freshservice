# frozen_string_literal: true
class ItsmWorkspace < Workspace
  has_one :workspace_strategy, class_name: 'ItsmWorkspaceStrategy', primary_key: :display_id, foreign_key: :workspace_id, dependent: :destroy, inverse_of: :workspace
  accepts_nested_attributes_for :workspace_strategy, update_only: true
  concerned_with :callbacks

  include ::ItsmWorkspace::Callbacks

  DEFAULT_INDEX_FIELDS = %w(include_managers include_support_portals).freeze

  def class_name_for_central
    self.class.superclass.name
  end
end
