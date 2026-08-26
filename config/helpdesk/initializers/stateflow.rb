# frozen_string_literal: true

module Helpdesk::Initializers::StateFlow
  def self.included(base)
    base.alias_method :scoper_without_itil, :scoper
    base.alias_method :scoper, :scoper_with_itil
  end

  def scoper_with_itil
    workspace_id.present? ? StateMachine::StateFlow.where(workspace_id: workspace_id) : scoper_without_itil
  end
end
Rails.application.reloader.to_prepare do
StateMachine::Enabler.send :include, Helpdesk::Initializers::StateFlow
end
