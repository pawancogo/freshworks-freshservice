# frozen_string_literal: true

module ServiceBot::Intents
  class ServiceItems < ServiceBot::Intents::Base

    def process
      send_advise_feedback_to_freddy(:service_items, items) if impacted_by_acl?
      items
    end

    private

    def items
      @_items ||= Account.current.catalog_items
                                   .order(order)
                                   .active.visible
                                   .visible_to_user(User.current)
                                   .includes(:icon)
                                   .where(id: item_ids)
                                   .limit(@limit)
    end

    def item_ids
      @_item_ids ||= @intent_meta[:service_items].collect { |item| item[:id_at_source].to_i }
    end

    def order
      Arel.sql(ActiveRecord::Base.send(:sanitize_sql_array, ['field(catalog_items.id,?)', item_ids]))
    end

    def impacted_by_acl?
      results_affected_by_acl?(freddy_item_count: item_ids.count,
                               product_item_count: items.to_a.size,
                               suggestion_count: SUGGESTION_COUNT)
    end
  end
end
