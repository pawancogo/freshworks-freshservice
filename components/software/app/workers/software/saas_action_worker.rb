# frozen_string_literal: true
class Software::SaasActionWorker < BaseWorker
  sidekiq_options queue: :saas_actions

  include Catalog::RequestedItemCommonMethods
  include Itil::OthersRedis

  def perform(args)
    @account = Account.current
    args = HashWithIndifferentAccess.new(args)
    @current_user = User.find(args[:current_user_id]).make_current
    redis_key = args.delete(:redis_key)
    requested_for_users = args.delete(:user_ids)
    service_request_ids, failed_ids = [], []
    requested_for_users.each do |id|
      args[:requested_for_id] = id
      begin
        service_request_ids << build_service_request(args)
      rescue => e
        Rails.logger.error "Error during SaaS Action SR creation in Account: #{@account.id}, Error: #{e.message}, args: #{args}"
        failed_ids << args[:requested_for_id]
      end
    end
    set_others_hash_keys(redis_key, { status: 'completed', success: service_request_ids, failure: failed_ids })
    ensure
      User.reset_current
  end

  private

  def build_service_request(args)
    @item = @account.catalog_items.active.find(args[:id])
    ticket_hash = construct_ticket_hash args
    @service_request = @account.service_requests.build(ticket_hash)
    requested_item_values = args[:requested_item_values].values.deep_dup
    requested_item_values.each do |values|
      is_parent = (@item.id == values[:item_id].to_i)
      next unless is_parent || values[:selected]
      @service_request.build_requested_catalog_items(@item, values, is_parent)
    end
    raise 'Unable to build service request' if @service_request.errors.present?
    return @service_request.id if @service_request.save_ticket
  end

  def construct_ticket_hash(args)
    requested_for = User.find(args[:requested_for_id]) if args[:requested_for_id].present?
    subject = construct_ticket_subject(@current_user, requested_for, @item, args[:requested_item_values]["#{@item.display_id}"])
    source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone] if @current_user.agent? && requested_for && (requested_for.email != @current_user.email)
    ticket_hash = build_hash(@current_user, requested_for, subject)
    ticket_hash.merge!(source: source) if source
    ticket_hash.merge!(workspace_id: @item.workspace_id)
    ticket_hash
  end
end
