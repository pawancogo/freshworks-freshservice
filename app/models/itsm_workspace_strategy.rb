# frozen_string_literal: true
class ItsmWorkspaceStrategy < WorkspaceStrategy
  after_initialize :set_strategy_type
  belongs_to :workspace, class_name: 'ItsmWorkspace', primary_key: :display_id

  private

  def set_strategy_type
    self.strategy_type ||= WorkspaceStrategy.strategy_types[:workspace]
  end
end
