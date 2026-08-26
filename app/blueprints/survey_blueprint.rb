class SurveyBlueprint < ApplicationBlueprint

  view :associated_skeleton do
    field :name do |item|
      Helpdesk::HtmlSanitizer.plain(item.name)
    end
    field :active
    field :workspace_id
  end

  view :central_heavy_fields do 
    field :feedback_options do |item|
      item.feedback_options || []
    end
  end

  view :public_show_view do
    include_view :associated_skeleton

    field :question do |item|
      Helpdesk::HtmlSanitizer.plain(item.config.dig(:question))
    end

    field :user_id do |item|
      item.user_id
    end

    field :thank_you_message do |item|
      Helpdesk::HtmlSanitizer.plain(item.config.dig(:thanks_msg))
    end

    field :order_of_options do |item|
      SurveyConstants::SURVEY_ORDERS.key(item.config.dig(:order))
    end

    field :survey_trigger_event do |item|
      SurveyConstants::SURVEY_SEND_WHILE.key(item.send_while)
    end

    field :regulate_count do |item|
      item.config.dig(:regulate)&.dig(:count)
    end

    field :regulate_expiry do |item|
      item.config.dig(:regulate)&.dig(:expiry)
    end

    field :migrated_survey do |item|
      item.migrated_survey?
    end

    field :options do |item|
      options = {}
      if item.config[:options]
        item.config[:options].each_with_index do |val, index|
          val.delete(:code)
          val[:follow_up_question] = Helpdesk::HtmlSanitizer.plain(val.delete(:question))
          options["option_#{(index + 1)}"] =  val
        end
      end
      options
    end
  end

  view :private_show_view do
    include_view :public_show_view
    field :has_response do |item|
      item.survey_response.exists?
    end
    association :survey_questions, name: :survey_questions,  blueprint: SurveyQuestionBlueprint,  view: :private_show_view
  end

  view :private_v4_show_view do
    include_view :associated_skeleton
    fields :user_id, :position
    field :link_text, name: :description
    field :thanks_msg do |item|
      Helpdesk::HtmlSanitizer.plain(item.config.dig(:thanks_msg))
    end
    field :survey_trigger_event do |item|
      SurveyConstants::SURVEY_SEND_WHILE.key(item.send_while)
    end
    field :condition_data do |item|
      item.config.dig(:condition_data)
    end
    field :csat_link_text do |item|
      item.config.dig(:csat_link_text)
    end
    field :rule_data do |item|
      item.config.dig(:rule_data).each do |rule|
        condition = rule['condition'][0]
        condition['operator'] = SurveyConstants::RULES_CONDITION_OPERATORS[condition['operator']]
        rule['action'].each do |action|
          action['name'] = SurveyConstants::RULES_ACTION_OPERATORS[action['name']]
        end
      end
    end
    field :thanks_img do |item|
      item.thanks_img&.id
    end
    field :thanks_img_meta do |item|
      {
        id: item.thanks_img&.id,
        name: item.thanks_img&.content_file_name,
        size: item.thanks_img&.content_file_size
      }
    end
    field :regulate_count do |item|
      item.config.dig(:regulate)&.dig(:count)
    end
    field :regulate_expiry do |item|
      item.config.dig(:regulate)&.dig(:expiry)
    end
    field :has_response do |item|
      item.survey_response.exists?
    end
    field :migrated_survey do |item|
      item.migrated_survey?
    end
    field :primary_question_id do |item|
      item.config[:primary_question_id]
    end
    field :followup_map do |item|
      item.config[:followup_map]
    end
    field :csat_link_question do |item|
      item.config.dig(:csat_link_question)
    end
    field :widget_questions do |item|
      question = item.widget_questions
      index = 0
      question.each_with_object([]) do |ques, list_array|
        index += 1
        list_array << {id: ques.id, question: ques.question,
                       type: SurveyConstants::QUESTION_TYPE[ques.question_type], position: index}
      end
    end
    association :survey_questions, name: :survey_questions,  blueprint: SurveyQuestionBlueprint,  view: :private_show_view
  end

  view :private_v4_show_support_view do
    include_view :associated_skeleton
    field :csat_link_text, if: ->(_field_name, item, _options) { item.config[:csat_link_text].present? } do |item|
      item.config.dig(:csat_link_text)
    end
    field :csat_link_question, if: ->(_field_name, item, _options) { item.config[:csat_link_question].present? } do |item|
      item.config.dig(:csat_link_question)
    end
    field :widget_type do |item|
      if item.config[:csat_link_text]
        :csat_link_text
      elsif item.config[:csat_link_question]
        :csat_link_question
      else
        :empty
      end
    end
    field :migrated_survey do |item|
      item.migrated_survey?
    end
    field :primary_question_id do |item|
      item.config[:primary_question_id]
    end
    association :survey_questions, name: :survey_questions,  blueprint: SurveyQuestionBlueprint,  view: :private_show_view
  end

  view :private_index_view do
    include_view :associated_skeleton
    field :user_name do |item|
      item.user.try(:name)
    end
    field :user_link do |item|
      user = item.user
      "<a href='/users/#{user&.id}' target='blank'>#{user&.name}</a>"
    end

    field :notification, if: ->(item, _options) { item.active } do |item|
      notification = {}
      # Added safe navigation here hence the global_ws will not have ticket notifications
      if item.send_while.eql?(SurveyConstants::SURVEY_SEND_WHILE["Ticket Closure"])
        notification["ticket_closed"] = Workspace.current.email_notifications.find_by(notification_type: Itil::EmailNotification::TICKET_CLOSED)&.requester_notification
      elsif item.send_while.eql?(SurveyConstants::SURVEY_SEND_WHILE["Ticket Resolution"])
        notification["ticket_resolved"] = Workspace.current.email_notifications.find_by(notification_type: Itil::EmailNotification::TICKET_RESOLVED)&.requester_notification
      end
      notification
    end
  end

  view :public_index_view do
    include_view :associated_skeleton
    field :user_id do |item|
      item.user_id
    end
  end

  view :default_survey_view do
    field :order do |item|
      "Bad to Good"
    end

    field :options do |item|
      survey_options = []
      SurveyConstants::SURVEY_RATINGS[item[:survey_type].to_i].each {|key,val|
      survey_options << {
        :code => val,
        :text => key , 
        :question => SurveyConstants::SURVEY_CONTENTS[key] }
      }
      survey_options.reverse
    end

    field :thanks_msg do |item|
      SurveyConstants::THANK_YOU_MSG
    end       
  end

  view :notification_view do
    field :notification do |item|
      notification = {}
      # Added safe navigation here hence the global_ws will not have ticket notifications
      if item[:send_while].eql?("Ticket Closure")
        notification["ticket_closed"] = Workspace.current.email_notifications.find_by(notification_type: Itil::EmailNotification::TICKET_CLOSED)&.requester_notification
      elsif item[:send_while].eql?("Ticket Resolution")
        notification["ticket_resolved"] = Workspace.current.email_notifications.find_by(notification_type: Itil::EmailNotification::TICKET_RESOLVED)&.requester_notification
      end
      notification
    end
  end

  # used in support_v2 portal
  view :support_show do
    fields :question
    field :thanks_msg, name: :thanks_message
    field :option_list, name: :choices
    field :csat_link_text do |item|
      item.config.dig(:csat_link_text)
    end
    field :questionnaire do |f|
      questions_list = f.survey_questions.includes(:survey_question_choices).order(:position).order('survey_question_choices.position')
      question = {}
      questions_list.pluck(:question, :id, 'survey_question_choices.option', 'survey_question_choices.id').each do |qn_label, qn_id, ans_label, ans_id|
        unless question[qn_id].present?
          qn_hash = {}
          qn_hash[:id] = qn_id
          qn_hash[:label] = qn_label
          qn_hash[:choices] = []
          question[qn_id] = qn_hash
        end
        choice = {}
        choice[:label] = ans_label
        choice[:id] = ans_id
        question[qn_id][:choices] << choice
      end
      question.values
    end
  end
end
