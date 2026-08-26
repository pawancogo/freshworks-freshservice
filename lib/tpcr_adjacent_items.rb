# frozen_string_literal: true
module TpcrAdjacentItems
  def self.included(base)
    # action_name in tickets should be updated to adjacent_items, when we use this util in future.
    base.send :before_action, :valid_adjacent_item?, only: :adjacent_items
  end

  def find_adjacent(direction = :next, parent_type = 'helpdesk_tickets')
    @parent_association ||= Itil::ApiChildObjectConstants::PARENT_MAPPING[parent_type]
    find_in_all(direction)
  end

  private

  SWITCHES = {
    prev: {
      sql_operator: '<',
      order: 'DESC'
    },
    next: {
      sql_operator: '>',
      order: 'ASC'
    }
  }

  def find_in_all(direction)
    (current_account.safe_send(@parent_association).permissible(current_user).where(where_condition(direction))
      .order("id %s" % [SWITCHES[direction][:order]])).first&.display_id
  end

  def where_condition(direction)
    return ["id %s %s AND deleted = 0 AND spam = 0 " % [SWITCHES[direction][:sql_operator], @item.id]] if @parent_association.eql?('tickets')
    ["id %s %s AND deleted = 0 " % [SWITCHES[direction][:sql_operator], @item.id]]
  end
end
