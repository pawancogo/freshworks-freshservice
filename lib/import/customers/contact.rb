class Import::Customers::Contact < Import::Customers::Base

	def initialize(parameters={})
		super parameters
	end

	def default_validations
		item_param = @params_hash[:"#{@type}"]
		item_param[:name] = "" if item_param[:name].nil? && item_param[:email].blank?
		item_param[:department_head] = item_param[:department_head].to_s.strip.downcase == "yes" ? "true" : nil
		department_name = item_param[:department].to_s.strip
		department = current_account.departments.find_or_create_by(name: department_name) unless department_name.blank?
		department_id = department ? department.id : ""
		item_param[:department_user_attributes] = {:department_id => department.id} if department_id && !department_name.nil?
		load_item item_param
	end

	def create_imported_contact
		@params_hash[:user][:helpdesk_agent] = false #To make already deleted user active
		@item = UserCreateService.new({ user_params: @params_hash[:user], options: { validatable_custom_fields: @item.validatable_custom_fields&.dig(:fields) }}).call
	end

	private

	def load_item item_param
		search_options = {:email => item_param[:email], :twitter_id => item_param[:twitter_id]}
		@item = current_account.all_users.find_by_an_unique_id(search_options)
		@params_hash[:user][:deleted] = false unless @item.nil? #need to comment this as we were not updating deleted user or if user is an agent
	end
end