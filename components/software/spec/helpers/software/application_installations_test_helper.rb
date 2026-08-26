module Software::ApplicationInstallationsTestHelper

	def create_department dept_name=nil
		Itil::Department.create!({ name: dept_name || Faker::Lorem.characters(number: 15) })
	end

	def create_installation args={}
		app = args[:application] || create_application
		computer = @account.ci_types.computer
		ci_params = {ci_type_id: computer.id}
		ci_params[:department_id] = args[:department_id] if args[:department_id]
		ci_params[:name] = args[:ci_name] if args[:ci_name]
		ci_params[:user_id] = args[:user_id] if args[:user_id]
  		inst_mach = args[:config_item] || create_config_item(ci_params)
  		app_version = args[:app_version] || '1.1.1'
  		installed_date = args[:installed_date] || Time.zone.now.to_fs(:db)
  		installation_path = args[:installation_path] || 'installation/path/of/application'
  		created_at = args[:created_at]
  		updated_at = args[:updated_at]
		Cmdb::ApplicationInstallation.create!({config_item_id: inst_mach.id, application_id: app.id, application_version: app_version, installed_date: installed_date, installation_path: installation_path, created_at: created_at, updated_at: updated_at})
	end

  def app_installations_pattern(action, installations = [], sideloads = [])
    response = { action =>
      installations.map do |installation|
        installed_date, created_at, updated_at = get_time_attributes(installation, action == 'installations')
        {
          id: installation.id,
          application_id: installation.application_id,
          asset_id: installation.config_item_id,
          version: installation.application_version,
          installed_date: installed_date,
          installation_path: installation.installation_path,
          created_at: created_at,
          updated_at: updated_at
        }.stringify_keys.merge(get_sideloads_json(sideloads, installation))
      end
    }
    (action == 'installations') ? response.merge({ "meta" => { "count" => installations.count.to_s } }) : response
  end

  def get_time_attributes(installation, is_installation)
    if is_installation
      [ installation.installed_date.utc.to_date.to_s, installation.created_at.iso8601, installation.updated_at.iso8601 ]
    else
      [ installation.installed_date.utc.iso8601, installation.created_at.utc.iso8601, installation.updated_at.utc.iso8601 ]
    end
  end

	def get_sideloads_json(sideloads, inst)
		sideloads_hash = {}
		sideloads.each do |sideload|
			if sideload == 'asset'
				sideloads_hash["asset"] = inst.config_item_id.present? ? {
					"id" => inst.config_item.display_id,
					"name" => inst.config_item.name,
					"ci_type_id" => inst.config_item.ci_type_id,
					"impact" => inst.config_item.impact,
					"user_id" => inst.config_item.user_id,
					"department_id" => inst.config_item.department_id,
					"agent_id" => inst.config_item.agent_id,
					"group_id" => inst.config_item.group_id,
					"location_id" => inst.config_item.location_id,
					"usage_type" => inst.config_item.usage_type
					} : {}
			elsif sideload == 'user'
				sideloads_hash["user"] = inst.config_item.user.present? ? {
					"id" => inst.config_item.user_id,
					"name" => inst.config_item.user.name,
					"email" => inst.config_item.user.email,
					"mobile" => inst.config_item.user.mobile,
					"phone" => inst.config_item.user.phone
					} : {}
			elsif sideload == 'department'
				sideloads_hash["department"] = inst.config_item.department.present? ? {
					"id" => inst.config_item.department_id,
					"created_at" => inst.config_item.department.created_at.utc.iso8601,
					"updated_at" => inst.config_item.department.updated_at.utc.iso8601,
					"name" => inst.config_item.department.name,
					"head_id" => inst.config_item.department.head_id,
					"prime_user_id" => inst.config_item.department.prime_user_id
					} : {}
			elsif sideload == 'app'
				sideloads_hash["app"] = inst.application.present? ? {
					"id" => inst.application_id,
					"name" => inst.application.name,
					"manufacturer_id" => inst.application.manufacturer_id,
					"status_id" => inst.application.status_id,
					"category_id" => inst.application.category_id,
					"created_at" => inst.application.created_at.utc.iso8601,
					"updated_at" => inst.application.updated_at.utc.iso8601
					} : {}
			end
		end
		sideloads_hash
	end
end
