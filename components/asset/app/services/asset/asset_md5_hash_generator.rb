# frozen_string_literal: true
module Asset
  class AssetMd5HashGenerator < ApplicationService
    def initialize(field_values)
      @input_string = field_values.map(&:presence).compact.join('-')
    end

    def call
      return nil if @input_string.blank?
      Digest::MD5.hexdigest(@input_string)
    end
  end
end
