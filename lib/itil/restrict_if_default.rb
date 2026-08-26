module Itil::RestrictIfDefault
  def self.included(base)
    base.before_destroy :restrict_if_default
  end

  private
    def restrict_if_default
      if is_default
        errors.add(:base, I18n.t('denied_operation'))
        throw(:abort)
      end
    end
end