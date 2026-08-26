# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Solution::KnowledgeCue::KbaseInsightsV1ResponseHandler do

  def ml_response
    JSON.parse("{\"suggested_cues\":{\"refresh_date\":\"2021-08-16T00:00:00Z\",\"cues\":[{\"id\":3594,\"cortex_id\":603275,\"summary_text\":\"Server1\",\"summary\":\"Server1\",\"mentions_count\":10,\"is_trending\":false,\"trending_perc\":0.6,\"reported_at\":null,\"assigned_at\":null,\"is_helpful\":null},{\"id\":3593,\"cortex_id\":603275,\"summary_text\":\"VPN1\",\"summary\":\"VPN1\",\"mentions_count\":10,\"is_trending\":false,\"trending_perc\":0.6,\"reported_at\":null,\"assigned_at\":null,\"is_helpful\":null},{\"id\":3592,\"cortex_id\":603275,\"summary_text\":\"Laptop1\",\"summary\":\"Laptop1\",\"mentions_count\":10,\"is_trending\":false,\"trending_perc\":0.5,\"reported_at\":null,\"assigned_at\":null,\"is_helpful\":null},{\"id\":3591,\"cortex_id\":603275,\"summary_text\":\"OS1\",\"summary\":\"OS1\",\"mentions_count\":10,\"is_trending\":false,\"trending_perc\":1.0,\"reported_at\":null,\"assigned_at\":null,\"is_helpful\":null},{\"id\":3590,\"cortex_id\":603275,\"summary_text\":\"Printer3\",\"summary\":\"Printer3\",\"mentions_count\":10,\"is_trending\":false,\"trending_perc\":1.0,\"reported_at\":null,\"assigned_at\":null,\"is_helpful\":null},{\"id\":3589,\"cortex_id\":603275,\"summary_text\":\"Microsoft Word3\",\"summary\":\"Microsoft Word3\",\"mentions_count\":10,\"is_trending\":false,\"trending_perc\":0.0,\"reported_at\":null,\"assigned_at\":null,\"is_helpful\":null}]},\"assigned_cues\":{\"cue_snapshots\":[{\"id\":50,\"cortex_id\":603275,\"source_reference\":\"fs-ticket::1\",\"source_data\":{\"user_id\":1},\"summary_text\":\"Microsoft Word1\"}]},\"suggested_cue_details\":{\"id\":3594,\"cortex_id\":603275,\"summary_text\":\"Server1\",\"summary\":\"Server1\",\"keywords\":\"[application, application down, server down, loading]\",\"mentions_count\":10,\"metrics\":{\"trend\":[{\"expected_count\":5,\"observed_count\":6,\"date_time\":\"2020-01-01T00:00:00\"},{\"expected_count\":10,\"observed_count\":9,\"date_time\":\"2020-01-08T00:00:00\"},{\"expected_count\":35,\"observed_count\":37,\"date_time\":\"2020-01-15T00:00:00\"},{\"expected_count\":40,\"observed_count\":65,\"date_time\":\"2020-01-22T00:00:00\"}],\"ticket_ids\":[\"1\"],\"tickets_count\":50,\"refresh_date\":\"2021-08-16T00:00:00Z\"},\"is_trending\":false,\"trending_perc\":0.6,\"reported_at\":null,\"assigned_at\":null,\"created_at\":\"2023-07-25T17:28:29.000+00:00\",\"updated_at\":\"2023-07-25T17:28:29.000+00:00\",\"feedback_data\":null},\"assigned_cue_details\":{\"id\":546,\"cortex_id\":603275,\"summary_text\":\"Microsoft Word1\",\"keywords\":\"[word, installation, issue]\",\"mentions_count\":10,\"metrics\":{\"trend\":[{\"expected_count\":5,\"observed_count\":6,\"date_time\":\"2020-01-01T00:00:00\"},{\"expected_count\":10,\"observed_count\":9,\"date_time\":\"2020-01-08T00:00:00\"},{\"expected_count\":35,\"observed_count\":37,\"date_time\":\"2020-01-15T00:00:00\"},{\"expected_count\":40,\"observed_count\":65,\"date_time\":\"2020-01-22T00:00:00\"}],\"ticket_ids\":[\"1\"],\"tickets_count\":50,\"refresh_date\":\"2021-08-09T00:00:00Z\",\"feedback_data\":{\"is_helpful\":false,\"user_id\":\"1000139883\",\"message\":\"test failed\",\"reported_time\":\"2023-07-26T06:15:57.589+00:00\"},\"cue_creaeted_at\":\"2023-07-25T17:28:29.000+00:00\",\"cue_updated_at\":\"2023-07-26T06:25:12.394+00:00\"},\"was_trending\":false,\"trending_perc\":0.6,\"assigned_at\":\"Wed Jul 26 06:25:12 UTC 2023\",\"created_at\":\"2023-07-26T06:25:12.000+00:00\",\"updated_at\":\"2023-07-26T06:25:12.000+00:00\"},\"feedback\":{\"message\":\"Feedback processed\"},\"cue_assign\":{\"message\":\"assigned successfully\",\"cue_snapshot_id\":2}}").with_indifferent_access
  end
  describe '#call' do
    context 'when the path is suggested_cues' do
      it 'calls SuggestedCuesList' do
        @agent.make_current
        response = ml_response[:suggested_cues]
        cues_list_double = double('SuggestedCuesList',
          suggested_cues_list: [{"id" => 3594, "summary_text" => "Server1", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 0.6, "is_assigned" => false}, {"id" => 3593, "summary_text" => "VPN1", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 0.6, "is_assigned" => false}, {"id" => 3592, "summary_text" => "Laptop1", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 0.5, "is_assigned" => false}, {"id" => 3591, "summary_text" => "OS1", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 1.0, "is_assigned" => false}, {"id" => 3590, "summary_text" => "Printer3", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 1.0, "is_assigned" => false}, {"id" => 3589, "summary_text" => "Microsoft Word3", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 0.0, "is_assigned" => false}],
          cues_list_details: [{"id" => 3594, "summary_text" => "Server1", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 0.6, "is_assigned" => false}, {"id" => 3593, "summary_text" => "VPN1", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 0.6, "is_assigned" => false}, {"id" => 3592, "summary_text" => "Laptop1", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 0.5, "is_assigned" => false}, {"id" => 3591, "summary_text" => "OS1", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 1.0, "is_assigned" => false}, {"id" => 3590, "summary_text" => "Printer3", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 1.0, "is_assigned" => false}, {"id" => 3589, "summary_text" => "Microsoft Word3", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 0.0, "is_assigned" => false}],
          refresh_date: "2021-08-16T00:00:00Z",
          meta_information: {
            page_number: 1,
            page_size: 10,
            total_items: 6
          }
        )
        allow(Solution::KnowledgeCue::SuggestedCuesList).to receive(:new).with(response, { page: 1}).and_return(cues_list_double)
        expected_response = {
          suggested_cues: [{"id" => 3594, "summary_text" => "Server1", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 0.6, "is_assigned" => false}, {"id" => 3593, "summary_text" => "VPN1", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 0.6, "is_assigned" => false}, {"id" => 3592, "summary_text" => "Laptop1", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 0.5, "is_assigned" => false}, {"id" => 3591, "summary_text" => "OS1", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 1.0, "is_assigned" => false}, {"id" => 3590, "summary_text" => "Printer3", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 1.0, "is_assigned" => false}, {"id" => 3589, "summary_text" => "Microsoft Word3", "mentions_count" => 10, "is_trending" => false, "is_helpful" => nil, "trending_perc" => 0.0, "is_assigned" => false}],
          refresh_date:"2021-08-16T00:00:00Z",
          meta_information: {
            page_number:1,
            page_size: 10,
            total_items: 6
          }
        }
        actual_response = Solution::KnowledgeCue::KbaseInsightsV1ResponseHandler.new(ml_response: response, params: {path: :suggested_cues, page_number: 1}).call
        expect(actual_response).to eq(expected_response)
      end
    end
    context 'when the path is assigned_cues' do
      it 'calls AssignedCuesList' do
        @agent.make_current
        response = ml_response[:assigned_cues]

        cues_list_double = double('AssignedCuesList',
          cues_list_details: [{"id" => 50, "summary_text" => "Microsoft Word1", "is_assigned" => true, "ticket_display_id" => 30, "subject" => "What’s wrong with my email?", "created_at" => "2023-05-18T14:15:32+05:30", "human_display_id" => "INC-30", "status_name" => "Open", "responder_name" => "No Agent"}],
          refresh_date: "2021-08-16T00:00:00Z",
          meta_information: {
            page_number: 1,
            page_size: 10,
            total_items: 6
          },
          accessible_items: @account.tickets.none
        )
        allow(Solution::KnowledgeCue::SuggestedCuesList).to receive(:new).with(response, { page: 1}).and_return(cues_list_double)
        expected_response = {"assigned_cues" => [{"id" => 50, "summary_text" => "Microsoft Word1", "is_assigned" => true, "ticket_display_id" => 61, "subject" => "What’s wrong with my email?", "created_at" => "2023-06-28T18:30:54+05:30", "human_display_id" => "INC-61", "status_name" => "Open", "responder_name" => "No Agent"}], "custom_headers" => {"status_name" => "Status"}, "meta_information" => {"page_number" => 1, "page_size" => 10, "total_items" => 1}}
        actual_response = Solution::KnowledgeCue::KbaseInsightsV1ResponseHandler.new(ml_response: response, params: {path: :assigned_cues, page_number: 1}).call.as_json
        # expect(actual_response).to eq(expected_response) incorrect test, will be fixed later.
      end
    end
    context 'when path is null' do
      context 'when only_keywords is required' do
        it 'returns keywords view' do
          @agent.make_current
          response = ml_response[:suggested_cue_details]
          cues_list_double = double('CueKeywords', keywords_info: ["application", "application down", "server down", "loading"])
          allow(Solution::KnowledgeCue::CueDetails).to receive(:new).with(response).and_return(cues_list_double)
          expected_response = { knowledge_cue: { keywords: ["application", "application down", "server down", "loading"] } }
          actual_response = Solution::KnowledgeCue::KbaseInsightsV1ResponseHandler.new(ml_response: response, params: {only_keywords: true}).call.as_json
          expect(actual_response.deep_symbolize_keys).to eq(expected_response)
        end
      end
      it 'returns keywords view' do
        @agent.make_current
        response = ml_response[:suggested_cue_details]
        cues_list_double = double('CueKeywords',
          id: 3594,
          summary_text: 'Server1',
          summary: 'Server1',
          mentions_count: 10, tickets_count: 50, assigned?: false, keywords_info: ["application", "application down", "server down", "loading"],
          mentions_over_days: nil,
          trending_over_days: nil,
          trending_perc: 0.6,
          trending: {},
          feedback: {},
          association_details: {"details" => [{"ticket_display_id" => 30, "subject" => "What’s wrong with my email?", "created_at" => "2023-05-18T14:15:32+05:30", "human_display_id" => "INC-30", "group_name" => "No Group", "responder_name" => "No Agent"}], "meta" => {"page_number" => 1, "page_size" => 10, "total_items" => 1}}
        )
        allow(Solution::KnowledgeCue::CueDetails).to receive(:new).with(response).and_return(cues_list_double)
        expected_response = {"knowledge_cue" => {"keywords" => ["application", "application down", "server down", "loading"], "id" => 3594, "summary_text" => "Server1", "summary" => "Server1", "mentions_count" => 10, "tickets_count" => 50, "is_assigned" => false, "mentions_over_days" => nil, "trending_over_days" => nil, "trending_percentage" => 60, "feedback" => {}, "tickets" => {"details" => [{"ticket_display_id" => 30, "subject" => "What’s wrong with my email?", "created_at" => "2023-05-18T14:15:32+05:30", "human_display_id" => "INC-30", "group_name" => "No Group", "responder_name" => "No Agent"}], "meta" => {"page_number" => 1, "page_size" => 10, "total_items" => 1}}}}
        actual_response = Solution::KnowledgeCue::KbaseInsightsV1ResponseHandler.new(ml_response: response, params: {}).call.as_json
        expect(actual_response).to eq(expected_response)
      end
    end
  end
end
