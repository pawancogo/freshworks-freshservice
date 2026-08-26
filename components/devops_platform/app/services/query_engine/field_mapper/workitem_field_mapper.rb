# frozen_string_literal: true
module QueryEngine
  module FieldMapper
    module WorkitemFieldMapper
      include QueryEngine::FieldMapper::BaseMapper
      DICTIONARY = {
        wk_title: 'title',
        wk_assignee: 'assignee',
        wk_type: 'workitemType',
        wk_status: 'workitemStatus',
        wk_created_by: 'createdBy',
        wk_project: 'parentEntity.entityNames',
      }.with_indifferent_access.freeze

      def self.dictionary
        DICTIONARY
      end
    end
  end
end
