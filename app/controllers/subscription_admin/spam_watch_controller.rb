class SubscriptionAdmin::SpamWatchController < ApplicationController
  include AdminControllerMethods

  around_action :select_shard
  around_action :run_on_replica, only: :spam_details

  before_action :load_user,  only: [:spam_details, :internal_whitelist]
  before_action :set_current_account, only: [:block_user, :un_block_user]
  before_action :load_recent_tickets, :load_recent_notes, :load_recent_itil_notes, only: :spam_details


  def spam_details
    render :index
  end

  def block_user
    if params[:user_id]
      bulk_user_update_with_audit_logs(params[:user_id], {blocked: true, blocked_at: Time.zone.now })
      flash[:notice] = "User success fully blocked!"
    end
    redirect_back(fallback_location: root_path)
  end
  
  def hard_block
    if params[:user_id]
      User.where(id: params[:user_id]).update_all(blocked: true, blocked_at: "2200-01-01 00:00:00")
      flash[:notice] = "User success fully blocked!"
    end
    redirect_back(fallback_location: root_path)
  end

  def spam_user
    if params[:user_id]
      User.where(id: params[:user_id]).update_all(deleted: true, deleted_at: Time.now)
      flash[:notice] = "User success fully marked as Spam!"
    end
    redirect_back(fallback_location: root_path)
  end

  def un_spam_user
    if params[:user_id]
      User.where(id: params[:user_id]).update_all(deleted: false, deleted_at: nil)
      flash[:notice] = "User successfully removed from Spam!"
    end
    redirect_back(fallback_location: root_path)
  end

  def un_block_user
     if params[:user_id]
       bulk_user_update_with_audit_logs(params[:user_id], {blocked: false, blocked_at: nil })
      flash[:notice] = "User successfully unblocked!"
    end
    redirect_back(fallback_location: root_path)
  end

  def internal_whitelist
    item = WhitelistUser.new(:user_id => @user.id )
    item.account_id = @user.account_id
    if item.save
      flash[:notice] = "User ID #{params[:user_id]} Allowed"
      redirect_back(fallback_location: root_path)
    else
      flash[:notice] = "Adding Allowed User ID Failed"
      redirect_back(fallback_location: root_path)
    end
  end


  private

  def bulk_user_update_with_audit_logs(user_ids, params_hash)
    Array(user_ids).each { |user_id| User.find(user_id)&.update_column_with_audit_logs(params_hash) }
  end

    def load_recent_notes
      return unless "helpdesk_notes".eql?(params["type"])
      @spam_notes = []
      Helpdesk::Note.where(account_id: @user.account_id, user_id: @user.id).select(:id, :created_at)
        .order(id: :desc).limit(10).each_with_index do |note,index|
        @spam_notes[index] = {
          "created_at" => note.created_at,
          "new_body_html" => Helpdesk::NoteBody.where({ account_id: @user.account_id, note_id: note.id}).first.body_html
        }
      end
    end

    def load_recent_itil_notes
      return unless "itil_notes".eql?(params["type"])
      @spam_notes = []
      Itil::Note.where(account_id: @user.account_id, user_id: @user.id).select(:created_at, :body_html)
        .order(id: :desc).limit(10).each_with_index do |note,index|
        @spam_notes[index] = {
          "created_at" => note.created_at,
          "new_body_html" => note.body_html
        }
      end
    end

    def load_recent_tickets
      return unless "helpdesk_tickets".eql?(params["type"])
      @spam_tickets = []
      all_tickets = Helpdesk::Ticket.where({account_id: @user.account_id, 
        requester_id: @user.id}).order(id: :desc).limit(10)
      all_tickets.each_with_index do |ticket,index|
        @spam_tickets[index] = {
          "subject" => ticket.subject,
          "created_at" => ticket.created_at,
          "new_description_html" => Helpdesk::TicketBody.where({ account_id: @user.account_id, ticket_id: ticket.id}).first.description_html
        }
      end
    end

    def load_user
      @user = User.find(params[:user_id])
      @account = @user.account
      note_id = Helpdesk::Note.where(account_id: @user.account_id, incoming: 0).maximum(:id)
      @using_account = !(note_id.blank? or (note_id and Helpdesk::Note.find_by(id: note_id).created_at < 2.months.ago))
      @internal_whitelisted = !WhitelistUser.find_by(user_id: params[:user_id]).blank?
    end

  def set_current_account
    user = User.find(params[:user_id])
    Account.fetch_by_id(user.account_id)&.make_current if user.present?
  end

    def select_shard(&block)
      Sharding.run_on_shard(params[:shard_name]) do 
        yield 
      end
    end

    def check_admin_user_privilege
      check_user_previlege(:manage_admin)
    end 
end
