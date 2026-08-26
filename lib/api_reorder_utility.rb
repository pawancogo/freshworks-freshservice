# frozen_string_literal: true

# Common reorder utility module that can be used across different modules
# This module provides reorder functionality without controller-specific dependencies
module ApiReorderUtility
  def compare_and_reorder_with_reordered_items(reorderlist, initial_items_position, reordered_items, scoper)
    items_modified = []
    scoper.each do |reorder_item|
      new_p = reorderlist[reorder_item.id.to_s]
      old_p = initial_items_position[reorder_item.id.to_s]
      if reorder_item.position != new_p
        reorder_item.position = new_p
        if reordered_items.include?(reorder_item.id) && old_p != new_p
          reorder_item.frontend_positions = [old_p, new_p]
          items_modified << reorder_item
          reorder_item.save
        else
          items_modified << reorder_item
          reorder_item.update_columns(position: new_p)
        end
      end
    end
    items_modified
  end
end
