# frozen_string_literal: true
class Fdadmin::SpamWatchController < Fdadmin::DevopsMainController
  include AdminControllerMethods

  around_action :select_shard
  # can't use around_replica_for here because select_shard is overridden in this class
  around_action :run_on_replica, only: :spam_details

  before_action :set_current_account, only: [:spam_details, :internal_whitelist, :block_user, :unblock_user]
  before_action :load_user,  only: [:spam_details, :internal_whitelist]
  skip_before_action :check_admin_user_privilege
  # before_action :load_recent_tickets, :load_recent_notes, :load_recent_itil_notes, only: :spam_details
  # http://admin.freshservice-dev.com:3000/shard_1/spam_watch/2/helpdesk_tickets

  def spam_details
    result = {}
    if @user.blank?
      result[:errors] = 'User not found'
      status = :not_found
    else
      result[:user_name] = @user.name
      result[:user_id] = @user.id
      result[:email] = @user.email
      result[:agent] = @user.helpdesk_agent
      result[:account_name] = @account.name
      result[:account_id] = @user.account_id
      result[:revenue] = format_float_value(@account.subscription.cmrr)
      result[:account_state] = @account.subscription.state
      result[:lifetime_revenue] = format_float_value(@account.subscription_payments.sum(:amount))
      result[:internal_whitelisted] = @internal_whitelisted
      result[:user_whitelisted] = @user.whitelisted?
      result[:user_spam] = @user.spam?
      result[:user_blocked] = @user.blocked?

      if params[:type] == 'tickets'
        load_recent_tickets
        result[:tickets] = @spam_tickets
      elsif params[:type] == 'notes'
        load_recent_notes
        result[:notes] = @spam_notes
      else
        load_recent_itil_notes
        result[:notes] = @spam_notes
      end
      status = :ok
    end

    respond_to do |format|
      format.json do
        render json: result, status: status
      end
    end
  end

  def format_float_value(val)
    return val.to_s if val.is_a? Integer
    sprintf( "%0.01f", val)
  end

  def block_user
    result = {}
    if params[:user_id]
      bulk_user_update_with_audit_logs(params[:user_id], {blocked: true, blocked_at: Time.zone.now })
      result[:status] = "success"
    end

    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def hard_block
    result = {}
    if params[:user_id]
      User.where(id: params[:user_id]).update_all(blocked: true, blocked_at: "2200-01-01 00:00:00")
      result[:status] = "success"
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def spam_user
    result = {}
    if params[:user_id]
      User.where(id: params[:user_id]).update_all(deleted: true, deleted_at: Time.now)
      result[:status] = "success"
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def unspam_user
    result = {}
    if params[:user_id]
      User.where(id: params[:user_id]).update_all(deleted: false, deleted_at: nil)
      result[:status] = "success"
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def unblock_user
    result = {}
    if params[:user_id]
      bulk_user_update_with_audit_logs(params[:user_id], {blocked: false, blocked_at: nil })
      result[:status] = "success"
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def internal_whitelist
    result = {}
    item = WhitelistUser.new(user_id: @user.id )
    item.account_id = @user.account_id
    if item.save
      result[:status] = "success"
    else
      result[:status] = "error"
    end

    respond_to do |format|
      format.json do
        render json: result
      end
    end

  end

  private

    def load_recent_notes
      return unless "notes".eql?(params[:type])
      @spam_notes = []
      Helpdesk::Note.where(account_id: @user.account_id, user_id: @user.id).select(:id, :created_at)
        .order(id: :desc).limit(10).each_with_index do |note, index|
        @spam_notes[index] = {
          "created_at" => note.created_at,
          "new_body_html" => Helpdesk::NoteBody.where({ account_id: @user.account_id, note_id: note.id}).first.body_html
        }
      end
    end

    def load_recent_itil_notes
      return unless "itil notes".eql?(params[:type])
      @spam_notes = []
      Itil::Note.where(account_id: @user.account_id, user_id: @user.id).select(:created_at, :body_html)
        .order(id: :desc).limit(10).each_with_index do |note, index|
        @spam_notes[index] = {
          "created_at" => note.created_at,
          "new_body_html" => note.body_html
        }
      end
    end

    def load_recent_tickets
      return unless "tickets".eql?(params[:type])
      @spam_tickets = []
      all_tickets = Helpdesk::Ticket.where({account_id: @user.account_id, requester_id: @user.id}).order(id: :desc).limit(10)
      all_tickets.each_with_index do |ticket, index|
        @spam_tickets[index] = {
          "subject" => ticket.subject,
          "created_at" => ticket.created_at,
          "new_description_html" => Helpdesk::TicketBody.where({ account_id: @user.account_id, ticket_id: ticket.id}).first.description_html
        }
      end
    end

  def bulk_user_update_with_audit_logs(user_ids, params_hash)
    Array(user_ids).each { |user_id| User.find(user_id)&.update_column_with_audit_logs(params_hash) }
  end

  def set_current_account
    @account = Account.fetch_by_id(params[:account_id])&.make_current
  end

    def load_user
      @user = params[:user_id] ? User.find(params[:user_id]) : User.find_by(email: params[:email])
      return if @user.blank?
      @internal_whitelisted = WhitelistUser.find_by(user_id: @user.id).present?
    end

    def select_shard(&block)
      Sharding.admin_select_shard_of(params[:account_id]) do
        yield
      end
    end

    def check_admin_user_privilege
      check_user_previlege(:manage_admin)
    end
end
