# frozen_string_literal: true

module SharepointConnectors
  module Payload
    def sync_history
      {
        'sync_history' => [
          {
            'status' => 'SUCCEEDED',
            'start_time' => '2024-02-01T10:07:24.892+00:00',
            'end_time' => '2024-02-01T10:26:07.387+00:00',
            'docs_added' => 25,
            'docs_deleted' => 0,
            'docs_modified' => 4,
            'docs_failed' => 2
          }].map(&:with_indifferent_access),
        'meta' => {
          'last_sync' => {
            'status' => 'SUCCEEDED',
            'start_time' => '2024-02-01T10:07:24.892+00:00',
            'end_time' => '2024-02-01T10:26:07.387+00:00',
            'docs_added' => 25,
            'docs_deleted' => 0,
            'docs_modified' => 4,
            'docs_failed' => 2
          }
        }
      }
    end
    def sync_history_with_empty_records
      [
        {
          'status' => 'SUCCEEDED',
          'start_time' => '2024-02-01T11:07:24.892+00:00',
          'end_time' => '2024-02-01T10:26:07.387+00:00',
          'docs_added' => 0,
          'docs_deleted' => 0,
          'docs_modified' => 0,
          'docs_failed' => 0
        },
        {
          'status' => 'SUCCEEDED',
          'start_time' => '2024-02-01T10:07:24.892+00:00',
          'end_time' => '2024-02-01T10:26:07.387+00:00',
          'docs_added' => 25,
          'docs_deleted' => 0,
          'docs_modified' => 4,
          'docs_failed' => 2
        }
      ].map(&:with_indifferent_access)
    end
    def sync_history_with_failed_records
      [
        {
          'status' => 'SUCCEEDED',
          'start_time' => '2024-02-01T10:07:24.892+00:00',
          'end_time' => '2024-02-01T10:26:07.387+00:00',
          'docs_added' => 25,
          'docs_deleted' => 0,
          'docs_modified' => 4,
          'docs_failed' => 2
        }
      ].map(&:with_indifferent_access)
    end

    def sync_history_status_updated
      [
        {
          'status' => 'PARTIALLY_SUCCEEDED',
          'start_time' => '2024-02-01T10:07:24.892+00:00',
          'end_time' => '2024-02-01T10:26:07.387+00:00',
          'docs_added' => 25,
          'docs_deleted' => 0,
          'docs_modified' => 4,
          'docs_failed' => 2
        }
      ].map(&:with_indifferent_access)
    end

    def sync_details
      {
        'status' => 'success',
        'reason' => nil,
        'total' => 5,
        'page' => 1,
        'per_page' => 2,
        'sync_id' => '829a300c-0b42-4815-9840-c03fae09b285',
        'records' => [
          {
            'document_id' => '0fb71721-77de-4684-a88d-6d15cf3caa80',
            'title' => 'Sample Document.docx',
            'status' => 'success',
            'reason' => nil,
            'action' => 'created'
          },
          {
            'document_id' => '0fb71721-77de-4684-a88d-6d15cf3caa81',
            'title' => 'Sample Failure Document.docx',
            'status' => 'failed',
            'reason' => 'Empty Content',
            'action' => 'created'
          }
        ]
      }
    end
  end
end
