class SurveyHandle < ApplicationRecord
	self.primary_key = :id
  belongs_to_account
  	
  NOTIFICATION_VS_SEND_WHILE = {
    EmailNotification::TICKET_RESOLVED => Survey::RESOLVED_NOTIFICATION,
    EmailNotification::TICKET_CLOSED => Survey::CLOSED_NOTIFICATION
  }
  
  belongs_to :survey
  belongs_to :surveyable, :polymorphic => true
  belongs_to :response_note, :class_name => 'Helpdesk::Note'
  belongs_to :survey_result

  delegate :portal, :to => :surveyable

  extend HashUtil
  
  def self.create_handle(ticket, note, specific_include)  	
    create_handle_internal(ticket, 
      (specific_include) ? Survey::SPECIFIC_EMAIL_RESPONSE : Survey::ANY_EMAIL_RESPONSE , 
      note)
  end
  
  def self.create_handle_for_place_holder(ticket)    
    create_handle_internal(ticket, Survey::PLACE_HOLDER)
  end

  def self.create_handle_for_notification(ticket, notification_type)
    send_while = NOTIFICATION_VS_SEND_WHILE[notification_type]
    create_handle_internal(ticket, send_while) if send_while
  end
  
  # Method moved to helper
  def survey_url(ticket, rating)
    Rails.application.routes.url_helpers.support_customer_survey_url(id_token, Survey::CUSTOMER_RATINGS[rating], 
      :host => ticket.portal_host)
  end
  
  def create_survey_result(rating)
    clear_survey_result if survey_result
    
    build_survey_result({
      :account_id => survey.account_id,
      :survey_id => survey_id,
      :surveyable_id => surveyable_id,
      :surveyable_type => surveyable_type,
      :customer_id => surveyable.requester_id,
      :agent_id => response_note ? response_note.user_id : surveyable.responder_id,
      :group_id => surveyable.group_id,
      :response_note_id => response_note_id,
      :rating => rating
    })
    
    self.rated = true
    
    #Chose not to add support score at this point. Rather will do that when he gives
    #feedback (natural next step..)
    
    save
  end
  
  private
    def self.create_handle_internal(ticket, send_while, note = nil)      
      
      return nil unless ticket.account.survey.can_send?(ticket, send_while)
      s_handle = ticket.survey_handles.build({
        :id_token => digest_hash(ticket.id.to_s + Time.now.to_f.to_s).downcase,
        :sent_while => send_while
      })
      s_handle.account_id = ticket.account_id
      s_handle.survey_id = ticket.account.survey.id
      s_handle.response_note_id = note.id if note
      s_handle.save

      s_handle
    end
    
    def clear_survey_result
      survey_result.destroy
    end
    
end
