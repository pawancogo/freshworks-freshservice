class UpdateProjectModule < BaseWorker
  include Rails.application.routes.url_helpers
  sidekiq_options :queue => :update_project

  def perform args
    begin
      args.symbolize_keys!
      remove_data(args) unless args[:signup] # Agent deletion
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
    end
  end

  private

  def remove_data params
    account = Account.current
    user = account.users.find(params[:current_user_id])
    headers = {:account => account, :user => user, :shard => ActiveRecord::Base.current_shard_selection.shard }
    response = ServiceHelpers::ServiceHandler.make_adhoc_call(remove_data_projects_path, "PUT", headers, params[:data])
    unless response["errors"].blank?
      Rails.logger.debug "Error:: #{response['errors']}" 
      puts "Error:: #{response['errors']}"
    end
  end


end
