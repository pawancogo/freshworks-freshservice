# frozen_string_literal: true

module Karafka
  module Csat
    class ResponseUpdateService < SyncService
      attr_reader :model
      include ::Csat::Constants
      include ArchivalConcern

      def call
        return unless model[RESPONSE_STATUS].eql?(RESPONSE_COMPLETE)
        return if model.dig('question_answers', 'others_meta', 'migration_sync')
        load_ticket
        return unless @ticket
        # FS-378590: only the portal two-phase flow races FE (add_csat_response) + consumer; lock that path only.
        if @ticket.archive_ticket? || !portal_client_survey_response?
          update_ticket_survey_result_score
        else
          lock_key = survey_response_lock_key
          begin
            BaseRedis.with_lock(lock_key, SURVEY_LOCK_TTL_SECONDS) { update_ticket_survey_result_score }
          rescue BaseRedis::LockAcquiredError
            # Portal currently holds the lock and is creating the placeholder row.
            # Poll until the lock is released, then update the score against that row.
            sleep(SURVEY_LOCK_POLL_INTERVAL) while BaseRedis.locked?(lock_key)
            update_ticket_survey_result_score
          end
        end
      end

      private

      def portal_client_survey_response?
        model['channel'].to_s == PORTAL_CHANNEL
      end

      def survey_response_lock_key
        Redis::RedisKeys::SURVEY_RESPONSE_CREATION % {
          account_id: @ticket.account_id,
          display_id: @ticket.display_id,
          survey_id:  model['survey_id'],
          response_id: model['response_id']
        }
      end

      def load_ticket
        ticket_display_id = model['transaction_id'].to_s.split('__').last
        @ticket = current_account.tickets.find_by(display_id: ticket_display_id) || fetch_archived_ticket(ticket_display_id)
      end

      def update_ticket_survey_result_score
        survey_result = fetch_survey_result
        existing_record = survey_result.dup if survey_result.present?
        survey_result ||= create_survey
        response_score = model[DETAILED_RESPONSE_SCORE]
        rating_group = model[RATING_GROUP] || model[NPS_RATING_GROUP] || model[CSAT_RATING_GROUP]
        if response_score
          survey_result.response_data = survey_result.response_data.merge({ score_data: { acquired_score: response_score[CUMULATIVE_GIVEN_SCORE], total_score: response_score[CUMULATIVE_MAX_SCORE] }})
          scoring_group = response_score[RESPONSE_SCORING_GROUP]
          survey_result.rating = SurveyResult::CSAT_NPS_RATING[scoring_group.downcase] if scoring_group.present?
          update_survey_result_score(survey_result, existing_record)
        elsif rating_group
          survey_result.rating = SurveyResult::CSAT_NPS_RATING[rating_group.downcase]
          update_survey_result_score(survey_result, existing_record)
        end
      end

      def update_survey_result_score(survey_result, existing_record)
        return survey_result.save unless model.dig('meta', 'resync_event')
        resync_survey_result_event(survey_result, existing_record) if existing_record.present?
      end

      def resync_survey_result_event(survey_result, existing_sr_record)
        # skip if rating and response_data are the same
        return if existing_sr_record.rating.eql?(survey_result.rating) && existing_sr_record.response_data.eql?(survey_result.response_data)
        survey_result.update_columns(rating: survey_result.rating, response_data: Psych.dump(survey_result.response_data))
        # Using scoped find instead of reload to maintain account_id scope
        survey_result = @ticket.survey_results.find(survey_result.id)
        # push survey result to central
        central_properties = survey_result.collect_properties_v2({ payload_type: 'survey_result_sync', meta: 'fs_full_resync', re_sync: true })
        survey_result.send(:push_to_central_v2, central_properties)
      end

      def fetch_survey_result
        survey_result = @ticket.survey_results.find_by('response_data LIKE ?', "%survey_id:%#{model['survey_id']}%response_id:%#{model['response_id']}%")
        return survey_result unless validate_survey_result(survey_result)
        survey_result.assign_attributes(
          created_at: model['created_at'],
          updated_at: model['updated_at'],
          response_data: survey_result.response_data.deep_merge(
            survey_info: {
              survey_display_id: model['survey_display_id'],
              product_meta: model.dig('meta', 'product_meta'),
              ss_answer_present: SurveyResult.check_ss_answer_presence(model['question_answers_based_on_ids'])
            }
          )
        )
        survey_result.save
        survey_result.add_feedback(feedback_content(survey_result))
        survey_result
      end

      def validate_survey_result(survey_result)
        survey_result && survey_result.ss_survey_display_id.blank?
      end

      def create_survey
        survey_result = SurveyResult.create_for_survey_trigger(@ticket, model)
        update_ticket_survey_trigger if survey_result.customer_id.eql?(@ticket.requester_id)
        survey_result.add_feedback(feedback_content(survey_result))
        survey_result
      end

      def update_ticket_survey_trigger
        return if @ticket.archive_ticket?
        @ticket.survey_trigger_info = (@ticket.survey_trigger_info || {}).merge(requester_responded: true)
        @ticket.schema_less_ticket.update_columns(text_tc05: @ticket.schema_less_ticket.text_tc05)
      end

      def feedback_content(survey_result)
        "<div>#{I18n.t('support.tickets.ticket_survey.requester_feedback', requester_name: survey_result.surveyable.requester_name || I18n.t('module_names.Requester'))}</div>"
      end
    end
  end
end
