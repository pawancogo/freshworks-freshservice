# frozen_string_literal: true
module ItilBusinessRule
  class ReorderBusinessRulesService
    def initialize(current_module:, new_positions:, list_scoper: ItilBusinessRule::ListBusinessRulesService)
      @current_module = current_module
      @new_positions = new_positions
      @list_scoper = list_scoper
    end

    def call
      scoper.each do |reorder_item|
        new_position = @new_positions[reorder_item.id.to_s]
        next if new_position.blank? || reorder_item.position == new_position
        reorder_item.position = new_position
        reorder_item.update_columns(position: new_position)
      end
    end

    private

    def scoper
      @list_scoper.new(current_module: @current_module.to_sym, ws_context: true).default_scoper
    end
  end
end
