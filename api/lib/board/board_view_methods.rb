# frozen_string_literal: true
module Board::BoardViewMethods
  include Board::BoardViewConstants

  def board_type
    BOARD_TYPES[cname]
  end

  def response_root_key
    BOARD_ROOT_KEYS[cname]
  end

  def editable_privilege
    BOARD_EDIT_PRIVILEGE[cname]
  end

  def board_view_validation
    BOARD_VALIDATIONS[cname]
  end

  def board_view_permitted_params
    BOARD_PERMITTED_PARAMS[cname]
  end

  def query_hash_handler
    BOARD_FILTER_QUERY_HASH[cname]
  end

  def select_only
    items_table = BOARD_ITEMS_TABLE[cname]
    BOARD_SELECT_ONLY[cname].map { |attribute| "#{items_table}.#{attribute}" }.join(', ')
  end
end
