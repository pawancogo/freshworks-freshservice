# frozen_string_literal: true

require_relative '../../spec_helper'

module UserFeedback
  RSpec.describe TranslationFeedback, type: :model do
    include ActiveSupport::Testing::TimeHelpers

    describe '#collect_properties_v2' do
      let(:translation_feedback) do
        TranslationFeedback.new(
          account_id: @account.id,
          user_id: @agent.id,
          parent_context_id: 10_001,
          context_id: 10_002,
          feature_type: :translation,
          parent_context_type: :ticket,
          sentiment: :negative,
          selected_feedback: 'Mistranslated words',
          additional_feedback: 'Tone mismatch'
        )
      end

      it 'merges TranslationFeedbackBlueprint output into central_properties' do
        freeze_time do
          @account.make_current

          result = translation_feedback.send(:collect_properties_v2)

          expect(result[:central_properties]).to eq(
            TranslationFeedbackBlueprint.render_as_hash(
              translation_feedback,
              view: :central_skeleton
            )
          )
        end
      end
    end
  end
end
