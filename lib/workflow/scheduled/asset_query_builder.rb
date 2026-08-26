# frozen_string_literal: true
class Workflow::Scheduled::AssetQueryBuilder < Workflow::Scheduled::BaseQueryBuilder
  include Workflow::Scheduled::QueryBuilderHelperMethods

  def initialize(column_name)
    super(column_name)
  end

  def class_name
    Cmdb::ConfigItem
  end

  def custom_field_class
    Cmdb::CiTypeField
  end

  def obtain_db_column
    super
    return direct_column(key) if direct_column?(key)
    return subject_or_description_column if subject_or_description_column?(key)
    return department_column if department_id?(key)
    return custom_field_column_name(key)
  end

  private

  def custom_field_cache
    Account.current.cmdb_fields_from_cache
  end
end
