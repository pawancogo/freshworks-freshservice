# frozen_string_literal: true
module GettingStarted
  module OnboardingHelper
    include GettingStarted::OnboardingConstants

    private

    def personalization_data
      @personalization ||= progress_config[:personalization]&.with_indifferent_access || {}
    end

    def segment
      @segment ||= SEGMENT_CLASSIFICATION.detect { |_, options| options.include?(personalization_data[:q2]&.first) }&.first || DEFAULT_SEGMENT
    end

    def industry
      @industry ||= INDUSTRY_CLASSIFICATION.detect { |_, options| options.include?(personalization_data[:q3]&.first) }&.first || DEFAULT_INDUSTRY
    end

    def progress_config
      Config.nuo_progress_config || {}
    end

    def secondary_workspace?
      Workspace.current.present? && !Workspace.current.try(:default_workspace?) && !Workspace.current.try(:global_workspace?)
    end
  end
end
