# frozen_string_literal: true
class Import::Services::User
  
  attr_accessor :user_params,:occasional

	def initialize(params)
		@user_params = params[:user_params]
		@current_account = Account.current
		@occasional = params[:occasional]
	end

	def create_user
    begin
      user = find_user
      unless user.present?
          user = UserCreateService.new({user_params: @user_params}).call
      else
        # if user already exists
        # Added below user update will be failed if user email is obtained with blank through import
        unless @user_params[:helpdesk_agent].to_s.to_bool && @user_params[:email].blank?
            if @current_account.freshid_org_v2_enabled? || user.agent?
              # FreshID v2 account and FreshID v1 Agent
              @user_params.extract!(:helpdesk_agent, :role_ids) if user.agent?
                 user.split_freshid_attributes(@user_params)
            elsif @user_params[:helpdesk_agent].to_s.to_bool
               user.freshid = true
            end
            user.external_id = @user_params[:external_id] if @user_params[:external_id].present?
            user.assign_attributes(@user_params)
            user.save!
        end
      end
      if user.id and user.helpdesk_agent
        unless user.agent
          Agent.create(user_id: user.id, account_id: @current_account.id, occasional: @occasional)
                full_time_agent_added = true unless @occasional
        end
      end
    rescue => e
      FsLogger.import("User creation failed with #{e.message} for #{user_params[:email]}")
    end
      [user.id,full_time_agent_added]
	end

	private

  	def find_user
      # As of now, this service class is used only by service now. And external id column also used by servicenow alone, as temp fix we are making some 
      # changes to user find logic.
      if @user_params[:external_id].present?
        user = @current_account.all_users.find_by(external_id: @user_params[:external_id])
        #Temp fix to  check by user email also if user not finsd by external_id .
        user = UserEmail.find_by(email: @user_params[:email]).try(:user)    if !user and @user_params[:email].present?
      elsif @user_params[:email].present? 
        user = UserEmail.find_by(email: @user_params[:email]).try(:user)
      elsif @user_params[:import_id].present?
        user = @current_account.all_users.find_by(import_id: @user_params[:import_id])
  		end
  		user
  	end
end