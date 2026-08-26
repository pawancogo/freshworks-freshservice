module Software::ApplicationsTestHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper

  def source_hash
    Cmdb::ApplicationSource.limit(1000).pluck(:choice_id, :name).to_h
  end

  def construct_params (unwrapped, wrapped = false, restrict_workspace_params = false)
    unwrapped.merge!({ workspace_id: Workspace.primary_workspace_display_id }) if @controller.class.to_s.eql?('Software::ApplicationsController') && Current.private_api? && !unwrapped.key?(:workspace_id) && !restrict_workspace_params
    super(unwrapped, wrapped)
  end

	def create_application args = {}
		app_params = {
			name: args[:name] || Faker::Lorem.characters(number: 15),
			category_id: args[:category_id] || create_category.id,
			manufacturer_id: args[:manufacturer_id] || create_manufacturer.id,
			status_id: args[:status_id] || Cmdb::Application::STATUS_CODES.key(:managed),
			description: args[:description] || Faker::Lorem.words(number: 2).join(" "),
			notes: args[:notes] || Faker::Lorem.paragraph,
			user_id: args[:managed_by_id] || User.first.id,
			application_type: args[:application_type] || Cmdb::Application::APP_TYPES.key(:saas),
			workspace_id: args[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id,
			directory_ref_id: args[:directory_ref_id],
			instance_identifier: args[:instance_identifier] || '',
			config_id: args[:config_id] || '',
      device42_id: args[:device42_id] || Faker::Lorem.characters(number: 15),
			additional_data: args[:additional_data] || HashWithIndifferentAccess.new
		}
		app_params[:insights_enabled] = args[:insights_enabled] if args[:insights_enabled].present?
		app_params[:minimum_usage_threshold] = args[:minimum_usage_threshold] if args[:minimum_usage_threshold].present?
		Cmdb::Application.create!(app_params)
	end

  def create_license args = {}
    return nil if args[:application_id].blank?
    contract_type = args[:contract_type_id] || Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]
    contract_params = {
      name: args[:name] || Faker::Lorem.characters(number: 15),
      contract_id: args[:contract_id] || "spec-contract-#{SecureRandom.hex(8)}",
      contract_type: contract_type,
      current_data_attributes: (args[:current_data_attributes] ||= {}).merge({ cntr_type: contract_type, cost: args[:cost] || rand(1000), approver_id: args[:current_data_attributes].key?(:approver_id) ? args[:current_data_attributes][:approver_id] : ((@user.id if @user) || @agent.id) }),
      status: args[:status] || Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active],
      license_type: args[:license_type] || Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:volume],
      application_id: args[:application_id],
      vendor_id: args[:vendor_id] || @account.itil_vendors.first&.id,
	  workspace_id: args[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    }
    Cmdb::Contract.create!(contract_params)
  end

	def find_or_create_category(cat_name)
		category = Cmdb::ApplicationCategory.find_by(name: cat_name) if cat_name
		category = create_category(cat_name) unless category
		category
	end

	def create_category cat_name=nil
		Cmdb::ApplicationCategory.create!({ name: cat_name || Faker::Lorem.characters(number: 15) })
	end

	def find_or_create_manufacturer(name)
		manufacturer = Itil::Vendor.find_by(name: name) if name
		manufacturer = create_manufacturer(name) unless manufacturer
		manufacturer
	end
	
	def create_manufacturer manufact_name=nil
		Itil::Vendor.create!({ name: manufact_name || Faker::Lorem.characters(number: 15), vendor_type: 1, address_attributes: {zip: "10345"} })
	end

	def load_software(param)
		Directory::Software.find_by(param)
	end

	def construct_app_hash(action, app, private_request=false)
    if private_request
      app_hash = get_associations_json(app).merge!({
        'category' => app.category_name,
        'user_count' => app.users_count,
        'installation_count' => app.installation_count,
        'id' => app.id,
        'created_at' => app.created_at.iso8601,
        'updated_at' => app.updated_at.iso8601,
        'name' => app.name,
        'publisher_id' => app.manufacturer_id,
        'application_type' => Cmdb::Application::APP_TYPES[app.application_type].to_s,
        'managed_by_id' => app.user_id,
        'status' => Cmdb::Application::STATUS_CODES[app.status_id].to_s,
        'sources' => app.source_names,
        'allow_status_change' => app.allow_status_change,
        'workspace_id' => app.workspace_id,
      })
      if action.eql? :index
        managed_by = {
          'name' => app.manager&.deactivated_name
        }
      else
        managed_by = {
          'name' => app.manager&.deactivated_name,
          'avatar_url' => app.manager&.avatar_url,
          'id' => app.user_id,
          'value' => app.manager_name,
          'email' => app.manager_email
        }
				app_hash.merge!({'direct_integration_name' => app.integration_name})
      end
      managed_by = nil if !app.user_id.present?
      app_hash['managed_by'] = managed_by
      app_hash['custom_field'] = app.custom_field.compact unless action == :index
      app_hash['license_count'] = app.licenses.active.sum('license_count') if action.eql? :bulk_update
      app_hash.merge!({ 'directory_ref_id' => app.directory_ref_id, 'instance_identifier' => app.instance_identifier }) if Account.current.features_included?(FeatureConstants::CMDB) && Account.current.features_any?(FeatureConstants::SAAS_MANAGEMENT)
      additional_fields = {'description' => app.description, 'notes' => app.notes, 'additional_data' => construct_additional_data(app)}
      app_hash.merge!((action.eql? :index) ? { 'status_id' => app.status_id, 'contract_value' => app_contract_value(app), 'description' => app.description } : ((action.eql? :show) ? {'license_count' => app.licenses.active.sum('license_count')}.merge(additional_fields) : additional_fields))
    else
      app_hash = {
        'id' => app.id,
        'created_at' => app.created_at.utc.iso8601,
        'updated_at' => app.updated_at.utc.iso8601,
        'name' => app.name,
        'installation_count' => app.installation_count,
        'publisher_id' => app.manufacturer_id,
        'description' => app.description,
        'notes' => app.notes,
        'application_type' => Cmdb::Application::APP_TYPES[app.application_type].to_s,
        'status' => (Cmdb::Application::STATUS_CODES[app.status_id] || :discovered).to_s.humanize(capitalize: false),
        'managed_by_id' => app.user_id,
        'category' => app.category_name,
        'sources' => app.source_names,
        'user_count' => app.users.count(:id),
        'workspace_id' => app.workspace_id
        }
      app_hash.merge!('additional_data' => construct_additional_data(app))
		end
		app_hash.merge!( 'insights_enabled' => app.insights_enabled?, 'minimum_usage_threshold' => app.minimum_usage_threshold ) if Account.current.features_included?(FeatureConstants::CMDB) && Account.current.features_any?(FeatureConstants::SAAS_MANAGEMENT)
		app_hash
	end

  def construct_additional_data(app)
    {
      'overview' => app.overview,
      'graph_data' => app.graph_data,
      'last_sync_date' => app.last_sync_date.try(:iso8601)
    }
  end

  def app_contract_value(app)
    return nil if !app.managed?
    result = app.licenses.active.joins('inner join cmdb_contract_renewal_items line_item on line_item.account_id = cmdb_contract_renewals.account_id and line_item.renewal_id = cmdb_contract_renewals.id').where("line_item.allocation_type = #{Cmdb::Application::ALLOCATION_TYPE.key(:limit_users)}").select("SUM(cmdb_contract_renewals.cost) AS current_spend").first
    (result.nil? || result[:current_spend].nil?) ? nil : result[:current_spend].to_f
  end

  def construct_meta_hash(action, app)
    meta = {}
    meta["count"] = app.length.to_s if Software::ApplicationConstants::PAGINATED_ACTIONS.include?(action)
    return meta if !action.eql?(:index)
    redis_key = Redis::RedisKeys.key(:saas_cost_insights, @account.id)
    Cmdb::Application::STATUS_CODES.each { |_id, status| meta[status] = 0 }
    @account.cmdb_applications.select('status_id, count(*) as cnt').group(:status_id).each do |record|
      meta[Cmdb::Application::STATUS_CODES[record.status_id]] = record.cnt
		end
		current_spend = get_others_hash_key(redis_key, :current_spend)
		potential_savings = get_others_hash_key(redis_key, :potential_savings)
    meta[:current_spend] = current_spend.nil? ? nil : current_spend.to_f
    meta[:potential_savings] = potential_savings.nil? ? nil : potential_savings.to_f
    meta[:source_list] = source_hash if action.eql?(:index)
    meta.stringify_keys!
    meta
  end

  def calculate_potential_savings
    fetched_insight_apps = Cmdb::ApplicationInsight.usage_insights_apps(false)
    apps_util_info = Cmdb::ApplicationInsight.apps_utilization(fetched_insight_apps.map(&:application_id))
    savings = 0
    fetched_insight_apps.each do |app|
      app_id = app[:application_id]
      next if apps_util_info[app_id].blank? || apps_util_info[app_id][:is_unlimited]
      cost = (apps_util_info[app_id][:licenses_purchased] > 0) ? (apps_util_info[app_id][:amount_spent] / apps_util_info[app_id][:licenses_purchased]) : apps_util_info[app_id][:amount_spent]
      savings += (cost * app[:user_count]).round
    end
		(savings == 0) ? nil : savings
    end

  def calcualte_total_spend
    result = Cmdb::Contract.active
               .joins('INNER JOIN cmdb_contract_renewal_items line_item ON (cmdb_contract_renewals.account_id = line_item.account_id AND cmdb_contract_renewals.id = line_item.renewal_id)')
               .joins(:cmdb_application)
               .where('line_item.allocation_type = ? AND cmdb_applications.status_id = ? AND cmdb_contracts.account_id = ?',
               Cmdb::Application::ALLOCATION_TYPE.key(:limit_users),
               Cmdb::Application::STATUS_KEYS_BY_LABELS[:managed],
    @account.id)
    (result.first.present? && (result.first != 0.0)) ? result.first.to_f : nil
  end

	def app_index_pattern(expected_app_array=[], private_request = false)
		app_hash = { "applications" => [] }
		expected_app_array.each do |app|
			app_hash["applications"] << construct_app_hash(:index, app, private_request)
		end
		app_hash["meta"] = construct_meta_hash(:index,expected_app_array) if private_request
		app_hash
	end

	def app_show_pattern(expected_app, private_request = false)
		app_hash = { "application" => construct_app_hash(:show, expected_app,private_request) }
		app_hash["meta"] = construct_meta_hash(:show,expected_app) if private_request
		app_hash
	end

	def app_bulk_update_pattern(expected_app_hash = {}, args = {})
		app_hash = { "applications" => {} }
		succeeded = expected_app_hash["succeeded"].map do |succeeded_app|
			succeeded_app.reload
			construct_app_hash(:bulk_update, succeeded_app,true)
		end
		failed = expected_app_hash["failed"].map do |failed_app|
			{
				"id" => failed_app[:id],
				"errors" => {"id" => args[:error_id] || 'invalid_id'},
				"error_options" => { "id" => { failed_app[:errors].first.field.to_s => failed_app[:id].to_s, "code" => failed_app[:errors].first.code.to_s } }
			}
		end
		app_hash["applications"]["succeeded"] = succeeded.present? ? succeeded : []
		app_hash["applications"]["failed"] = failed.present? ? failed : []
		app_hash
	end
	def app_update_pattern(expected_app, private_request = false)
		expected_app.reload
		app_show_pattern(expected_app,private_request)
	end

	def installations_pattern_public(expected_array)
		installations_hash = { "installations" => []}
		expected_array.each do |installation|
			installations_hash["installations"] << installations_pattern_public_show(installation)["installation"]
		end
		installations_hash
	end

	def installations_pattern_public_show(installation)
		{
			"installation" => {
				"id" => installation.id,
				"created_at" => installation.created_at.utc.iso8601,
				"updated_at" => installation.updated_at.utc.iso8601,
				"installation_path" => installation.installation_path,
				"version" => installation.application_version,
				"installation_machine_id" => installation.config_item.display_id,
				"user_id" => installation.config_item.user_id,
				"department_id" => installation.config_item.department_id,
				"installation_date" => installation.installed_date.try(:utc).try(:iso8601)
			}
		}
	end

	def construct_invalid_app_id_hash invalid_app_id
		invalid_app_hash = {
			id: invalid_app_id,
			errors: { id: :invalid_id },
			error_options: { id: { id: invalid_app_id.to_s, code: :not_found } }
		}
		invalid_app_hash[:errors] = ErrorHelper.format_error(invalid_app_hash[:errors], invalid_app_hash[:error_options])
		invalid_app_hash
	end

	def construct_ignore_status_change_restricted_app_hash(restricted_app_id)
		restricted_app_id = {
			id: restricted_app_id,
			errors: { id: :application_ignore_status_change_restricted },
			error_options: { id: { id: restricted_app_id.to_s, code: :application_ignore_status_change_restricted } }
		}
		restricted_app_id[:errors] = ErrorHelper.format_error(restricted_app_id[:errors], restricted_app_id[:error_options])
		restricted_app_id
	end

	def feature_required_pattern args
		{
			"code" => "require_feature",
			"message" => "The #{args[:feature]} feature(s) is/are not supported in your plan. Please upgrade your account to use it."
		}
	end

	def get_associations_json(app)
		sideloads_hash = {}
		sideloads_hash["manufacturer"] = app.manufacturer_id.present? ? {"id" => app.manufacturer_id, "created_at" => format_date_for_cmdb_app_api(app.manufacturer.created_at), "updated_at" => format_date_for_cmdb_app_api(app.manufacturer.updated_at) , "name" => app.manufacturer.name, "user_id" => app.manufacturer.user_id} : {}
		sideloads_hash
	end

	def format_date_for_cmdb_app_api(date_val)
		date_val.iso8601 rescue nil
	end

	def create_app_source src_name=nil
		@account.cmdb_application_sources.create(value: src_name || Faker::Lorem.characters(number: 15))
	end

	def bulk_delete_pattern(app_ids)
		app_ids.map do |app_id|
			{
				"id" => app_id,
				"http_code" => 204
			}
		end
	end

	def construct_bulk_errors(error_hash)
		error_array = []
		error_hash.each do |error|
			error_array << bulk_error_pattern(error)
		end
		error_array
	end

	def bulk_error_pattern(error)
		{
			"id" => error[:id],
			"http_code" => error[:http_code],
			"error" => {
				"code" => error[:code],
				"field" => error[:field],
				"nested_field" => nil,
				"http_code" => error[:http_code],
				"message" => error[:message]
			}
		}
	end

  def app_summary_pattern(app)
    summary_hash = {
      "usage_overview" => {
        "active" => 0,
        "low_usage" => 0,
        "no_usage" => 0,
        "no_usage_data" => 0
      }
    }
    if @account.features? :contract
      summary_hash.merge!(
      {
        "utilization_overview" => 
        {
          "licenses_purchased" => 0,
          "user_count" => 0,
          "installation_count" => 0
        },
        "license_overview" =>
        {
          "total_contract_value" => 0
        }
      })
    end
    summary_hash

  end
end
