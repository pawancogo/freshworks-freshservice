module Search

	class SearchIndex < BaseWorker

		sidekiq_options queue: :es_index_queue

		def es_update(items)
			items.each do |item|
				item.generate_event_id
				item.update_es_index
				item.safe_send(:push_to_central_v2)
			end
    end
	end
end