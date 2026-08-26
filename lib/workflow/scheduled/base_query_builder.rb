# frozen_string_literal: true
class Workflow::Scheduled::BaseQueryBuilder
  def initialize(column_name)
    @key = column_name
  end

  def key
    @key
  end

  def obtain_db_column
  end

  private

  def direct_column?(attr)
    class_name.column_names.include?(attr)
  end

  def direct_column(attr)
    "#{class_name.table_name}.#{attr}"
  end
end
