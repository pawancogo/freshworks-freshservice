# frozen_string_literal: true

module UserFeedback
  class TranslationFeedback < Feedback
    include ::UtilityConcerns::CentralService

    enum parent_context_type: { ticket: 0 }

    validates :parent_context_type, presence: true

    private

    def collect_properties_v2(options = {})
      params = super(options)
      params[:central_properties] = TranslationFeedbackBlueprint.render_as_hash(self, view: :central_skeleton)
      params
    end
  end
end
