class Ember::UsersController < ApplicationController
    include Users::Helper

	def show
	   find_user(params[:id], params[:email])
    respond_to do |format|
    	format.json {
    		render :json => generate_response_hash(@user)
    	}
    end
	end

    private

    def generate_response_hash(user)
    {
      user:
      {
        id: user.id,
        name: user.try(:deactivated_name),
        job_title: user.job_title,
        primary_email: user.email,
        secondary_emails: user.secondary_emails,
        work_phone_number: user.phone,
        mobile_phone_number: user.mobile,
        department_id: user.departments.try(:last).try(:id),
        reporting_manager_id: user.reporting_manager_id,
        location_id: user.location_id,
        active: !user.deleted,
        avatar_url: user.avatar_url,
        created_at: user.created_at,
        updated_at: user.updated_at
      }
    }
  end
end
