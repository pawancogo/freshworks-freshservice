# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Solution::KnowledgeCue::KbaseInsightsV2ResponseHandler, type: :unit do

  def ml_response
    JSON.parse("{\"suggested_cues\":{\"refresh_date\":\"2021-08-16T00:00:00Z\",\"cues\":[{\"id\":3594,\"cortex_id\":603275,\"summary_text\":\"Server1\",\"summary\":\"Server1\",\"mentions_count\":10,\"is_trending\":false,\"trending_perc\":0.6,\"reported_at\":null,\"assigned_at\":null,\"is_helpful\":null},{\"id\":3593,\"cortex_id\":603275,\"summary_text\":\"VPN1\",\"summary\":\"VPN1\",\"mentions_count\":10,\"is_trending\":false,\"trending_perc\":0.6,\"reported_at\":null,\"assigned_at\":null,\"is_helpful\":null},{\"id\":3592,\"cortex_id\":603275,\"summary_text\":\"Laptop1\",\"summary\":\"Laptop1\",\"mentions_count\":10,\"is_trending\":false,\"trending_perc\":0.5,\"reported_at\":null,\"assigned_at\":null,\"is_helpful\":null},{\"id\":3591,\"cortex_id\":603275,\"summary_text\":\"OS1\",\"summary\":\"OS1\",\"mentions_count\":10,\"is_trending\":false,\"trending_perc\":1.0,\"reported_at\":null,\"assigned_at\":null,\"is_helpful\":null},{\"id\":3590,\"cortex_id\":603275,\"summary_text\":\"Printer3\",\"summary\":\"Printer3\",\"mentions_count\":10,\"is_trending\":false,\"trending_perc\":1.0,\"reported_at\":null,\"assigned_at\":null,\"is_helpful\":null},{\"id\":3589,\"cortex_id\":603275,\"summary_text\":\"Microsoft Word3\",\"summary\":\"Microsoft Word3\",\"mentions_count\":10,\"is_trending\":false,\"trending_perc\":0.0,\"reported_at\":null,\"assigned_at\":null,\"is_helpful\":null}]},\"assigned_cues\":{\"cue_snapshots\":[{\"id\":50,\"cortex_id\":603275,\"source_reference\":\"fs-ticket::1\",\"source_data\":{\"user_id\":1},\"summary_text\":\"Microsoft Word1\"}]},\"suggested_cue_details\":{\"id\":3594,\"cortex_id\":603275,\"summary_text\":\"Server1\",\"summary\":\"Server1\",\"keywords\":\"[application, application down, server down, loading]\",\"mentions_count\":10,\"metrics\":{\"trend\":[{\"expected_count\":5,\"observed_count\":6,\"date_time\":\"2020-01-01T00:00:00\"},{\"expected_count\":10,\"observed_count\":9,\"date_time\":\"2020-01-08T00:00:00\"},{\"expected_count\":35,\"observed_count\":37,\"date_time\":\"2020-01-15T00:00:00\"},{\"expected_count\":40,\"observed_count\":65,\"date_time\":\"2020-01-22T00:00:00\"}],\"ticket_ids\":[\"1\"],\"tickets_count\":50,\"refresh_date\":\"2021-08-16T00:00:00Z\"},\"is_trending\":false,\"trending_perc\":0.6,\"reported_at\":null,\"assigned_at\":null,\"created_at\":\"2023-07-25T17:28:29.000+00:00\",\"updated_at\":\"2023-07-25T17:28:29.000+00:00\",\"feedback_data\":null},\"assigned_cue_details\":{\"id\":546,\"cortex_id\":603275,\"summary_text\":\"Microsoft Word1\",\"keywords\":\"[word, installation, issue]\",\"mentions_count\":10,\"metrics\":{\"trend\":[{\"expected_count\":5,\"observed_count\":6,\"date_time\":\"2020-01-01T00:00:00\"},{\"expected_count\":10,\"observed_count\":9,\"date_time\":\"2020-01-08T00:00:00\"},{\"expected_count\":35,\"observed_count\":37,\"date_time\":\"2020-01-15T00:00:00\"},{\"expected_count\":40,\"observed_count\":65,\"date_time\":\"2020-01-22T00:00:00\"}],\"ticket_ids\":[\"1\"],\"tickets_count\":50,\"refresh_date\":\"2021-08-09T00:00:00Z\",\"feedback_data\":{\"is_helpful\":false,\"user_id\":\"1000139883\",\"message\":\"test failed\",\"reported_time\":\"2023-07-26T06:15:57.589+00:00\"},\"cue_creaeted_at\":\"2023-07-25T17:28:29.000+00:00\",\"cue_updated_at\":\"2023-07-26T06:25:12.394+00:00\"},\"was_trending\":false,\"trending_perc\":0.6,\"assigned_at\":\"Wed Jul 26 06:25:12 UTC 2023\",\"created_at\":\"2023-07-26T06:25:12.000+00:00\",\"updated_at\":\"2023-07-26T06:25:12.000+00:00\"},\"feedback\":{\"message\":\"Feedback processed\"},\"cue_assign\":{\"message\":\"assigned successfully\",\"cue_snapshot_id\":2},\"meta\":{\"page\":1,\"limit\":10,\"total_records\":6}}").with_indifferent_access
  end

  describe '#call' do
    context 'when the path is suggested_cues' do
      it 'returns suggested cues list' do
        @agent.make_current
        response = ml_response[:suggested_cues]
        response[:meta] = ml_response[:meta]
        actual_response = Solution::KnowledgeCue::KbaseInsightsV2ResponseHandler.new(ml_response: response, params: {path: :suggested_cues, page_number: 1}).call
        expect(actual_response[:suggested_cues]).not_to be_empty
      end

      # Classification: Medium Importance
      # Type: Happy Path
      # Scenario: suggested_cues uses meta.total_records for total_items
      # Impact: Ensures pagination reflects ML metadata for non-assigned paths
      it 'uses meta_information total_records for total_items when path is not assigned_cues' do
        @agent.make_current
        response = ml_response[:suggested_cues]
        response[:meta] = ml_response[:meta]
        handler = Solution::KnowledgeCue::KbaseInsightsV2ResponseHandler.new(ml_response: response, params: {path: :suggested_cues, page_number: 1})
        result = handler.call
        expect(result[:meta_information][:total_items]).to eq(6) # from ml_response[:meta][:total_records]
      end
    end
    context 'when the path is assigned_cues' do
      # Scenario: assigned_cues path returns non-empty assigned cues list with meta
      # Impact: Ensures assigned_cues response structure and pagination meta are returned
      it 'returns assigned cues list' do
        @agent.make_current
        response = ml_response[:assigned_cues]
        response[:meta] = ml_response[:meta]
        handler = described_class.new(ml_response: response, params: { path: :assigned_cues, page_number: 1 })
        accessible_items = double('accessible_items', count: 6)
        cue_obj = double('AssignedCuesList', accessible_items: accessible_items)
        allow(Solution::KnowledgeCue::AssignedCuesList).to receive(:new).and_return(cue_obj)
        allow(Solution::KnowledgeCues::ItemBlueprint).to receive(:render_as_hash).with(cue_obj, { view: :assigned_cues }).and_return({ assigned_cues: [:item] })
        actual_response = handler.call
        expect(actual_response[:assigned_cues]).not_to be_empty
        expect(actual_response[:meta_information][:total_items]).to eq(6)
      end

      # Scenario: total_items uses accessible_items.count when accessible_items is present
      # Impact: Ensures pagination total_items reflects filtered accessible count
      it 'uses accessible_items.count for total_items when accessible_items is present' do
        @agent.make_current
        response = ml_response[:assigned_cues]
        response[:meta] = ml_response[:meta]
        handler = Solution::KnowledgeCue::KbaseInsightsV2ResponseHandler.new(ml_response: response, params: {path: :assigned_cues, page_number: 1})
        accessible_items = double('accessible_items', count: 42)
        cue_obj = double('AssignedCuesList', accessible_items: accessible_items)
        allow(Solution::KnowledgeCue::AssignedCuesList).to receive(:new).and_return(cue_obj)
        allow(Solution::KnowledgeCues::ItemBlueprint).to receive(:render_as_hash).with(cue_obj, { view: :assigned_cues }).and_return({assigned_cues: []})

        result = handler.call
        expect(result[:meta_information][:total_items]).to eq(42)
      end

      # Scenario: total_items falls back to meta_information total_records when accessible_items is nil
      # Impact: Ensures pagination does not break when cue list has no accessible items
      it 'uses meta_information total_records when accessible_items is nil' do
        @agent.make_current
        response = ml_response[:assigned_cues]
        response[:meta] = ml_response[:meta]
        handler = Solution::KnowledgeCue::KbaseInsightsV2ResponseHandler.new(ml_response: response, params: {path: :assigned_cues, page_number: 1})
        cue_obj = double('AssignedCuesList', accessible_items: nil)
        allow(Solution::KnowledgeCue::AssignedCuesList).to receive(:new).and_return(cue_obj)
        allow(Solution::KnowledgeCues::ItemBlueprint).to receive(:render_as_hash).with(cue_obj, { view: :assigned_cues }).and_return({assigned_cues: []})

        result = handler.call
        expect(result[:meta_information][:total_items]).to eq(6) # from ml_response[:meta][:total_records]
      end

    end

    context 'when path is null' do
      context 'when keywords are given' do
        it 'returns keywords view' do
          @agent.make_current
          response = ml_response[:suggested_cue_details]
          response[:meta] = ml_response[:meta]
          actual_response = Solution::KnowledgeCue::KbaseInsightsV2ResponseHandler.new(ml_response: response, params: {only_keywords: true}).call.as_json
          expect(actual_response["knowledge_cue"]).not_to be_empty
        end
      end
      context 'when keywords are not given' do
        it 'returns detailed view' do
          @agent.make_current
          response = ml_response[:suggested_cue_details]
          response[:meta] = ml_response[:meta]
          actual_response = Solution::KnowledgeCue::KbaseInsightsV2ResponseHandler.new(ml_response: response, params: {}).call.as_json
          expect(actual_response["knowledge_cue"]).not_to be_empty
        end
      end
    end
  end
end
