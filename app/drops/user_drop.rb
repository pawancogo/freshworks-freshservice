class UserDrop < BaseDrop	

  include Rails.application.routes.url_helpers
	include Integrations::AppsUtil

	self.liquid_attributes += [:name, :first_name, :last_name, :email, :phone, :mobile, 
		:job_title, :time_zone, :external_id, :language, :address, :description, :active, :reporting_manager, :deactivated_name_without_suffix_name]

	def initialize(source)
		super source
	end

	def profile_url
		@source.avatar_url_with_expiry(:thumb) || "#{asset_host_url}/assets/misc/profile_blank_thumb.gif"
	end

	def id
		@source.id
	end

	def address
		@source.address.nil? ? '' : @source.address.gsub(/\n/, '<br/>')
	end

	def is_agent
		source.helpdesk_agent
	end
  
	def is_client_manager
		source.privilege?(:client_manager)
	end

	def firstname
		@source[:name]
	end

	def lastname
		@source[User.last_name]
	end

	def location_name
		@source.location.try(:get_path)
	end

	def all_emails
		source.user_emails.collect(&:email)
	end

	def recent_tickets
		source.tickets.visible.newest(5)
	end

	def open_and_pending_tickets
		source.open_tickets
	end

	def closed_and_resolved_tickets
		source.tickets.visible.resolved_and_closed_tickets
	end	

	def departments
		@source.departments.join(', ')
	end

  def client_name
    @source.workspace_name
  end

	def extn
		@source.extn
	end

	def assets_count
		@source.config_items.visible.count
	end

	def assigned_assets
		@source.config_items.visible
	end

	def assets
		@source.config_items.visible.filter_user_assets(@per_page, @page)
	end

	def name_for_email
		@source.get_name_for_email
	end

	def before_method(method)
		@custom_field_data ||= @source.custom_field
		@date_fields ||= @source.custom_date_iso_fields
		date_field_value = @date_fields[method]
		value = @custom_field_data[method]
		if value
			value = in_user_time_zone(value, :short_day_with_week) if value.is_a?(Time)
			value
		elsif date_field_value
			date_in_iso(date_field_value)
		else
			super
		end
	end
end
