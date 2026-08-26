class Va::Handlers::FreddySuggest < RuleEngine::Handlers::RuleHandler
  def matches(evaluate_on)
    evaluate_rule(evaluate_on)
  end

  private

  def thanks_note(evaluate_on)
    ml_config = MlServiceConfig[:thank_you_detector]
    note = evaluate_on.public_notes.last
    note_content = note.try(:body)
    Rails.logger.info "Freddy Request for ticket_id #{evaluate_on.id} EXITING as note body is empty" and return false unless note_content.present?
    data = {
              product: ml_config[:product_name],
              account_id: Account.current.id,
              text: note_content,
              request_id: evaluate_on.id,
              options: {
                  ticket_status: evaluate_on.status_name
              }
           }
    headers = {'Content-Type' => ml_config[:content_type]}
    Rails.logger.info "Freddy Request:evaluate_on=#{evaluate_on.id}, request_params=#{data.inspect}"
    begin
      client = ServiceHelpers::ServiceClient.new(headers, data.to_json, ml_config[:request_type], ml_config[:url], :thank_you_detector)
      response = client.make_request
      Rails.logger.info("Freddy Request:evaluate_on=#{evaluate_on.id}, response=#{response.inspect}")
      resp = JSON.load(response)
      Rails.logger.info("Freddy Request: resp_json=#{resp.inspect}")
      result = resp['confidence'] >= ml_config[:confidence_threshold] && resp['reopen'].zero?
      FsLogger.workflow("a:#{Account.current.id}, eid:#{evaluate_on.id}, est:#{evaluate_on.status_name}, nid:#{note.id}, ty:#{Va::Constants::LOG_TYPE[:freddy_suggest]}, cp:#{resp['confidence']}, reopen:#{resp['reopen']}, res:#{result}")
      result
    rescue Circuitbox::ServiceFailureError, Circuitbox::OpenCircuitError => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.info("Freddy Request retries exhausted on Exception:evaluate_on=#{evaluate_on.id}, request_params=#{data.inspect}, exception=#{e}, original exceptio= #{e.try(:original_exception)} exception backtrace=#{e.backtrace}")
      false
    rescue => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Freddy Request Exception:evaluate_on=#{evaluate_on.id}, request_params=#{data.inspect}, exception=#{e}, original exception= #{e.try(:original_exception)} exception backtrace=#{e.backtrace.join("\n")}")
      false
    end
  end

  def not_a_thanks_note(evaluate_on)
    !thanks_note(evaluate_on)
  end
end
