# frozen_string_literal: true

require 'bulk_import/engine'
require 'bulk_import/processors/entity_processor_factory'
require 'bulk_import/processors/ticket_entity_processor'
require 'bulk_import/processors/note_entity_processor'
require 'bulk_import/job_enqueuer'

module BulkImport
  ENTITY_TYPE_HASH = {
    ticket: 1,
    note: 2,
    requester: 3,
    agent: 4
  }.freeze
end
