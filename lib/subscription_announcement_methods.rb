# frozen_string_literal: true
module SubscriptionAnnouncementMethods
  extend ActiveSupport::Concern

  included do
    before_action :load_object, only: [:update, :destroy, :edit]
    before_action :set_selected_tab
    before_action :validate_request, only: [:create, :update]
    before_action :load_default_data, only: [:update, :create, :edit, :new]
  end

  protected

  def build_object
    @announcement = scoper.new
    @announcement[:criteria] = { permissions: [], plans: [], current_plan: '', account_state: [], type: '', close: '', accountId: [], account_type: [] }
    @announcement[:message] = default_message
    @announcement
  end

  # rubocop:disable Metrics/MethodLength
  def default_message
    '{
      "en":"Replace your content here <b>Bold Text here </b><a href=\"https://www.example.com\">URL Test</a>",
      "ar":"سيكون طلب خفض الترقية ساريًا في",
      "ca":"La teva sol·licitud de baixada de pla es farà efectiva el",
      "cs":"Váš požadavek na downgrade bude účinný od",
      "cy-GB":"Bydd eich cais i israddio yn weithredol o",
      "da":"Din nedgraderingsanmodning vil gælde fra",
      "de":"Ihre Anfrage zum Herabstufen wird wirksam werden am",
      "es-LA":"Su solicitud de cancelación se hará efectiva el",
      "es":"Su solicitud de cambio a un plan inferior entrará en vigor el",
      "et":"Sinu madalama astme paketi taotlus jõustub",
      "fi":"Alennuspyyntösi astuu voimaan",
      "fr":"Votre demande de déclassement prendra effet le ",
      "he":"בקשת השדרוג לאחור שלך תכנס לתוקף ",
      "hr":"Vaš zahtjev za degradiranje plana stupit će na snagu od",
      "hu":"Alacsonyabb csomagra váltási kérelme ekkor lép érvénybe:",
      "id":"Permintaan turun plan akan mulai berlaku pada",
      "it":"La tua richiesta di downgrade dell’account diventerà effettiva il",
      "ja-JP":"お客様のダウングレードリクエストは",
      "ko":"귀하의 다운그레이드 요청은 ",
      "nb-NO":"Nedgraderingsforespørselen vil tre i kraft",
      "nl":"Uw annuleringsverzoek wordt van kracht op",
      "pl":"Twoje żądanie zmiany wejdzie w życie w dniu",
      "pt-BR":"Sua solicitação de downgrade entrará em vigor em",
      "pt-PT":"O seu pedido de mudança para um plano inferior terá efeito em",
      "ro":"Cererea dvs. de declasare va intra în vigoare pe",
      "ru-RU":"Ваш запрос на понижение вступит в силу",
      "sk":"Your downgrade request will become effective on",
      "sl":"Vaša zahteva za prehod na nižji plan bo stopila v veljavo:",
      "sv-SE":"Din begäran om nedgradering träder i kraft den",
      "th":"คำขอลดระดับของคุณจะมีผลบังคับใช้ในวันที่",
      "tr":"Üyelik planı düşürme talebi",
      "uk":"Ваш запит на пониження буде оброблено",
      "vi":"Yêu cầu hạ cấp gói dịch vụ của bạn sẽ có hiệu lực vào",
      "zh-TW":"您的降級請求生效日期為：",
      "zh-CN":"您的降级请求将于"
      }'
  end
  # rubocop:enable Metrics/MethodLength

  def scoper
    SubscriptionAnnouncement
  end

  def load_object
    @announcement = scoper.find(params[:id])
  end

  def set_selected_tab
    @selected_tab = :announcements
  end

  def load_default_data
    @permissions = PRIVILEGES_BY_NAME.map &:to_s
    @plans = SubscriptionPlan::SUBSCRIPTION_PLANS.values
    @features = Features::Feature::LIST.map &:to_s
    @states = Subscription::Events::Constants::STATES.values
    @account_type = Account.modes.keys
  end

  private

  def announcements_params
    params[:subscription_announcement].permit(:id, :title, :url, :type,
                                              :starts_at, :ends_at, :ends_at_time, :starts_at_time, :message, :permissions, criteria: [:type, :close, :current_plan, :accountId, account_type: [], account_state: [], permissions: [], plans: []])
  end

  # rubocop:disable Metrics/AbcSize
  def validate_request
    @errors = []
    criteria = announcements_params[:criteria]
    message = json?(announcements_params[:message])
    @errors << 'English Language is not present in message' if message && !message.key?('en')
    @errors << "Invalid announcement type #{criteria[:type]}" unless %w[Error Warning Info].include?(criteria[:type])
    @errors << "Invalid close type #{criteria[:close]}" if criteria[:close] && !['on', 1].include?(criteria[:close])
    check_valid_permissions(criteria[:permissions])
    check_valid_plans(criteria[:plans])
    check_valid_account_type(criteria[:account_type])
    @errors << 'Maximum account id limit is 3000' if criteria[:accountId] && criteria[:accountId].split(',').count > 3000
    @errors << "Given current plan -#{criteria[:current_plan]} is not available" if criteria[:current_plan].present? && !Features::Feature::LIST.include?(criteria[:current_plan].to_sym)
  end
  # rubocop:enable Metrics/AbcSize

  def check_valid_permissions(permissions)
    return if permissions.nil?
    unsupported_permissions = permissions.map(&:to_sym) - PRIVILEGES_BY_NAME
    @errors << "#{unsupported_permissions.to_sentence} is/are not supported" if unsupported_permissions.present?
  end

  def check_valid_plans(plans)
    return if plans.nil?
    unsupported_plans = plans - SubscriptionPlan::SUBSCRIPTION_PLANS.values
    @errors << "#{unsupported_plans.to_sentence} plan is/are not present in the system" if unsupported_plans.present?
  end

  def check_valid_account_type(account_type)
    @errors << 'Account type is required' && return if account_type.blank?

    unsupported_account_type = account_type - Account.modes.keys
    @errors << "invalid account_type - #{unsupported_account_type.join(', ')}" if unsupported_account_type.present?
  end

  def json?(msg)
    begin
      JSON.parse(msg)
    rescue
      @errors << 'Message JSON is not valid'
      false
    end
  end

  def convert_time_to_utc
    temp_params = announcements_params
    temp_params[:starts_at] = Time.find_zone('UTC').parse(temp_params[:starts_at]) if temp_params[:starts_at].present?
    temp_params[:ends_at] = Time.find_zone('UTC').parse(temp_params[:ends_at]) if temp_params[:ends_at].present?
    temp_params
  end

  def load_edited_fields(announcement_data)
    announcements_params = convert_time_to_utc
    announcement_data[:title] = announcements_params[:title]
    announcement_data[:criteria] = announcements_params[:criteria]
    announcement_data[:starts_at] = announcements_params[:starts_at]
    announcement_data[:ends_at] = announcements_params[:ends_at]
    announcement_data[:message] = announcements_params[:message]
    @announcement = announcement_data
  end

  def formated_announcements
    scoper.all.map do |announcement|
      announcement[:message] = (json? announcement[:message])['en']
      starts_at = announcement.starts_at.to_date if announcement.starts_at.present?
      ends_at = announcement.ends_at.to_date if announcement.ends_at.present?
      announcement[:starts_at] = starts_at&.to_formatted_s(:rfc822)
      announcement[:ends_at] = ends_at&.to_formatted_s(:rfc822)
      announcement
    end
  end
end
