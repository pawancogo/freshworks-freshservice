class Itil::CustomReports::Change::ChangeTableTransformer  < Itil::CustomReports::TableTransformer 
	
	include Itil::CustomReports::Change::ChangePostTransform
	
	def initialize(args)
		super(args)
	end

	def perform_hits field_set,item_ids,group_ids = [],agent_ids = []
		@items = Account.current.itil_changes.visible.where(id: item_ids).select(field_set[:native_hits].join(",")).includes(field_set[:assoc_hits]).order(Arel.sql("field(id,#{item_ids.join(',')})"))
		if @items[0]
			field_set[:cache_hits].each do |field|
				case field
					when :agent
						agent_ids  = @items.collect{|i| i.owner_id}.uniq.compact
						@agent_map = mapped_agent_hash(agent_ids) if agent_ids.present?
					when :group
						group_ids  = @items.collect{|i| i.group_id}.uniq.compact
						@group_map = mapped_group_hash(group_ids) if group_ids.present?
					when :status
						@status_map = mapped_status_hash if field_set[:cache_hits].include?(:status)
				end
			end
			@custom_map  = {}
			field_set[:custom_name_vs_type].each do |custom|
				field_obj = @custom_fields.find{|i| i.field_type == custom[:field_type].to_s && i.name == custom[:name].to_s }
				if field_obj.present?
					@custom_map[field_obj.name.to_sym] =  category_field?(field_obj) ? field_obj[:name] : field_obj.column_name.to_sym

					if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field_obj.field_type)
						field_obj.nested_fields.each do |nf|
							@custom_map[nf.name.to_sym] = nf.column_name.to_sym
						end
					end
				end
			end
		end
	end

	def get_filter_map
		map = FIELD_NAME_BY_ETL.dup
		map[:requester_id] = "custom_reports.changes.#{i18n_key_transform('requester')}"
		map
	end
end