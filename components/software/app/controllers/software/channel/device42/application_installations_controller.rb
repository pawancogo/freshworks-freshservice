# frozen_string_literal: true
module Software
  module Channel
    module Device42
      class ApplicationInstallationsController < Software::ApplicationInstallationsController
        include Cmdb::ApiCmdbHelper
        include AsyncApiJobsHelper
        include CommonConcern
        skip_before_action :before_load_object, :load_object, only: [:destroy, :upsert_installations]
        skip_before_action :add_additional_credits
        before_action :load_application, only: [:create, :destroy, :upsert_installations]
        before_action :permit_params, only: [:create, :update]
        before_action :validate_params, only: [:create, :destroy, :update, :upsert_installations]
        before_action :delegator_validation, :sanitize_params, :build_object, only: [:create]
        before_action :load_objects, only: [:destroy]
        before_action :validate_invalid_ids, only: [:destroy]

        def update
          if @item.update(params[cname])
            render_view(Software::ApplicationInstallationBlueprint, @item, :ok, { view: :public_api_installations, root: :installation })
          else
            render_custom_errors
          end
        end

        def upsert_installations
          request_id = request.uuid
          update_job_details_in_redis(Account.current.id, request_id, { 'status_id': ASYNC_API_JOB_STATUSES['QUEUED'], 'user_id': @current_user.id})
          store_in_s3('request', request_id, { installations: params[cname][:installations], application_id: @application.id })
          SidekiqWorker.enqueue(Software::ApplicationInstallationsUpsert, { request_id: request_id, action: 'upsert_installations' })
          @response_data = async_api_response(request_id)
          status = :accepted
          render '/response', status: status
        end

        private

        def before_load_object
          load_application
        end
      end
    end
  end
end
