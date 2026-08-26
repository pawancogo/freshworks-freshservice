# frozen_string_literal: true

module ServiceBot::Message::Scope
  def scope
    @params.dig(:metadata, :channel_context, :scope).presence ||
      @params.dig(:channel_context, :scope)
  end

  def group_scope?
    scope.to_s.casecmp('group').zero?
  end

  def dm_scope?
    scope.to_s.casecmp('dm').zero?
  end
end
