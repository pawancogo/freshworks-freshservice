# frozen_string_literal: true

module SlackBlockKitHelpers::BlockKitHelper
  def selected_option(params, block_id)
    block_state = params.dig(:state, block_id)
    block_state.values.first['selectedOption'] if block_state
  end

  def current_action_id(params, block_id)
    params[:state][block_id].keys.first
  end
end
