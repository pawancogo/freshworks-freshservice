module FulfillServiceRequestTestHelper
		include Cmdb::CmdbTestHelper
		include Catalog::ItemHelper
		include Cmdb::ProductHelper

		def fulfill_success_pattern(service_request, application_request = false)
      requests = application_request ? attached_application_requests(service_request) : attached_cmdb_requests(service_request)
      view = application_request ? :associated_apps : :associated_cis
      { success: true }.merge(Asset::RequestBlueprint.render_as_hash(requests || [], view: view, root: :associated_assets)).deep_stringify_keys
		end

  def attached_cmdb_requests(service_request)
    service_request.cmdb_requests.includes(item: [:user, :ci_type]).all
  end

    def attached_application_requests(service_request)
      service_request.application_requests.includes(:item)
    end

		def access_denied_pattern
			{
				"code"=>"access_denied", 
				"message"=>"You are not authorized to perform this action."
			}
		end

		def require_feature_pattern
			{
				"code"=>"require_feature", 
				"message"=>"The Cmdb,Service Catalog feature(s) is/are not supported in your plan. Please upgrade your account to use it."
			}
		end

		def create_department dept_name=nil
			Itil::Department.create!({ name: dept_name || Faker::Lorem.characters(number: 15) })
		end

		def create_department_user dep_id, req_id
			@account.department_users.create(:department_id => dep_id, :user_id => req_id)
		end

  def get_cmdb_requests
    @requested_item.reload.service_request.cmdb_requests
  end
end
