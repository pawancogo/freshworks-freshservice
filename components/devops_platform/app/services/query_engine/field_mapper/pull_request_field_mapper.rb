# frozen_string_literal: true
module QueryEngine
  module FieldMapper
    module PullRequestFieldMapper
      include QueryEngine::FieldMapper::BaseMapper
      DICTIONARY = {
        pr_title: 'title',
        pr_status: 'status',
        pr_created_by: 'createdBy',
        pr_source_branch: 'sourceBranch',
        pr_destination_branch: 'targetBranch',
        pr_repository: 'parentEntity.entityNames',
        ci_check_status: 'ciStatus'
      }.with_indifferent_access.freeze

      def self.dictionary
        DICTIONARY
      end
    end
  end
end
