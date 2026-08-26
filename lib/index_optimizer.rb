module IndexOptimizer

  def find_optimized_index(table_name, account_id, where_columns, order_by_column)
    begin
      index_suggested = nil
      
      #Get high cardinality columns for the table and account
      high_cardinality_columns = high_cardinality_columns_from_redis(account_id, table_name)

      common_columns = high_cardinality_columns & where_columns
      return index_suggested if common_columns.empty?

      #Get the indexes in the given table name
      table_indexes = get_index_for(account_id, table_name)
      unless table_indexes.blank?
        filtered_indexes = table_indexes
        # Commented filtering order by based indexes, to consider only where columns
        # if order_by_column
        #   new_list_of_indexes = column_specific_index(filtered_indexes, order_by_column)
        #   filtered_indexes = new_list_of_indexes if new_list_of_indexes.present?
        # end

        common_columns.each do |column_name|
          new_list_of_indexes = column_specific_index(filtered_indexes, column_name)
          filtered_indexes = new_list_of_indexes if new_list_of_indexes.present?
          break if filtered_indexes.length <= 1
        end

        index_suggested = filtered_indexes.keys&.first

      end
      index_suggested
    rescue => e
      NewRelic::Agent.notice_error(e)
      return nil
    end
  end

  def get_columns_of_where(condition_string, table_name)
    return [] unless condition_string
    condition_string.scan(/#{table_name}\.(\S+)/).flat_map{|col| col }.uniq
  end

  private

  #This method returns the indexes of the given table based on high cardinality columns of the accounts
  #Returns the array of hash with key as index name and value as array of columns used in that index
  #Example - [{"index_group_id_and_account_id_created_at": ["group_id","account_id","created_at"]}]
  def get_index_for(account_id, table_name)
    index_list_key = MemcacheKeys.multi_key(:table_index_list, table_name, account_id)
    MemoizeUntil.add_to(:hour, index_list_key) #We can change it to day once it stabilized
    MemoizeUntil.hour(index_list_key) {
      index_hash = {}
      column_from_redis = high_cardinality_columns_from_redis(account_id, table_name)
      ActiveRecord::Base.connection.indexes(table_name).each do |indx|
        index_hash[indx.safe_send(:name)] = indx.safe_send(:columns) unless (column_from_redis & indx.safe_send(:columns)).empty?
      end
      index_hash.sort_by {|k,v| v.count}.to_h
    }
  end

  #Returns high cardinality columns of the specific table for specific account as a sorted set
  #Example - ["group_id", "status", "created_at"]
  def high_cardinality_columns_from_redis(account_id, table_name)
    high_cardinality_columns_key = Redis::RedisKeys.multi_key(:high_cardinality_columns, account_id, table_name)
    MemoizeUntil.add_to(:hour, high_cardinality_columns_key) #We can change it to day once it stabilized
    MemoizeUntil.hour(high_cardinality_columns_key) {
      BaseRedis.zrange(high_cardinality_columns_key, 0, -1)
    }
  end

  def column_specific_index(index_list, column_name)
    index_list.select {|k,v| v.include?(column_name)}
  end
end