# frozen_string_literal: true
module Ticket
  module Suggest
    class InitiatingChangesController < Ticket::ApplicationController
      before_action :load_object, only: [:index, :preview]
      before_action :access_denied, only: [:index, :preview], unless: :freddy_privilege?
      before_action :validate_url_params, only: [:preview]
      before_action :validate_ticket_type, only: [:index, :preview]

      # GET /api/_/tickets/:id/suggest/initiating-change
      def index
        response = get_initiating_change_suggestions
        return unless response.success?
        closed_change_ids = process_suggested_change_ids(response.body['initiating-changes'])
        @response_data = { 'initiating_changes': { 'closed': closed_change_ids } }
        cache_initiating_change_suggestions(closed_change_ids) if Account.current.mee_sts_improvements?
        render '/response'
      end

      # GET /api/_/tickets/:id/suggest/initiating-change/preview?ids=18,44,33,16,48&include=requester
      def preview
        @items = get_permissible_changes(params[:ids], :display_id)
        render_view(Change::ChangeBlueprint, @items, 200, { view: :initiating_change_preview, root: :changes, include: params[:include]})
      end

      private

      def cache_initiating_change_suggestions(closed_change_ids)
        Ticket::SuggestInitiatingClosedChange.new(ticket: @item).cache_initiating_change_suggestions(closed_change_ids)
      end

      def load_object
        @item = scoper.find_by(display_id: params[:id])
        log_and_render_404 unless @item
      end

      def scoper
        current_account.tickets
      end

      def freddy_privilege?
        current_user.privilege?(:initiating_change_suggester, @item)
      end

      def validate_url_params
        params.permit(:ids, :include, *ApiConstants::DEFAULT_INDEX_FIELDS)
        params[:ids] = params[:ids].split(',').map!(&:to_i)
        validation = InitiatingChangesValidation.new(params)
        render_errors(validation.errors, validation.error_options) unless validation.valid?
      end

      def preload_associations
        associations = []
        associations << :requester_only_fetch_name if params[:include]&.split(',')&.include?('requester')
        associations
      end

      def load_changes(change_ids, id_column = :id)
        Account.current.itil_changes.where(where_cond(change_ids, id_column)).visible.permissible(User.current)
      end

      def where_cond(change_ids, id_column = :id)
        { id_column => change_ids, :workspace_id => @item.workspace_id, :status => Itil::ChangeConstants::CLOSED }
      end

      def get_initiating_change_suggestions
        body = construct_request_body
        Rails.logger.info "Initiating Change Suggestions ML with request body :: #{body.to_json}"
        response = MlServiceProxy.new(url: request_url, request_method: :post, body: body, additional_headers: additional_headers).call
        Rails.logger.info "Initiating Change Suggestions ML response :: #{response.body}"
        Rails.logger.info "Initiating Change Suggestions ML response request-id :: #{response.headers['x-request-id']}"
        response
      end

      def process_suggested_change_ids(change_hsh)
        change_ids = change_hsh.sort_by { |hsh| hsh['score'] }.reverse.map { |hsh| hsh['change_id'].to_i } if change_hsh
        change_ids.blank? ? [] : get_permissible_changes(change_ids, :id).map(&:display_id).take(30)
      end

      def get_permissible_changes(change_ids, id_column)
        changes_by_id_column = load_changes(change_ids, id_column).includes(preload_associations).group_by(&id_column)
        ordered_ids = (change_ids.map(&:to_i)) & changes_by_id_column.keys
        ordered_ids.map { |id| changes_by_id_column[id].first }
      end

      def construct_request_body
        {
          ticket_id: @item.display_id,
          ticket_type: @item.ticket_type,
          subject: @item.subject,
          description: @item.description,
          created_at: @item.created_at.in_time_zone(Account.current.time_zone)
        }
      end

      def request_url
        "#{MlServiceConfig[:ml_base_path]}#{MlServiceConfig[:freddy_advice][:initiating_change_suggestion_path]}"
      end

      def additional_headers
        { 'account-id' => Account.current.id, 'workspace-id' => @item.workspace_id }
      end

      def validate_action_feature?
        %w(index preview).include?(params[:action])
      end

      def requires_feature_for_index
        render_request_error(:require_feature, 403, feature: :freddy_copilot) unless FreddyConfigs.initiating_change_suggester_enabled?
      end

      def validate_ticket_type
        render_data({code: I18n.t('application_errors.bad_request'), message: I18n.t('helpdesk.flash.invalid_ticket_type')}, status: 400) unless @item.incident? || @item.major_incident?
      end
      alias_method :requires_feature_for_preview, :requires_feature_for_index
    end
  end
end
