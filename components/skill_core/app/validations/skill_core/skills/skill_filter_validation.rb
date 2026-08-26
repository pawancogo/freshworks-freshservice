# frozen_string_literal: true
module SkillCore
  module Skills
    class SkillFilterValidation < FilterValidation
      attr_reader :search, :page, :per_page

      validates :search, presence: true, data_type: { rules: String }, on: :index
    end
  end
end
