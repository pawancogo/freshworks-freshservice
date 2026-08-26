class UpdateAssociatedEsDocs < BaseWorker
	sidekiq_options queue: :update_es_docs

	def perform(args)
		base_class = args[:base_class_name].constantize
		base_obj = base_class.find_by(id: args[:base_object_id])
		args[:associations].each do |assoc|
			base_obj.send(assoc).find_each do |assoc_ins|
				assoc_ins.generate_event_id
				assoc_ins.send_to_esv2
				assoc_ins.push_to_central_v2
			end
		end if base_obj
	end
end