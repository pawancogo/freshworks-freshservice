class Project::TaskCommentsController < ApplicationController

	include ServiceHelpers::ServiceHandler

	before_action { |c| c.requires_feature :project }

	before_action :whitelist_mentioned_users, only: [:create]

	def destroy
		params[:check_ownership] = 1 unless current_user.privilege?(:manage_all_projects)
		render :json => forward_request
	end

	private

	def whitelist_mentioned_users
		valid_emails = params[:task_comment][:comment].split.select { |c| c.slice!(0) if c.starts_with?('+') and !!(c.match(EMAIL_VALIDATOR)) }
		if valid_emails.present?
			mentioned_users = load_users_for_email(valid_emails) 
			valid_ids = mentioned_users.select{|u| u.privilege?(:view_projects)}.map(&:id)
			params[:task_comment][:mention_ids] = valid_ids.join(",")
		end
	end

	def load_users_for_email emails
		current_account.users.technicians.where(email: emails)
	end
end