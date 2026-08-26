class Asset::CiLevelFieldsActivitiesService
	
	include Asset::CiLevelFieldsConstants
	include Cmdb::CmdbHelper
	
	def initialize(model, account)
		@model = model
		@account = account
	end

	def create_activity(state, key)
		begin
			data_hash_array = activity_data_hash(state, key)
			unless data_hash_array.blank?
				data_hash_array.each do |data|
					model_obj = data.key?(:log_for) ? data[:log_for] : model.config_item
					create_log(model_obj, data)
				end
			end
		rescue Exception => e
			Rails.env.development? ? raise(e) : NewRelic::Agent.notice_error(e)
	  end
	end


	private

		def activity_data_hash(state, key)
	  	current_user = User.current || @account.system_user_from_cache
			case key
				when Cmdb::CiLevel_0Field.installed_machine_field
					associated_details(state, current_user)
				when Cmdb::CiLevel_0Field.asset_state_field
					asset_state_change_data(current_user)
				end
		end

		def associated_details(state,current_user)
			installed_machine = @model.send(Cmdb::CiLevel_0Field.installed_machine_field)
			result = []
			software_ci = @model.config_item
			case state
			when :initial
			  if installed_machine
			  	config_item = @account.config_items.find_by(id: installed_machine)
			  	result = [
			  	 activity_sub_data(current_user,ASSOCIATED_LONG,ASSOCIATED_SHORT,{'eval_args' => {
			  	 	'ci_path' => ['ci_path',{'display_id' => software_ci.display_id, 'id' => software_ci.id, 
			  	 	'name' => software_ci.to_s }]}, :path => config_item.get_path, :title => "#{config_item.to_s}"}, config_item)]
			  end
			when :updated
				if @model.model_changes.key?(Cmdb::CiLevel_0Field.installed_machine_field)
					ci_ids = @model.model_changes[Cmdb::CiLevel_0Field.installed_machine_field].compact
					config_items = @account.config_items.where("id in (?)",ci_ids).to_a unless ci_ids.blank?
					old_ci,new_ci = nil,nil
					new_ci = config_items.delete_if {|ci| old_ci = ci if ci.id == @model.model_changes[Cmdb::CiLevel_0Field.installed_machine_field][0]}[0] unless config_items.blank?
					if old_ci
						result << activity_sub_data(current_user, DISSOCIATED_LONG, DISSOCIATED_SHORT, {'eval_args' => {
							'ci_path' => ['ci_path',{'display_id' => software_ci.display_id, 'id' => software_ci.id, 
							'name' => software_ci.to_s }]}, :path => old_ci.get_path, :title => "#{old_ci.to_s}"}, old_ci)
					end
					if new_ci
						result << activity_sub_data(current_user,ASSOCIATED_LONG,ASSOCIATED_SHORT,{'eval_args' => {
							'ci_path' => ['ci_path',{'display_id' => software_ci.display_id, 'id' => software_ci.id, 
							'name' => software_ci.to_s }]}, :path => new_ci.get_path, :title => "#{new_ci.to_s}"}, new_ci)
					end
				end
			when :destroyed
			  if installed_machine
			  	config_item = @account.config_items.find_by(id: installed_machine)
			  	result = [activity_sub_data(current_user,ASSOCIATION_DELETED_LONG,ASSOCIATION_DELETED_SHORT,{'eval_args' => {
			  		'ci_path' => ['ci_path',{'display_id' => software_ci.display_id, 'id' => software_ci.id, 
			  		'name' => software_ci.to_s }]}, :path => config_item.get_path, :title => "#{config_item.to_s}"}, config_item)]
			  end
			end
			result
		end

		def asset_state_change_data(current_user)
			result = []
			ci = @model.config_item
			ci_string = ci.to_s
			result << activity_sub_data(current_user,STATE_CHANGE_LONG,STATE_CHANGE_SHORT,{'eval_args' => {
					'ci_path' => ['ci_path',{'display_id' => ci.display_id, 'id' => ci.id, 
					'name' => ci_string }]}, :path => ci.get_path, :title => ci_string, 'asset_state' => ci.state_name}, ci)
			result
		end

		def activity_sub_data(owner,description,short_desc,activity_data,log_for)
			{ :owner => owner, :description => description, :short_desc => short_desc, :activity_data => activity_data, :log_for => log_for }
		end

		def create_log(model_obj, data_hash)
	  	model_obj.activities.create(
	      :description => data_hash[:description],
	      :short_descr => data_hash[:short_desc],
	      :account => model_obj.account,
	      :user => data_hash[:owner],
	      :activity_data => data_hash[:activity_data]
	    ) if (model_obj && data_hash[:owner])
		end

end
