# frozen_string_literal: true
module GettingStarted
  module OnboardingConstants
    SEGMENT_CLASSIFICATION = {
      smb: %w[option1 option2],
      commerical: %w[option3],
      mm: %w[option4],
      enterprise: %w[option5 option6]
    }.with_indifferent_access.freeze

    INDUSTRY_CLASSIFICATION = {
      software_internet: ['option1'],
      education: ['option2'],
      healthcare: ['option3'],
      financial_services: ['option4'],
      manufacturing: ['option5'],
      retail: ['option6'],
      real_estate_construction: ['option7'],
      transportation: ['option8'],
      business_services: ['option9'],
      managed_services_provider: ['option10'],
      others: ['option11']
    }.with_indifferent_access.freeze

    ALL_SEGMENTS = SEGMENT_CLASSIFICATION.keys.freeze
    ALL_INDUSTRY = INDUSTRY_CLASSIFICATION.keys.freeze

    DEFAULT_SEGMENT = 'smb'.freeze
    DEFAULT_INDUSTRY = 'business_services'.freeze
  end
end
