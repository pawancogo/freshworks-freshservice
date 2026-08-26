# frozen_string_literal: true
module Change
  class ReleaseDelegator < BaseDelegator
    validate :check_associated_release

    def initialize(params, record)
      @change = record
      @release_id = params[:release_id]
      @type = params[:type]
    end

    private

    def check_associated_release
      release_exist = @change.release_id == @release_id
      if @type.eql?(Itil::ApiItilConstants::LINK)
        release_error(:release_display_id, I18n.t('api_error_messages.change_association.release.already_associated')) and return if release_exist
      else
        release_error(:release_display_id, I18n.t('api_error_messages.change_association.release.not_associated')) and return unless release_exist
      end
    end

    def release_error(field, error)
      @errors.add(field, error.to_sym)
    end
  end
end
