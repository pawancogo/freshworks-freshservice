# frozen_string_literal: true
class CustomWorkspaceFilterValidation < FilterValidation
  include Ticket::QueryHashValidationHelper

  attr_reader :query_hash, :name, :order_by, :order_type, :visibility, :group_id

  validates :name, required: true, on: :create
  validates :name, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }

  validates :query_hash, required: true, data_type: {rules: Array}, array: { data_type: { rules: Hash } }, if: :query_hash_present?

  validates :order_by, :order_type, required: true, data_type: { rules: String }
  validates :order_type, custom_inclusion: { in: ApiWorkspaceConstants::ORDER_TYPE }

  validates :visibility, required: true, on: :create
  validates :visibility, custom_numericality: { only_integer: true, greater_than: 0 }, custom_inclusion: { in: Admin::UserAccess::VISIBILITY_NAMES_BY_KEY.keys }

  validates :group_id, custom_numericality: { only_integer: true, greater_than: 0 }
  validates :group_id, required: true, if: :group_visibility?
  validates :group_id, absence: true, if: :not_group_visibility?

  validate :validate_workspace_query_hash, if: -> { query_hash_present? && errors[:query_hash].blank? }
  validate :group_presence, if: -> { group_id && errors[:group_id].blank? }

  private

  def validate_workspace_query_hash
    validate_query_hash(query_hash, 'query_hash')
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

  def query_hash_present?
    !query_hash.eql?('[]')
  end

  def validate_query_hash(query_hash, error_key)
    index = 0
    while index < query_hash.length
      query = query_hash[index]
      query_hash_validator = WorkspaceFilterQueryHashValidation.new(query, supported_custom_field_names)

      add_error_messages(query_hash_validator, error_key, index) unless query_hash_validator.valid?

      index += 1
    end
  end

  def supported_custom_field_names
    @supported_custom_field_names ||= begin
                                        Client.first.custom_field_hash_v2.map { |item| item[:name].to_s.sub(/^cf_/, '') }
                                      end
  end
end
