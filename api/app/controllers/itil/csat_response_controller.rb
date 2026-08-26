# frozen_string_literal: true
class Itil::CsatResponseController < ApiApplicationController
  include ::ArchivalConcern
  before_action :load_entity, only: :index
  before_action_for_account :verify_ticket_permission, only: :show, mode: :itsm
  before_action_for_account :verify_ticket_permission_for_msp, only: :show, mode: :msp, unless: -> { Account.current.msp_client_acl? }
  before_action_for_account :verify_csat_survey_permission, only: :show, mode: :msp, if: -> { Account.current.msp_client_acl? }

  def show
    if @item.ss_response_id
      render_response(Csat::SurveyService.call(action: :survey_response, params: { survey_id: @item.ss_survey_id, response_id: @item.ss_response_id, language: current_user.language }))
    else
      @item.response_data = SurveyHelper.stitched_response_data(@item) if @item.survey.migrated_survey?
      render_view(SurveyResultBlueprint, @item, 200, {view: :response_data, root: :survey_result})
    end
  end

  def index
    load_objects
    render_view(SurveyResultBlueprint, @items, :ok, { view: :survey_recently_rated_user, root: :survey_results })
  end

  private
  def scoper
    current_account.survey_results
  end

  def load_objects
    super(@entity.survey_results.recently_rated_by_users.order(updated_at: :desc))
  end

  def load_entity
    @entity = current_account.tickets.find_by(display_id: params[:entity_id]) || fetch_archived_ticket(params[:entity_id])
    log_and_render_404 unless @entity
  end

  def admin_module
    true
  end

  def render_response(response)
    if response.key?(:success)
      status = :bad_request
    else
      status = :ok
      response[:ss_survey_result] = SurveyResultBlueprint.render_as_hash(@item, view: :survey_recently_rated_user)
    end
    render_data(response, status: status)
  end

  def validate_filter_params(additional_fields = [:entity_id])
    super
  end

  def verify_ticket_permission
    access_denied unless User.current.has_ticket_permission?(@item.surveyable)
  end
  alias_method :verify_ticket_permission_for_msp, :verify_ticket_permission

  def verify_csat_survey_permission
    access_denied unless privilege?(:csat_response_view, @item.surveyable)
  end
end
