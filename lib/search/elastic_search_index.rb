module Search::ElasticSearchIndex
  include Search::V2::Utils

  def self.included(base)
    base.class_eval do

      def update_es_index(force_count_write=false)
        send_to_esv2(force_count_write)
      end

      def remove_es_document
        send_to_esv2_worker("destroy")
      end

      def search_alias_name
        if self.class == ScenarioAutomation
          "scenario_automations_#{self.account_id}"
        else
          "#{self.class.table_name}_#{self.account_id}"
        end
      end

      def es_highlight(item)
        self.send("highlight_#{item}") || h(truncate(self.send(item.to_s), length: 250))
      end

      def queued?
        key = self.search_job_key
        Search::Job.check_in_queue key
      end

      def search_job_key
        Redis::RedisKeys::SEARCH_KEY % { :account_id => self.account_id, :klass_name => self.class.name, :id => self.id }
      end
      
    end
  end
end
