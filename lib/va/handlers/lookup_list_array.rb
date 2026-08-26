# frozen_string_literal: true
class Va::Handlers::LookupListArray < Va::Handlers::ListArray
  private

  # handler class for ticket lookup supervisor/quest execution.

  def filter_query_is_empty
    ["#{condition.db_column} is NULL"]
  end

  def filter_query_is_not_empty
    ["#{condition.db_column} is NOT NULL"]
  end

  def filter_query_includes_any
    ["#{condition.db_column} IN (#{value&.join(', ')})"]
  end

  def filter_query_does_not_include
    ["#{condition.db_column} NOT IN (#{value&.join(', ')})"]
  end
end
