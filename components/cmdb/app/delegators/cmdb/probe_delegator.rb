#frozen_string_literal: true
class Cmdb::ProbeDelegator < BaseDelegator
  attr_accessor :location_id, :managed_by, :ad_user_field_mapping_id, :reports_user_ids
  validate :validate_location, if: -> { @location_id.present? }
  validate :validate_managed_user, if: -> { @managed_by.present? }
  validate :validate_ad_user_field_mapping, if: -> { @ad_user_field_mapping_id.present? }
  validate :validate_report_users, if: -> { @reports_user_ids.present? }

  def initialize(record)
    @current_account = Account.current
    @location_id = record[:location_id]
    @managed_by = record[:managed_by]
    @ad_user_field_mapping_id = record[:ad_user_field_mapping_id]
    @reports_user_ids = record[:reports_user_ids]
    super(record)
  end

  def validate_location
    return if @current_account.cmdb_locations.exists?(id: @location_id)
    errors.add(:location_id, message: 'invalid_value', location: @location_id)
  end

  def validate_managed_user
    return if @current_account.users.exists?(id: @managed_by)
    errors.add(:managed_by, message: 'invalid_value', user: @managed_by)
  end

  def validate_ad_user_field_mapping
    return if @current_account.ad_user_field_mappings.exists?(id: @ad_user_field_mapping_id)
    errors.add(:ad_user_field_mapping_id, message: 'invalid_value', ad_user_field_mapping: @ad_user_field_mapping_id)
  end

  def validate_report_users
    users_count = @current_account.users.where(id: @reports_user_ids).count
    errors.add(:reports_user_ids, message: 'invalid_value') if users_count != @reports_user_ids.size
  end

  private

  def user_exists?(user_id)
  end
end
