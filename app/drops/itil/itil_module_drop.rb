class Itil::ItilModuleDrop < BaseDrop

	include TimeEntryPlaceholdersHelper
	include PlaceholdersMethodHelper
  include ItamPlaceholdersMethodHelper

	def subject
		@source.subject
	end

	def status
		@source.status_name
	end

	def id
		@source.human_display_id
	end

	def requester
		@source.requester
	end

	def agent
		@source.owner
	end
	
	def group
		@source.group
	end

	def approval
		@source.get_final_approval
	end

	def description
	 	@source.description_html
	end

	def priority
		@source.priority_name
	end

	def department
    	@source.department_name
	end

	def category_def
		@source.category
	end

	def sub_category_def
		@source.sub_category
	end

	def item_category_def
		@source.item_category
	end

	def department_head
		@source.department_head  
	end

	def created_at
		in_user_time_zone(@source.created_at)
	end

	def created_at_iso
		date_in_iso(@source.created_at)
	end

	def before_method(method)
		custom_field = @source.is_a?(Itil::Change) ? @source.custom_field_values(:value_as_str) : @source.custom_field.custom_fields_hash # customfield_values
		custom_field_value = custom_field["#{method}_#{@source.account_id}"]
	    @date_fields ||= @source.custom_date_iso_fields
	    date_field_value = @date_fields["#{method}_#{@source.account_id}"]
		if custom_field_value
			return in_user_time_zone(custom_field_value) if custom_field_value.is_a?(Time)
			custom_field_value
		elsif @source.is_a?(Itil::Change) && (custom_lookup_value = all_lookup_values(@source, method, 'change')).present?
			custom_lookup_value.is_a?(Array) ? custom_lookup_value.join(', ') : custom_lookup_value
		elsif date_field_value
			date_in_iso(date_field_value)
		else
			super
		end
	end

	def raw_id
		@source.id
	end

	def description_text
		@source.description
	end

	def claz_name
		@source.class.name.demodulize
	end

	def human_display_id
		@source.human_display_id
	end

	def status_id
		@source.status
	end

	def associated_asset_ids
	  @source.config_items.pluck(:display_id).join(',')
	end

	def associated_asset_names
	  @source.config_items.pluck(:name).join(',')
	end

	# hack - assumes source as itil custom field and to be removed after removing public attr_reader :source
	def source
		before_method(:source)
	end

	# source alternative used for delegation
	def actual_source
		@source
	end

	def task_dependency_status
		@source.task_dependency&.finish_to_start_dependency? ? I18n.t('itil.task.enabled') : I18n.t('itil.task.disabled')
	end
end