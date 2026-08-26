class Ticket::TicketFieldsController < Ticket::ApplicationController
  skip_before_action :load_object, only: [:sources]
  before_action :load_source_field, :validate_params, only: [:sources]
  before_action :restrict_tkt_fld_index_request, only: [:index], unless: -> { private_api? }
  
  def sources
    build_ticket_source
    if @ticket_source.save
      @response_data = ::Ticket::TicketSourceBlueprint.render_as_hash(@ticket_source, view: :public_api, root: @source_field.name)
      render "/response", status: 201
    else
      render_errors(@ticket_source.errors)
    end
  end

  def index
    super
    render_view(Ticket::TicketFieldBlueprint, @items, :ok, {view: :public_api_ticket_fields, root: :ticket_fields})
  end

  private

    def set_time_zone
      Time.zone = ApiConstants::UTC
    end

    def validate_filter_params
      params.permit(:type, *ApiConstants::DEFAULT_INDEX_FIELDS) # We will allow pagination options, but they will be ignored, to be consistent with contact/company fields.
      errors = [[:type, :not_included]] if params.key?(:type) && ::Ticket::ApiTicketConstants::FIELD_TYPES.exclude?(params[:type])
      render_errors errors, list: ::Ticket::ApiTicketConstants::FIELD_TYPES.join(', ') if errors
    end

    def scoper
      condition = []
      condition << "field_type = \"#{params[:type]}\"" if params[:type]
      current_context.ticket_fields.where(condition.join(' AND ')).preload(:nested_ticket_fields)
    end

    def load_objects(items = scoper)
      # This method has been overridden to avoid pagination.
      @items = items
    end

    def validate_params
      params[cname].permit(:name)
      ticket_source_validation = Ticket::TicketFieldChoiceValidation.new(params[cname])
      render_custom_errors(ticket_source_validation, true) unless ticket_source_validation.valid?
    end

    def build_ticket_source
      @ticket_source = current_account.ticket_sources.build(ticket_source_params)
    end

    def ticket_source_params
      return { value: ticket_source_name } unless TicketConstants::SOURCE_KEYS_BY_NAME.key?(ticket_source_name)

      default_ticket_source_params
    end

    def default_ticket_source_params
      {
        value: ticket_source_name,
        choice_id: TicketConstants::SOURCE_KEYS_BY_NAME[ticket_source_name],
        default: true,
        field_type: Itil::FieldChoice::FIELD_TYPE[:ticket_source],
        visible: true
      }
    end

    def ticket_source_name
      params[cname][:name]
    end

    def load_source_field
      @source_field = current_account.ticket_fields.find_by(field_type: "default_source")
      log_and_render_404 if @source_field.nil?
    end

    def log_v2_requests_from_mkp?
      return false unless Account.current&.log_v2_calls_from_mkp? && index?
      Thread.current[:api_v1_blk] = !allowlist_mkp_header?(request.headers['x-mkp-source'])
      true
    end

    def restrict_tkt_fld_index_request
      return if Account.current.log_v2_calls_from_mkp? || allowlist_mkp_header?(request.headers['x-mkp-source'])
      log_and_render_404
    end
end
