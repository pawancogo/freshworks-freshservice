# frozen_string_literal: true
# rubocop:disable all
# :nocov:
class MigrationService::Utils::BackfillApiNamePopulator < ::MigrationService::Steps::Base
  def self.insp_empty_api_name_on_pop_conf(find_params, entity)
    return false if find_params[:entity_api_name].present?

    if entity.is_a?(ActiveRecord::Base)
      slf = entity.class.find_by(id: entity.id)
      if slf
        if slf.respond_to?(:api_name)
          if slf.api_name.present?
            Rails.logger.info("[BlankEntityApiName] klass = #{entity.class} | id = #{entity.id} | find_params = #{find_params} "\
              "| attributes = #{slf.attributes} | message = entity_api_name is nil but api_name exists")
          else
            Rails.logger.info("[BlankEntityApiName] klass = #{entity.class} | id = #{entity.id} | find_params = #{find_params} "\
              "| attributes = #{slf.attributes} | message = api_name missing in DB")
          end
        else
          Rails.logger.info("[BlankEntityApiName] klass = #{entity.class} | id = #{entity.id} | find_params = #{find_params} "\
            "| attributes = #{slf.attributes} | message = entity does not respond to api_name")
        end
      else
        Rails.logger.info("[BlankEntityApiName] klass = #{entity.class} | id = #{entity.id} | find_params = #{find_params} "\
          "| message = entity not found")
      end
    else
      Rails.logger.info("[BlankEntityApiName] klass = #{entity.class} | entity = #{entity.inspect} | message = not an ActiveRecord")
    end

    true
  rescue => e
    Rails.logger.info("[BlankEntityApiName] [Exception] klass = #{entity.class} | id = #{entity.try(:id).inspect} | message = #{e.message}")
    Rails.logger.info("[BlankEntityApiName] [Exception] klass = #{entity.class} | id = #{entity.try(:id).inspect} | backtrace = #{e.backtrace}")
    false
  end
end
# :nocov:
# rubocop:enable all
