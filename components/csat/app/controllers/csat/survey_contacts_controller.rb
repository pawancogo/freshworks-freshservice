# frozen_string_literal: true

module Csat
  class SurveyContactsController < Csat::ApplicationController
    include ::Search::V2::AbstractController
    include Search::AutocompleteFallbackMethods

    skip_before_action :check_session, :check_privilege, :verify_authenticity_token, :ensure_proper_protocol, raise: false
    before_action :authenticate_request, prepend: true
    skip_before_action :load_object, only: [:api_search, :count, :bulk_contacts]
    before_action :validate_search_params, :initialize_search_parameters, only: :api_search
    before_action :permit_params, only: [:bulk_contacts, :identify_contact]
    before_action :validate_params, only: :bulk_contacts
    before_action :load_ticket_object, only: :identify_contact
    before_action :sanitize_params, :load_contacts, :load_bulk_tickets, only: :bulk_contacts
    before_action :load_survey_trigger_object, only: [:index, :count]

    def index
      super
      user_object = @items.first.respond_to?(:id)
      contacts = user_object ? SurveyContactBlueprint.render_as_hash(@items, view: :basic) : @items.map { |id| { 'id' => id } }
      response_data = {
        contacts: contacts,
        _links: generate_meta_links(@pagy)
      }
      render_data(response_data)
    end

    def count
      filter_query = load_filter_contacts
      render_data({ count: filter_query.count })
    end

    def show
      render_view(UserBlueprint, @item, :ok, { view: blueprint_view })
    end

    def api_search
      search_items
      render_data(UserBlueprint.render_as_hash(@items, view: blueprint_view))
    end

    def identify_contact
      render_view(SurveyContactBlueprint, @item, :ok, { view: :channel_contact, transaction_id: @transaction_id, ticket: @ticket, placeholders: @token_validator.get_payload_value('placeholder_tags') })
    end

    def bulk_contacts
      render_data({ contact_infos: fetch_bulk_contact_info })
    end

    private

    def scoper
      current_account.users
    end

    def load_object
      @item = current_account.all_users.find_by(id: params[:id] || params[:contact_id])
      log_and_render_404 unless @item
    end

    def blueprint_view
      :basic_with_suffix_name
    end

    def api_current_user
      @current_user ||= valid_current_action? ? set_current_user : set_system_user
    end

    def set_current_user
      scoper.find_by(id: @token_validator.get_value('user_id'))&.make_current
    end

    def validate_params
      bulk_contact_validation = SurveyContactValidation.new(params[cname], nil, true)
      render_errors(bulk_contact_validation.errors, bulk_contact_validation.error_options) unless bulk_contact_validation.valid?
    end

    def accessible_permit_keys
      "Csat::Constants::#{action_name.upcase}_FIELDS".constantize
    end

    def sanitize_params
      @contacts_data = params[cname][:contacts]
      @contact_ids = @contacts_data.map { |contact| contact[:id] || contact[:contact_id] }
      @ticket_ids = @contacts_data.map { |contact| contact[:transaction_id].to_s.split('__').last }.compact
    end

    def load_ticket_object
      ticket_display_id = @ticket_display_id || params[:transaction_id]
      return unless ticket_display_id
      @transaction_id = ticket_display_id
      @ticket = current_account.tickets.find_by(display_id: ticket_display_id.to_s.split('__').last)
      log_and_render_404 unless @ticket
    end

    def load_contacts
      @items = scoper.where(id: @contact_ids).index_by(&:id)
    end

    def load_bulk_tickets
      return if @ticket_ids.blank?
      @tickets = current_account.tickets.where(display_id: @ticket_ids).index_by(&:display_id)
    end

    def fetch_bulk_contact_info
      @contacts_data.map do |contact|
        contact_id = (contact[:id] || contact[:contact_id]).to_i
        next unless @items.key?(contact_id)
        transaction_id = contact[:transaction_id]
        blueprint_view = { view: :channel_contact, scheduled: transaction_id.blank?, transaction_id: transaction_id, placeholders: @token_validator.get_payload_value('placeholder_tags')}
        blueprint_view[:ticket] = @tickets[transaction_id.to_s.split('__').last.to_i] if transaction_id
        SurveyContactBlueprint.render_as_hash(@items[contact_id], blueprint_view)
      end.compact
    end

    def load_survey_trigger_object
      @survey_trigger = current_account.survey_triggers.find_by(id: @token_validator.get_payload_value('audience')['audience_id'])
      log_and_render_404 unless @survey_trigger
    end

    def load_objects
      items = load_filter_contacts
      @pagy, @items = items.is_a?(Array) ? pagy_array(items, items: per_page, page: page) : pagy_countless(items, items: per_page, page: page)
    end

    def load_filter_contacts
      FilterContacts.new(@survey_trigger).filter_records
    end

    def per_page
      params[:per_page] || Constants::PER_PAGE
    end

    def generate_meta_links(pagy)
      meta = { next: nil, prev: nil, count: nil }
      meta[:next] = generate_link(page + 1) if pagy.next.present?
      meta[:prev] = generate_link(page - 1) if pagy.prev.present?
      meta[:count] = { href: "https://#{current_account.full_domain}/api/_/csat/contacts-count" }
      meta
    end

    def generate_link(page_number)
      { href: "https://#{current_account.full_domain}/api/_/csat/contacts?page=#{page_number}&per_page=#{per_page}" }
    end

    def set_system_user
      current_account.system_user_from_cache
    end

    def valid_current_action?
      %w(show api_search).include?(action_name)
    end

    def authenticate_request
      @token_validator = TokenValidator.new(request.headers['Authorization']&.split(' ')&.last)
      @token_validator.validate || render_error_and_return(:unauthorized_error, 401)
    end

    def search_items
      @items = agent_sql and return if params[:q].blank?
      begin
        search(esv2_agent_models) do |results|
          @items = results
        end
      rescue
        params[:q] = @search_key
        @items = agent_sql.where(itil_agents_conditions)
      end
    end

    def agent_sql
      current_account.all_users.technicians.unblocked.select(["id, name, #{User.last_name}, delta, deleted"]).limit(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page])
    end

    def initialize_search_parameters
      super
      @klasses            = search_klasses
      @search_context     = search_context
      @no_render          = true
      @fallback           = true
    end

    def esv2_agent_models
      {
        'user' => { model: 'User', associations: [] }
      }
    end

    def search_klasses
      Array('User')
    end

    def search_context
      :requester_autocomplete
    end

    def validate_search_params
      params.permit(ApiConstants::DEFAULT_SEARCH_FIELDS)
      render_errors({ errors: 'Missing query params'}) and return unless params[:q]
    end

    def construct_es_params
      super.merge({ helpdesk_agent: true })
    end
  end
end
