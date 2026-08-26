# frozen_string_literal: true
class Cmdb::AssetAssociationFilterValidation < FilterValidation
  attr_accessor :entity, :entity_id, :display_ids_to_exclude, :asset_type_id, :user_id, :search_term,  :include_meta, :entity_record, :cmdb_request_type

  validates :entity, required: true, custom_inclusion: {in: Cmdb::AssetAssociationConstants::ENTITY_TO_ACCOUNT_ASSOCIATION.keys}
  validates :cmdb_request_type, required: false, custom_inclusion: { in: Cmdb::AssetAssociationConstants::ASSOCIATION_TYPE }
  validates :entity_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param, allow_nil: true}
  validates :display_ids_to_exclude, data_type: { rules: Array, allow_nil: true }, array: { custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }}, custom_length: { maximum: Cmdb::CmdbHelper::MAX_IDS_TO_EXCLUDE, minimum: 1, message: :too_long_too_short }
  validates :asset_type_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param, allow_nil: true}
  validates :user_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param, allow_nil: true}
  validates :search_term, data_type: { rules: String, allow_nil: true }, custom_length: { minimum: ApiConstants::MIN_SUGGEST_TERM_LENGTH, maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
  validates :include_meta, data_type: { rules: 'Boolean',  ignore_string: :allow_string_param, allow_nil: true }
  validate :validate_asset_type, if: -> { asset_type_id.present? && errors[:asset_type_id].blank? }
  validate :validate_user, if: -> { user_id.present? && errors[:user_id].blank? }
  validate :validate_entity_record, if: -> { entity_id.present? && errors[:entity].blank? && errors[:entity_id].blank? }

  def initialize(request_params, item = nil, allow_string_param = true)
    super(request_params, item, allow_string_param)
  end

  private

  def validate_entity_record
    @entity_record = Account.current.public_send(Cmdb::AssetAssociationConstants::ENTITY_TO_ACCOUNT_ASSOCIATION[entity]).find_by(display_id: entity_id)
    return if @entity_record.present?
    errors.add(:entity_id, :invalid_id, id: entity_id)
  end

  def validate_asset_type
    return if Cmdb::CiType.find_from_cache({ id: asset_type_id}, true).present?
    errors.add(:asset_type_id, :invalid_ci_type, ci_type: asset_type_id)
  end

  def validate_user
    return if Account.current.users.exists?(id: user_id)
    errors.add(:user_id, :invalid_user_id)
  end
end
