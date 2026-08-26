module SurveyHelper
  
	SATISFACTION_EXCEPTION_CODES = {
      101 => {
        img: "😃", img_url: "101.png", bg_color: "#E0F5F1", border_color: "#00A886", class_name: "csat_101", small_class_name: "small_csat_101"
      }, 201 => {
        img: "😐",  img_url: "201.png", bg_color: "#FFFBEF", border_color: "#FFC800", class_name: "csat_201", small_class_name: "small_csat_201"
      }, 301 => {
        img: "😡",   img_url: "302.png", bg_color: "#FFECF0", border_color: "#E43538", class_name: "csat_302", small_class_name: "small_csat_302"
      }
    }.deep_freeze

  SATISFACTION_CODES = {
	    101 => {
	      img: "😃", img_url: "101.png", bg_color: "#E0F5F1", border_color: "#00A886", class_name: "csat_101", small_class_name: "small_csat_101"
	    }, 102 => {
	      img: "😊",  img_url: "102.png", bg_color: "#F6F6FB", border_color: "#8F81C9", class_name: "csat_102", small_class_name: "small_csat_102"
	    }, 201 => {
	      img: "😐",  img_url: "201.png", bg_color: "#FFFBEF", border_color: "#FFC800", class_name: "csat_201", small_class_name: "small_csat_201"
	    }, 301 => {
	      img:"😟",  img_url: "301.png",  bg_color: "#FFF8F4", border_color: "#E86F25", class_name: "csat_301", small_class_name: "small_csat_301"
	    }, 302 => {
	      img: "😡",   img_url: "302.png", bg_color: "#FFECF0", border_color: "#E43538", class_name: "csat_302", small_class_name: "small_csat_302"
	    }
		}.deep_freeze

  EMAIL_QUESTION_STYLE = 'font-weight: 500; font-size: 14px; margin-bottom: 10px; margin-top: 30px; color: #202124'

  TAKE_SURVEY_BTN = 'background-color: #264966; background-image: linear-gradient(180deg, #264966 0%, #12344D 100%);
    								color: #fff;padding: 0px 10px;border: 1px solid #12344d;border-radius: 4px;font-weight: 600; font-size: 14px;
										line-height: 30px; display: inline-block; margin-top: 20px; text-decoration: none; max-width: 386px;
										white-space: nowrap; overflow: hidden; -ms-text-overflow: ellipsis; -o-text-overflow: ellipsis; text-overflow: ellipsis;'

	def self.render_survey_code(survey_type)
		survey_type.in?([2,3]) ? SATISFACTION_EXCEPTION_CODES : SATISFACTION_CODES
	end

  def self.transformed_emoticon(survey, q_id, count, value)
		(survey.migrated_survey? && survey.config[:primary_question_id] == q_id && count.in?([2, 3]) && value == 301) ? 302 : value
	end

  def self.render_content_for_placeholder(locals)
    action_view = ActionView::Base.with_empty_template_cache.new(ActionView::LookupContext.new(Rails.configuration.paths["app/views"]), {}, nil)
    action_view.class_eval do 
      include Rails.application.routes.url_helpers
      include Helpdesk::TicketNotifierHelper
    end
    
    action_view.render( :partial => "helpdesk/ticket_notifier/customer_satisfaction_survey",:locals => locals)
  end

  def self.stitched_response_data(sresult)
		old_survey = sresult.survey
		response_data = sresult.response_data
		if old_survey&.migrated_survey?
			followup_map = old_survey.config[:followup_map]
			question = old_survey.primary_question
			choices = question&.survey_question_choices
			choice_obj = choices&.find_by(emoticon: sresult.rating)
			pq_data = {question&.id => choice_obj&.id}
			response_data = response_data.present? ? pq_data.merge!(response_data) : pq_data
			if followup_map.present? && followup_map[sresult.rating].present?
				fq_id = followup_map[sresult.rating]
				followup_answer = sresult&.remark_note&.note_lite_body&.body || I18n.t('not_given')
				response_data[fq_id] = followup_answer
			end
		end
		response_data
	end
end