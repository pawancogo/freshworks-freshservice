# frozen_string_literal: true
class Workflow::Scheduled::TaskQueryBuilder < Workflow::Scheduled::BaseQueryBuilder
  def initialize(column_name)
    super(column_name)
  end

  def class_name
    Itil::ItTask
  end

  def obtain_db_column
    super
    return direct_column(key) if direct_column?(key)
    return subject_or_description_column if subject_or_description_column?(key)
  end

  private

  def subject_or_description_column?(attr)
    'subject_or_description'.eql?(attr)
  end

  def subject_or_description_column
    ["#{class_name.table_name}.subject", description_column]
  end

  def description_column
    "#{class_name.table_name}.description"
  end
end
