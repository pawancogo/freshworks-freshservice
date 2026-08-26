# frozen_string_literal: true

module SkillCore
  module Skillsets
    class CreateDraftFromPublished
      attr_reader :published_skillset, :params

      def initialize(published_skillset:, params: {})
        @published_skillset = published_skillset
        @params = params
      end

      def call
        draft = build_draft
        draft.save!

        published_skillset.restore_attributes
        published_skillset.update!(is_latest_version: false)
        draft
      end

      private

      def build_draft
        draft = published_skillset.dup
        draft.assign_attributes(
          status: SkillCore::Skillsets::Constants::STATUS[:draft],
          parent_id: published_skillset.id,
          is_latest_version: true
        )
        draft.assign_attributes(params)
        draft
      end
    end
  end
end
