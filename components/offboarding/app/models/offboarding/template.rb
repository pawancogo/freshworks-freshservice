# frozen_string_literal: true
module Offboarding
  class Template < ApplicationRecord
    include ::Itil::Template

    xss_sanitize only: [:name], html_sanitize: [:name]

    validates_presence_of :name

    validates_uniqueness_of :name, scope: [:account_id, :template_type], case_sensitive: false

    before_destroy :restrict_parent_destroy
    after_destroy :update_successor_ticket

    before_save :sanitize_template_data

    default_scope { order(parent_template_id: :desc, id: :asc) }

    belongs_to_account

    def self.parent_template
      find_by(parent_template_id: 1, template_type: PARENT_TEMPLATES[:offboarding])
    end

    # parent_template_id for ---> parent_template(1), child_template(0)
    def is_parent_template?
      parent_template_id == 1
    end

    def get_field_data
      template_data[:field_data]
    end

    def group_id
      template_data.dig(:custom_data, :group_id)
    end

    def asset_template?
      template_data.dig(:custom_data, :type)&.to_sym.eql?(:asset)
    end

    def software_template?
      template_data.dig(:custom_data, :type)&.to_sym&.eql?(:software) || template_data.dig(:custom_data, :type)&.to_sym&.eql?(:other_softwares)
    end

    def managed_software_template?
      template_data.dig(:custom_data, :type)&.to_sym&.eql?(:software)
    end

    private

    def restrict_parent_destroy
      return unless is_parent_template?
      errors.add(:base, 'Parent template cannot be deleted')
      throw(:abort)
    end

    def update_successor_ticket
      # having update_successor_ticket in worker is causing issue because the heirarchy is not immediately reflected in UI so directly called perform here
      Offboarding::SuccessorUpdateWorker.new().perform({ template_id: id })
    end

    def sanitize_template_data
      sanitize_hash_values template_data
    end
  end
end
