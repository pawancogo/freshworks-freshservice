class ServiceActivity < BaseWorker

  sidekiq_options :queue => :service_activity

  def perform args
    @account = Account.current
	process_activity(args[:activity],args[:destroyed])
	process_activity(args[:self_log]["activity"],args[:self_log]["destroyed"]) if args[:self_log]
  end

  private

	def process_activity(activity_hash,destroyed)
		begin
			if destroyed
				@account.activities.where(["notable_type = ? and notable_id = ?", activity_hash["notable_type"],activity_hash["notable_id"]]).delete_all
			else
				preprocess_data(activity_hash["activity_data"],@account)
				activity = @account.activities.build(activity_hash)
				activity.notable_id = activity_hash["notable_id"]
				activity.save
			end
		rescue  => e
			NewRelic::Agent.notice_error(e,{:description => "Error occured in MS activity creation", :module => activity_hash["notable_type"], :id => activity_hash["notable_id"], :account_id => @account.id, :key => activity_hash["description"]})
		end
	end

	def preprocess_data(activity_data,account)
		if activity_data.key?("eval_user")
			if activity_data["eval_user"]
				user_info = { "user_name" => ['responder_path',{'id' => activity_data["eval_user"],'name' => @account.users.find(activity_data["eval_user"]).name }]}
				activity_data["eval_args"] = activity_data["eval_args"] ? activity_data["eval_args"].merge(user_info) : user_info
			else
				activity_data["eval_args"] = { "user_name" => ['t',"none"] }
			end
			activity_data.delete("eval_user")
		end
	end
end