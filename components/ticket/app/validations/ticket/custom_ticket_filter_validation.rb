# frozen_string_literal: true
class Ticket::CustomTicketFilterValidation < FilterValidation
  include Ticket::QueryHashValidationHelper

  attr_reader :query_hash, :advanced_query_hash, :name, :order_by, :order_type, :visibility, :group_id, :workspace_id

  validates :name, required: true, on: :create
  validates :name, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }

  validates :query_hash, required: true, data_type: {rules: Array}, array: { data_type: { rules: Hash } }, if: :query_hash_present?

  validates :advanced_query_hash, data_type: { rules: Hash, allow_nil: true }, hash: { all: { data_type: { rules: Array } }, any: { data_type: { rules: Array } } }

  validates :order_by, :order_type, required: true, data_type: { rules: String }
  validates :order_type, custom_inclusion: { in: ::Ticket::ApiTicketConstants::ORDER_TYPE }

  validates :visibility, required: true, on: :create
  validates :visibility, custom_numericality: { only_integer: true, greater_than: 0 }, custom_inclusion: { in: Admin::UserAccess::VISIBILITY_NAMES_BY_KEY.keys }

  validates :group_id, custom_numericality: { only_integer: true, greater_than: 0 }
  validates :group_id, required: true, if: :group_visibility?
  validates :group_id, absence: true, if: :not_group_visibility?

  validates :workspace_id, custom_numericality: { only_integer: true, greater_than: 0 }
  validates :workspace_id, required: true, if: -> { Workspace.multi_workspace_mode? }
  validate :workspace_presence, if: -> { workspace_id && errors[:workspace_id].blank? }

  validate :valid_order_by?, if: -> { order_by && errors[:order_by].blank? }
  validate :validate_query_hash, if: -> { query_hash_present? && errors[:query_hash].blank? }
  validate :validate_adv_query_hash, if: -> { advanced_query_hash.present? && errors[:advanced_query_hash].blank? }
  validate :group_presence, if: -> { group_id && errors[:group_id].blank? }
  validate :validate_visibility, if: -> { visibility && errors[:visibility].blank? }

  private

  def validate_query_hash
    validate_ticket_query_hash(query_hash, 'query_hash')
  end

  def validate_adv_query_hash
    validate_adv_ticket_query_hash(advanced_query_hash, 'advanced_query_hash')
  end

  def valid_order_by?
    context = Workspace.multi_workspace_mode? ? Account.current.workspaces_from_cache_by_display_ids[workspace_id.to_i] : Workspace.primary_workspace
    sort_options = ::Ticket::TicketsFilter.fetch_sort_options(context)
    errors.add(:order_by, :invalid_order_by) unless sort_options.include?(order_by)
  end

  def validate_visibility
    errors.add(:visibility, :invalid_visibility) if !Account.current.msp_ws_multi_select? && multi_workspace_agents?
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

  def multi_workspace_agents?
    Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents] == visibility
  end

  def query_hash_present?
    !query_hash.eql?('[]')
  end

  def workspace_presence
    errors.add(:workspace_id, I18n.t('js_translations.workspace.validation.invalid_workspace_id')) unless Account.current.workspaces_from_cache_by_display_ids.key?(workspace_id.to_i)
  end
end
