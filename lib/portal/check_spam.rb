# frozen_string_literal: true

class Portal::CheckSpam
  PORTAL_CONTENT = {
    versioned: Portal::CheckSpam::Versioned,
    default: Portal::CheckSpam::Default
  }

  def initialize(params: )
    @params = params
  end

  def errors
    case
    when unverified_user?
      I18n.t('flash.general.unverified_user')
    when spam?
      I18n.t('flash.portal.update.restrict_spam')
    else
      false
    end
  end

  private

  def unverified_user?
    !User.current.valid_for_admin_config_updates?
  end

  def spam?
    Account.current.portal_scripting_possible_spam? && spam_content?
  end

  # Restricting content contains script and meta
  # Examples:
  # 1. <script></script> tag
  # 2. <meta http-equiv='refresh'>

  def spam_content?
    regex_to_compare = /<[^a-z]*(meta.*http-equiv.[^a-z]*(refresh|location)|script)/im
    spam_in_footer? || portal_content.any? { |content| content.match?(regex_to_compare) }
  end

  # Temporary method: spam_in_footer? will allow script tags with data-ce-id="default-cards-script" and
  # restrict script without data-ce-id="default-cards-script" and meta tags
  # Permanent Fix refer: FS-110181

  def spam_in_footer?
    regex_to_allow_default_cards_script = %r{<[^a-z]*(meta.*http-equiv.[^a-z]*(refresh|location)|script(?!.*data-ce-id="default-cards-script">).*<\/script>)}im
    footer.values.first&.match?(regex_to_allow_default_cards_script)
  end

  def portal_content
    PORTAL_CONTENT[portal_type].new(params: @params).content
  end

  def footer
    PORTAL_CONTENT[portal_type].new(params: @params).footer
  end

  def portal_type
    @params[:content] ? :versioned : :default
  end
end
