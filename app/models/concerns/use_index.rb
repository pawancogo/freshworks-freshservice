# frozen_string_literal: true
module UseIndex
  extend ActiveSupport::Concern

  class_methods do
    def use_index(index)
      from("#{table_name} FORCE INDEX(#{index})")
    end
  end
end
