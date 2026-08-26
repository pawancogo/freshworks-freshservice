class Enrichment::ActivityServices::Consumer < Enrichment::AbstractConsumer
	
	def type
		:activity_serv
	end

	def get_model(model)
		Enrichment::ActivityServices::Models::Factory.build(model)
	end

	def get_required_url(args)
		activities_filtering_enabled = args[:object_type] == :asset && args[:filtered_activity].present?
		object_type = activities_filtering_enabled ? :asset_filtered : args[:object_type]
		url = activities_filtering_enabled ? FreshpipeServiceConfig[:consumers][type][:filtered_activity][:url] : super
		"#{url}/#{args[:account_id]}/#{object_type}/#{args[:object_id]}"
	end

	def get_query_params(args)
		query_params = {}
		query_params[:since] = args[:since] if args[:since].present?
		query_params[:before] = args[:before] if args[:before].present?
		query_params[:start_token] = args[:start_token] if args[:start_token].present?
		query_params[:sort_order] = args[:sort_order] if args[:sort_order].present?
		query_params[:type] = args[:type] if args[:type].present?
		query_params = parse_query_params(args, query_params) if args[:object_type] == :asset && args[:filtered_activity].present?
		query_params = flatten_repeated_array_params(query_params) if args[:type].is_a?(Array) && args[:type].present?
		query_params
	end

	def flatten_repeated_array_params(query_params)
		query_params.to_query.gsub('%5B%5D', '')
	end

	def parse_query_params(args, query_params)
		query_params[:actor] = args[:actor] if args[:actor].present?
		query_params[:cond] = args[:cond] if args[:cond].present?
		if query_params[:actor].present?
			query_params = query_params.to_query
			query_params.gsub!('+', '%20')
			query_params.gsub!('%5B%5D', '')
		end
		query_params
	end

  class PostEnricher
    TRANSFORMER_CLASS_TYPE = {
      ticket: ActivitiesLog::Transformers::TicketTransformer,
      change: ActivitiesLog::Transformers::ChangeTransformer,
      problem: ActivitiesLog::Transformers::ProblemTransformer,
      asset: ActivitiesLog::Transformers::AssetTransformer,
      workflow: ActivitiesLog::Transformers::WorkflowTransformer,
      import_log: ActivitiesLog::Transformers::ImportLogTransformer,
      daypass: ActivitiesLog::Transformers::DayPassTransformer,
      requester: ActivitiesLog::Transformers::RequesterTimelineTransformer
    }

		def enrich(response, args={})
			TRANSFORMER_CLASS_TYPE[args[:object_type]].new(response, args).transform
		end
  end
end
