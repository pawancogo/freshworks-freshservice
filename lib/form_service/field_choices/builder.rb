# frozen_string_literal: true
module FormService
  module FieldChoices
    class Builder
      # this choice element in choicelist seems to be a hash which is difficult to uders
      def initialize(choice_list: [])
        @choice_list = choice_list
      end

      def build
        @choice_list.map do |choice|
          {
            id: choice.id,
            position: choice.position,
            value: choice.name,
            choice_options: choice.choice_options
          }
        end
      end
    end
  end
end
