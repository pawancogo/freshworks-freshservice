# frozen_string_literal: true

class Cmdb::ApplicationRequest < Cmdb::Request
  belongs_to :item, class_name: 'Cmdb::Application'

  # default_scope from Cmdb::Request adds item_type = 1 as condition
  # So unsoping the item_type from where condition
  default_scope -> { unscope(where: :item_type).where(item_type: ITEM_TYPE[:cmdb_application]) }

  private

  def push_to_central_v2?
    false
  end
end
