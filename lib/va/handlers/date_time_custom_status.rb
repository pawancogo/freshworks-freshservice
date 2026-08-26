# frozen_string_literal: true
class Va::Handlers::DateTimeCustomStatus < Va::Handlers::DateTime
  private

  # calendar hours custom statuses
  def filter_query_is
    ["round((unix_timestamp(UTC_TIMESTAMP()) - unix_timestamp(#{condition.db_column[0]}))/3600) = ? and  #{condition.db_column[1]} = ?",
     value.to_i, status_id]
  end

  def filter_query_less_than
    ["#{condition.db_column[0]} > ? and #{condition.db_column[1]} = ?", value.to_i.hours.ago.to_fs(:db), status_id]
  end

  def filter_query_greater_than
    ["#{condition.db_column[0]} < ? and #{condition.db_column[1]} = ?", value.to_i.hours.ago.to_fs(:db), status_id]
  end

  def status_id
    @rule_hash[:status_id].to_i
  end
end
