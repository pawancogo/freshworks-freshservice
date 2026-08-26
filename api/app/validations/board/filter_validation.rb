# frozen_string_literal: true
class Board::FilterValidation < ApiValidation
  include Ticket::QueryHashValidationHelper

  attr_accessor :query_hash, :name, :visibility, :group_id, :wip_limit, :column_order, :custom_sort, :parent_id, :workspace_id # :module_type, :order_by, :order_type, :column_type

  validates :name, required: true, on: :create
  validates :name, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }

  validates :query_hash, data_type: { rules: Array, allow_nil: true }, array: { data_type: { rules: Hash } }

  # validates :order_by, :order_type, data_type: { rules: String }
  # validates :order_type, custom_inclusion: { in: ::Ticket::ApiTicketConstants::ORDER_TYPE }

  validates :visibility, required: true, on: :create
  validates :visibility, custom_numericality: { only_integer: true, greater_than: 0 }, custom_inclusion: { in: Admin::UserAccess::VISIBILITY_NAMES_BY_KEY.keys }

  validates :group_id, custom_numericality: { only_integer: true, greater_than: 0 }
  validates :group_id, required: true, if: -> { group_visibility? }
  validates :group_id, absence: true, if: -> { not_group_visibility? }

  validates :workspace_id, custom_numericality: { only_integer: true, greater_than: 0 }
  validates :workspace_id, required: true, if: -> { Workspace.multi_workspace_mode? }, on: :create
  validate :workspace_presence, if: -> { workspace_id && errors[:workspace_id].blank? }

  # validates :module_type, custom_numericality: { only_integer: true, greater_than: 0 }, custom_inclusion: { in: Board::Constants::MODULE_TYPE_VS_NAME.keys }
  # validates :column_type, custom_numericality: { only_integer: true, greater_than: 0 }

  validates :wip_limit, data_type: {rules: Array, allow_nil: true}, array: { data_type: { rules: Hash } }
  validates :column_order, data_type: {rules: Array, allow_nil: true}, array: { custom_numericality: { only_integer: true, greater_than: 0 } },
    custom_length: { maximum: Board::Constants::COLUMN_ORDER_MAX_LIMIT, message: :array_too_long, element_type: 'IDs' }

  validates :custom_sort, absence: true, on: :create
  validates :custom_sort, custom_inclusion: { in: [false]}, on: :update

  validates :parent_id, absence: true, on: :update

  validate :validate_query_hash, if: -> { query_hash && errors[:query_hash].blank? }
  validate :group_presence, if: -> { group_id && errors[:group_id].blank? }
  validate :valid_wip_limit?, if: -> { wip_limit && errors[:wip_limit].blank? }

  private

  def validate_query_hash
    # module_type is required in params when we start to support multiple modules. For now we support only Tickets Module.
    validate_ticket_query_hash(query_hash, 'query_hash')
  end

  def group_presence
    group = Account.current.groups_from_cache.detect { |x| x.id == group_id }
    errors.add(:group_id, I18n.t('cmdb.contract.invalid_group_id')) if group.nil?
  end

  def group_visibility?
    Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents] == visibility
  end

  def not_group_visibility?
    Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] == visibility || Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] == visibility
  end

  def valid_wip_limit?
    valid_keys_arr = %w(column_id limit)
    wip_limit.each do |wip|
      if (Set.new(valid_keys_arr) ^ wip.keys).present? || !wip.values.all? { |val| val.is_a?(Integer) && val.positive? } || !wip['limit'].between?(Board::Constants::WIP_LIMIT_MIN, Board::Constants::WIP_LIMIT_MAX)
        errors.add(:wip_limit, message: :invalid_wip_limit) and break
      end
    end
  end

  def workspace_presence
    errors.add(:workspace_id, I18n.t('js_translations.workspace.validation.invalid_workspace_id')) unless Account.current.workspaces_from_cache_by_display_ids.key?(workspace_id.to_i)
  end
end
