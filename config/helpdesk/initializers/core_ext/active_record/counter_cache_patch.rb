# frozen_string_literal: true

module ActiveRecord
  module CounterCache
    module ClassMethods
      #Monkey Patching CounterCache to include account_id condition in update_counters
      def update_counters(id, counters)
        touch = counters.delete(:touch)

        updates = counters.map do |counter_name, value|
          operator = value < 0 ? "-" : "+"
          quoted_column = connection.quote_column_name(counter_name)
          "#{quoted_column} = COALESCE(#{quoted_column}, 0) #{operator} #{value.abs}"
        end

        if touch
          names = touch if touch != true
          touch_updates = touch_attributes_with_time(*names)
          updates << sanitize_sql_for_assignment(touch_updates) unless touch_updates.empty?
        end

        if id.is_a?(Relation) && self == id.klass
          relation = id
        else
          conditions = { primary_key => id }
          conditions["account_id"] = ::Account.current.id if (::Account.current && columns_hash.key?("account_id") )
          relation = unscoped.where!(conditions)
        end

        relation.update_all updates.join(", ")
      end

    end
  end
end
