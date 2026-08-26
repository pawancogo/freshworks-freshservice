# frozen_string_literal: true
module Solution
  module CuesTestHelper
    def suggested_cues_pattern
      {
        cues: (1..14).each_with_object([]) do | id, cues|
          cues << {
            id: id,
            cortex_id: 1,
            summary_text: 'Network issue',
            summary: 'Network issue',
            mentions_count: rand(40..80),
            is_trending: [true, false].sample,
            reported_at: '2020-01-22T00:00:00',
            assigned_at: '2020-01-22T00:00:00',
            is_helpful: [true, false].sample
          }
        end,
        refresh_date: '2020-01-20'
      }
    end

    def assigned_cues_pattern(tickets)
      id = 1
      {
        cue_snapshots: tickets.each_with_object([]) do | ticket, cues |
          cues << {
            id: id,
            cortex_id: 1234,
            source_reference: "fs-ticket::#{ticket.id}",
            source_data: { user_id: ticket.requester_id},
            summary_text: 'network issue'
          }
          id += 1
        end
      }
    end

    def unauthorised_error
      error = OpenStruct.new
      error.code = 401
      error.body = %w(Unauthorized Access)
      error
    end

    def cue_details_pattern(tickets)
      {
        id: 1234,
        cortex_id: 1234,
        summary_text: 'network issue',
        summary: 'network issue',
        keywords: %w(network issue),
        mentions_count: 65,
        metrics: {
          trend: [
            { expected_count: 5, observed_count: 6, date_time: '2021-08-25T12:39:43+05:30' },
            { expected_count: 10, observed_count: 9, date_time: '2021-08-25T12:39:43+05:30'}
          ],
          ticket_ids:  tickets.map(&:id),
          tickets_count: tickets.size,
          mentions_over_days: 90,
          trending_over_days: 7
        },
        is_trending: true,
        was_trending: false,
        trending_perc: 0.5,
        reported_at: '2021-08-25T12:39:43+05:30',
        assigned_at: '2021-08-25T12:39:43+05:30',
        created_at: '2021-08-25T12:39:43+05:30',
        updated_at: '2021-08-25T12:39:43+05:30',
        feedback_data: {
          message: 'custom message',
          is_helpful: 'true',
          user_id: 1234,
          reported_time: '2021-08-25T12:39:43+05:30'
        }
      }
    end

    def feedback_response
      { 'message' => 'feedback submitted successfully' }
    end

    def cue_assign_pattern
      {
        message: 'assigned successfully',
        cue_snapshot_id: 12345
      }.with_indifferent_access
    end
  end
end
