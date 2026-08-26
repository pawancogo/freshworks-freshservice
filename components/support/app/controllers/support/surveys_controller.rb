class Support::SurveysController < ApplicationController

  skip_before_action :check_privilege
  before_action :authenticate_survey, :except => [:create_for_portal]
  before_action :load_survey, :except => [:create_for_portal], if: -> { new_survey? && !preview_link? }
  before_action :load_portal, :load_config,  only: [:new, :create, :fill_survey], if: :new_survey?
  before_action :init_survey_object,        only: [:new,:create], if: [ :new_survey?, :preview_link? ]
  before_action :validate_old_survey,       only: :new, unless: :new_survey?
  before_action :set_rating,                  only: :update_rating, if: -> { @survey.migrated_survey? }
  
  include ::Bot::SurveyMethods
  include SupportTicketControllerMethods
  include JwtUtil

  def new
    @rules = @survey&.survey_rule_response
    if new_survey? 
      send_error and return if !preview_link? && @survey_result.rating?
      @token = params[:survey_code]
      @survey_json = SurveyBlueprint.render_as_json(@survey, view: :private_v4_show_support_view) if @survey.migrated_survey?
    else
      send_error and return if @survey_handle.rated?
      @rating = Survey::CUSTOMER_RATINGS_BY_TOKEN.fetch(params[:rating], Survey::HAPPY)
      @account = Account.fetch_by_id(@survey_handle.survey[:account_id])
    end
    render :partial => new_survey? ? 'csat_question' : 'new'
  end

  def fill_survey
    send_error and return if survey_rated?
    @rules = @survey.survey_rule_response
    @token = params[:survey_code]
    @survey_json = SurveyBlueprint.render_as_json(@survey, view: :private_v4_show_support_view)
    render partial: 'csat_question'
  end
  
  def create
    @rating = params[:rating]
    if new_survey?
      unless preview_link?
        if @survey.migrated_survey?
          set_rating
          update_rating { return }
          add_feedback(params[:survey_remark]&.[](:feedback))
        else
          send_error and return if survey_rated?
          add_feedback
        end
      end
    else
      survey_result = @survey_handle.create_survey_result (@rating.to_i * 100 + 1)
      if survey_result
        @survey_handle.survey_result.add_feedback(params[:survey][:feedback]) unless params[:survey][:feedback].blank?
        @survey_handle.destroy
      end
    end
    render partial: new_survey? ? 'csat_thankyou' : 'index'
  end
  
  def create_for_portal

    @ticket = current_account.tickets.find_by(display_id: params[:ticket_id])
    unless can_access_support_ticket?
      access_denied
    else
      add_survey_feedback
      redirect_back(fallback_location: root_path)
    end
  end

  protected

    def survey_rated?
      !preview_link? && (@survey_result.rating? || @survey_result.response_data?)
    end

    def new_survey?
      @new_survey
    end

    def load_portal
      @portal = current_account.main_portal_from_cache
    end

    def load_config
      if preview_link?
        @survey_config = @survey_info[:config]
        @survey = current_account.surveys.includes(survey_questions: :survey_question_choices).find(@survey_config[:id]) if @survey_config[:id].present?
      else
        @survey_config = @survey.config
      end
    end

    def update_rating
      send_error and yield if @survey_result.rating?
      @survey_result.update(rating: @rating)
    end

    def preview_link?
      @survey_info[:preview]
    end

    def init_survey_object
      @survey = Survey.new(config: @survey_config) unless @survey.present?
    end

    def validate_old_survey
      if @survey_handle.survey.options_count != 3
        @rating = Survey::CUSTOMER_RATINGS.key(params[:rating]).to_s
        render :partial => 'index' and return 
      end
    end

    def load_survey
      @survey_result = SurveyResult.find(@survey_info[:result_id])
      @survey = @survey_result.survey if @survey_result
    end

    def authenticate_survey
      @survey_handle = current_account.survey_handles.find_by(id_token: params[:survey_code])
      unless @survey_handle
        @survey_info = decode_jwt_token(params[:survey_code])
        if @survey_info
          @survey_info = @survey_info[0]
          @survey_info.deep_symbolize_keys!
          @new_survey = true and return 
        end
      end
      send_error unless @survey_handle
    end

    def send_rating_error
      flash[:notice] = I18n.t('support.surveys.invalid_feedback')
      redirect_to root_path
    end
    
    def send_error
      flash[:notice] = I18n.t('support.surveys.feedback_already_done')
      redirect_to root_path
    end

    def render_thanks
      render :partial => 'csat_thankyou'
    end

    def set_rating
      @rating = rating_info
    end
end
