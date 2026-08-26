# frozen_string_literal: true
class SurveyResultQuestionTransformer < Blueprinter::Transformer
  def transform(result_hash, object, options = {})
    result_hash[:questionnaire_responses] = if object.csat_survey_response?
      fetch_survey_question_response(object)
    else
      result_data = object.response_data
      object.question_response_data(result_data) if result_data.present?
    end
  end

  private

  def fetch_survey_question_response(item)
    language = User.current&.language || I18n.locale.to_s
    response_data = ::Csat::SurveyService.call(
      action: :survey_response,
      params: {
        survey_id: item.ss_survey_id,
        response_id: item.ss_response_id,
        language: language,
        include_survey: false,
        workspace_id: item.workspace_id
      })
    detailed_data = response_data.dig('detailed_data')
    return [] if detailed_data.blank?
    detailed_data.each_with_object([]) do |question_data, result|
      answers = fetch_answers_content(question_data['answer'], question_data['labels'])
      next if answers.blank?
      entry = {
        question: { question_text: CGI.unescapeHTML(question_data['question'].to_s) },
        answers: answers
      }
      entry[:others_answer] = [{ answer_text: CGI.unescapeHTML(question_data['others_answer'].to_s) }] if question_data['others_answer'].present?
      result << entry
    end
  end

  def fetch_answers_content(answers, labels)
    return if answers.nil?
    Array(answers).map do |answer|
      content = if labels.present?
        case answer
        when Integer then labels[answer - 1]
        when TrueClass then labels.second
        else labels.first
        end
      else
        answer
      end
      { answer_text: CGI.unescapeHTML(content.to_s) }
    end
  end
end
