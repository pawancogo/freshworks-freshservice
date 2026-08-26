# frozen_string_literal: true

module StatusPage
  class UpdateService < ApplicationService
    def initialize(config:, status_page_id:, params:)
      @config = config
      @status_page_id = status_page_id
      @params = params.symbolize_keys
    end

    def call
      return unless config && status_page_id

      update_status_page
    end

    private

    attr_reader :config, :status_page_id, :params

    def update_status_page
      config.config[:status_pages].each do |sp|
        next if sp[:id] != status_page_id

        sp.merge!(params)
      end
      config.save!
    end
  end
end
