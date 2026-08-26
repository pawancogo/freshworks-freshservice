# frozen_string_literal: true

module Ticket
  class ProblemsController < Ticket::ApplicationController
    include Ticket::ProblemConstants
    include DefaultLocaleConcern
    include Ticket::ItilCommonMethods
    include Ticket::AssociationCommonMethods

    skip_before_action :load_object
    before_action :load_ticket, only: [:index, :update]
    before_action :verify_permission, only: [:index, :update]
    before_action :check_user_privilege, only: [:update]
    before_action :delegator_validation, only: [:update]

    def index
      super
      build_index_response
      render '/response', status: :ok
    end

    def update
      if params[:type].eql?(LINK)
        link_problem
        render_associated_response(@ticket_delegator.problem.id)
      else
        unlink_problem
        head :ok
      end
    end

    private

    def load_all_items
      @items = current_account.problems.permissible(api_current_user).visible.exclude_archived_ws.order('created_at desc').includes(:itil_module_status)
    end

    def load_associated_items(item_ids: nil)
      # multi_association_erm_flag cleanup revisit
      item_ids = @ticket.problems_attribute_for_getter if index?
      @items = current_account.problems.where(id: item_ids)
    end

    def validate_filter_params
      params.permit(*PROBLEM_INDEX_FIELDS)
      @filter = Itil::AssociationFilterValidation.new(params, nil, true)
      render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
    end

    def build_index_response
      return super unless filter_list?
      options = { view: :association_list, root: cname.pluralize.to_sym, unescape_html: true, meta: { has_next: response.headers['Link'].present? }}
      @response_data = blueprint.render_as_hash(@items, options)
    end

    def validate_params
      params.permit(*PROBLEM_UPDATE_FIELDS)
      validation = Ticket::ProblemValidation.new(params, nil, true)
      render_errors(validation.errors, validation.error_options) and return unless validation.valid?
    end

    def link_problem
      Itil::MultiAssociationService.call(base_item: @ticket, associated_items: @ticket_delegator.problem.id, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:problem], action: :link)
    end

    def unlink_problem
      Itil::MultiAssociationService.call(base_item: @ticket, associated_items: @ticket_delegator.problem&.id, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:problem], action: :unlink)
    end

    def delegator_validation
      @ticket_delegator = Ticket::ProblemDelegator.new(@ticket, {problem_display_id: params[:id]})
      render_errors(@ticket_delegator.errors, @ticket_delegator.error_options) and return unless @ticket_delegator.valid?
    end

    def blueprint
      Problem::ProblemBlueprint
    end

    def root
      :problems
    end

    def user_privilege
      :view_problems
    end
  end
end
