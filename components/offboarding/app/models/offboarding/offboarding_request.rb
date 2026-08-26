# frozen_string_literal: true
module Offboarding
  class OffboardingRequest < ApplicationRecord
    include JwtUtil
    alias :jwtutil_generate_jwt_token :generate_jwt_token
    include RedisDisplayId::Enabler
    include OffboardingInvite
    include FormatDates
    include Support::OffboardingRequestHelper
    include Constants
    include Itil::ApprovalReminderMethods
    include SupportOnboardingFormservMethods
    include ::UtilityConcerns::CentralService
    include BusinessHoursCalculation
    include ::EobConcerns::CentralPublish
    include ::EobConcerns::ListViewMethods
    include LiquidTemplateSafeRenderer
    self.table_name = 'offboarding_requests'
    self.primary_key = :id

    belongs_to_account
    belongs_to :requester, class_name: 'User'
    belongs_to :ticket, class_name: 'Helpdesk::Ticket'
    has_many :actor_data, class_name: 'Offboarding::OffboardingData', as: :requestable, dependent: :destroy
    has_many :major_minor_tickets, class_name: 'Helpdesk::MajorMinorTicket', primary_key: :ticket_id, foreign_key: :major_ticket_id, inverse_of: :offboarding_requests
    has_many :child_tickets, class_name: 'Helpdesk::Ticket', through: :major_minor_tickets, source: :minor_ticket

    accepts_nested_attributes_for :actor_data
    alias_attribute :initiator, :requester_id
    attr_accessor :resp_changed_actor_id

    after_commit :check_approval_reminders_eof, on: [:create, :update]

    enable_redis_display_id key_proc: Proc.new { "#{$redis_namespace}:#{Redis::RedisKeys.key(:offboarding_request_display_id, Account.current.id)}" },
                            column: :display_id

    after_commit :email_invite, on: :create
    scope :all_waiting, -> { where(ticket_id: nil, status:STATUS[:awaiting]) }

    after_commit :create_ticket, on: %i[create update], if: :all_responded?
    before_save :set_status_changed_at, :set_closed_at

    before_create :set_delegatee_id, if: :delegate_required?
    before_create :set_created_by

    central_publishable central_target: :offboarding_request, blueprint: OffboardingRequestBlueprint, on: %i[create update destroy]

    scope :visible_to_user, -> (current_user, created_by = nil) do
     return if created_by == CREATED_BY_ALL && current_user.admin_tasks
     where(requester_id: current_user.id)
   end

    scope :awaiting_information, lambda { |current_user, created_by = nil|
      where(ticket_id: nil, status: STATUS[:awaiting]).visible_to_user(current_user, created_by)
    }
    scope :ticket_inprogress, lambda { |current_user, created_by = nil|
      where('ticket_id is not null AND status = ?', STATUS[:in_progress]).visible_to_user(current_user, created_by)
    }
    scope :ticket_closed, lambda { |current_user, created_by = nil|
      where('ticket_id is not null AND status = ?', STATUS[:closed]).visible_to_user(current_user, created_by)
    }

    class << self
      def as_blueprint(options = {})
        default_options = { root: :offboarding_requests }
        OffboardingRequestBlueprint.render_as_json(where(nil), default_options.merge(options))
      end
    end

    def actor_data_attributes=(attributes)
      actor_form_data = filled_actor_data(attributes[:actor_id]) || actor_data.build
      actor_form_data.asset_data = attributes[:asset_data]
      actor_form_data.software_data = attributes[:software_data]
      if actor_form_data.new_record?
        actor_form_data.field_data = attributes[:field_data]
        actor_form_data.actor_id = attributes[:actor_id]
      end
      actor_form_data.save if filled_actor_data(attributes[:actor_id])
    end

    STATUS.each do |status_name, status_id|
      define_method("#{status_name}?") do
        status == status_id
      end
    end

    def request_data
      @request_data ||= read_attribute(:request_data) ? read_attribute(:request_data).symbolize_keys : {}
    end

    def all_responded?
      return true unless asset_enabled? || software_enabled?
      actor_id = (request_data[:actors].keys - [Offboarding::Constants::INITIATOR.to_s])&.first if request_data[:actors].present?
      actor_id.blank? ? submission_completed? : filled_actor_data(actor_id).present?
    end

    def submission_completed?
      partially_filled = request_data[:actors][INITIATOR.to_s][PARTIALLY_FILLED]
      partially_filled.nil? || !partially_filled
    end

    def set_actor_resp_status(actor_id)
      self.resp_changed_actor_id = actor_id
      save
    end

    def clear_partially_filled(actor_id)
      request_data[:actors][actor_id.to_s][PARTIALLY_FILLED] = false
      save
    end

    def reporting_manager
      form_data = initiator_form.form_data
      if form_data.key?(:approvals)
        rm_field = initiator_form.reporting_manager_field
        if rm_field.casecmp(INITIATOR_TEXT).zero?
          account.users.find_by(id: requester_id)
        else
          val = initiator_data.value_by_field(rm_field)
          account.users.find_by(id: val)
        end if rm_field
      else
        reporting_manager_id = request_data[:reporting_manager].to_i
        account.users.find_by(id: reporting_manager_id)
      end
    end

    def request_data=(def_fields)
      req_details = {}
      def_fields.each do |field|
        req_details.merge!(field) and next if field.key?(:actors)
        req_details[field[:name].to_sym] = format_field(field)[:value]
      end
      write_attribute(:request_data, req_details)
    end

    def initiator_data
      filled_actor_data(INITIATOR)
    end

    def send_reminder(actor_id)
      initiator_pending_submission = (actor_id.eql?(INITIATOR) && !submission_completed?)
      stakeholder_pending_submission = !form_filled?(actor_id)
      send_email_invite(self, [actor_id], initiator_pending_submission, :reminder) if initiator_pending_submission || stakeholder_pending_submission
    end

    def form_filled?(actor_id)
      filled_actor_data(actor_id).present?
    end

    def asset_form_filled?(actor_id)
      actor_id.eql?(INITIATOR) ? submission_completed? : form_filled?(actor_id)
    end

    def asset_enabled?
      asset_form.present? && asset_form.active
    end

    def software_enabled?
      software_form.present? && software_form.active
    end

    def placeholders_hash(actor_id = INITIATOR)
      return unless (filled_actor_data = filled_actor_data(actor_id))
      # Changing the key names for all_field_hash will affect in place holder resolution and will cause breakage for existing customers
      all_field_hash = { initiator_fields: filled_actor_data.field_info(lookup_usr_resp_with_email: true), asset_fields: filled_actor_data.asset_field_info(lookup_usr_resp_with_email: true), software_fields: filled_actor_data.software_field_info(lookup_usr_resp_with_email: true) }
      final_f_hash = {}
      process_fields_hash(all_field_hash, final_f_hash, filled_actor_data)
      final_f_hash
    end

    def process_fields_hash(all_field_hash, final_f_hash, filled_actor_data)
      all_field_hash.each do |form_name, field_hash|
        f_hash = {}
        process_f_hash(field_hash, f_hash)
        date_fields = extract_date_fields(fields_to_be_processed(form_name, filled_actor_data))
        add_iso_fields(date_fields, field_hash, f_hash)
        process_lookup_values(fields_to_be_processed(form_name, filled_actor_data), f_hash)
        form_name.eql?(:initiator_fields) ? final_f_hash.update(f_hash) : final_f_hash.update({ "#{form_name}" => f_hash })
      end
      final_f_hash
    end

    def fields_to_be_processed(form_name, filled_actor_data)
      case form_name
      when :asset_fields
        filled_actor_data.asset_data.dig('common_fields')
      when :software_fields
        filled_actor_data.software_data.dig('common_fields')
      else
        filled_actor_data.field_data
      end
    end

    def process_f_hash(field_hash, f_hash)
      field_hash.each do |field|
        f_hash[field[:name]] = field[:value]&.is_a?(Array) ? sanitize_input(CGI.unescapeHTML(field[:value].join(', '))) : sanitize_custom_url(field) if WHITELISTED_PLACEHOLDER_FIELD_TYPES.include?(field[:type])
      end
      f_hash
    end

    def sanitize_custom_url(field)
      (field[:type] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_url]) ? RailsFullSanitizer.sanitize(field[:value]) : field[:value]
    end

    def custom_date_field_data?(data)
      data['type'].eql?(CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_date][:type]) && data['value'].present?
    end

    def process_lookup_values(fields_to_be_processed, f_hash)
      # Dynamic sections nest their sub-fields under `options_meta`. Flatten so
      # lookup fields configured inside a dynamic section are processed just like
      # top-level lookup fields (e.g. user lookup values get reduced from
      # "Name <email>" to "email" for use as workflow email recipients).
      flatten_fields_with_dynamic_sections(fields_to_be_processed).select { |data| data if ServiceForm::LOOKUP_FIELD_KEYS.include?(data['type'] || data[:type]) }.each do |field|
        field = field.with_indifferent_access
        if LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(field['datasource']&.to_i) && f_hash[field['name']].present?
          if field['name'].start_with?('actor_')
            datasource_value = f_hash[field['name']]
            f_hash[field['name']] = datasource_value.scan(/([^<]*)</).flatten.first.strip
            f_hash["#{field['name']}_email"] = datasource_value.scan(/<([^<>]+)>/).flatten.join(',')
          else
            process_fields(field, f_hash)
          end
        end
      end
      f_hash
    end

    def flatten_fields_with_dynamic_sections(fields, flattened = [])
      fields&.each do |field|
        field_hash = field.is_a?(Hash) ? field.with_indifferent_access : field
        flattened << field_hash
        nested_fields = field_hash['options_meta'] || field_hash[:options_meta]
        flatten_fields_with_dynamic_sections(nested_fields, flattened) if nested_fields.present?
      end
      flattened
    end

    def process_fields(field, f_hash)
      field = field.with_indifferent_access
      f_hash[field['name']] = f_hash[field['name']].scan(/<([^<>]+)>/).flatten.join(',') if LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(field['datasource']&.to_i) && f_hash[field['name']].present?
    end

    def decorated_initator_data(lookup_meta)
      f_hash = {}
      data_hash = stakeholder_actor_data(INITIATOR).field_info_with_lookup_meta(lookup_meta)
      data_hash[:fields].each do |field|
        f_hash[field[:name]] = field[:value]
      end
      {fields: f_hash , lookup_values: data_hash[:lookup_values]}.compact
    end

    def fetch_request_fields
      f_hash = {}
      [INITIATOR].each do |actor_id|
        actor_offboarding_data = stakeholder_actor_data(actor_id)
        next if actor_offboarding_data.blank?
        data_hash = actor_offboarding_data.field_info_with_lookup_meta(true)
        lookup_values = data_hash[:lookup_values]
        data_hash[:fields].each do |field|
          next if actor_field?(field[:name]) || excluded_field_type?(field[:type])
          if [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]].include?(field[:type])
            value = lookup_values[field[:name]].blank? ? nil : get_request_field_value(field, lookup_values)
          else
            value = field[:value]
          end
          f_hash[field[:name]] = unescape_value(value)
        end
      end
      f_hash.compact
    end

    def unescape_value(field_value)
      if field_value.is_a?(Array)
        field_value.compact.map { |value| CGI.unescapeHTML(value) }
      elsif field_value.is_a?(String)
        CGI.unescapeHTML(field_value)
      else
        field_value
      end
    end

    def actors_details_hash
      request_data[:actors]
    end

    def self.find_by_param(token, account)
      where(display_id: token, account_id: account.id).first || raise(ActiveRecord::RecordNotFound)
    end

    def to_param
      display_id ? display_id.to_s : nil
    end

    def actors_response_info
      actor_info_hash = get_actors_info
      active_actor_users = initiator_form.form_data[:active_stakeholder_id].eql?(INITIATOR) ? initiator_form.active_users : asset_form.active_users
      active_actor_users.each_with_object({}) do |actor_hash, response_info|
        response_info[actor_hash[:name]] = {}
        response_info[actor_hash[:name]][:email] = actor_info_hash[actor_hash[:id]].try(:[], :email)
        response_info[actor_hash[:name]][:name] =  actor_info_hash[actor_hash[:id]].try(:[], :name)
        response_info[actor_hash[:name]][:response_status] = api_response_status(actor_hash[:id])
      end
    end

    def to_liquid
      @offboarding_request ||= OffboardingRequestDrop.new(self)
    end

    def request_title(template_title = nil)
      return ticket.subject if ticket&.subject

      template_title ||= Offboarding::Template.parent_template&.name
      render_placeholders_with_fallback(template_title, placeholders_hash)
    end

    def department_id
      form_data = initiator_form.form_data
      if form_data.key?(:approvals)
        dept_field = initiator_form.department_field
        initiator_data.value_by_field(dept_field)&.to_i if dept_field
      else
        request_data[:department_name]&.to_i
      end
    end

    def offboarding_user_email_field
      field_hash = initiator_data.field_data
      field_hash.find { |field| field['name'] == OFFBOARDING_USER_FIELD_NAME }
    end

    def offboarding_user_id
      offboarding_user_email_field&.fetch('value', nil)
    end

    def offboarding_user_name
      offboarding_user_email_field&.fetch('text', nil)
    end

    def ofb_tkt_display_id
      ticket&.display_id
    end

    def email_form
      asset_form
    end

    def status_name
      I18n.t("support.employee_offboarding.index.offboarding_ticket_status.#{STATUS_BY_KEY[status]}")
    end

    def closeable_status?
      in_progress?
    end

    def cancellable_status?
      awaiting? || in_progress?
    end

    def custom_field_hash
      custom_fields_payload = []
      value_hash = construct_field_value_hash
      actor_form_data = account.employee_offboarding_form.actor_form(INITIATOR)
      custom_field_hash_util(actor_form_data.fields, value_hash, custom_fields_payload) if actor_form_data.present?
      custom_fields_payload
    end

    def filled_actor_data(actor_id)
      actor_data.find_by(actor_id: actor_id)
    end

    def stakeholder_actor_data(actor_id)
      actor_data.detect { |data| data.actor_id.eql?(actor_id) }
    end

    def delegatee_id(actor_id)
      request_data[:actors].try(:[], actor_id.to_s).try(:[], 'delegatee_id')
    end

    def actor_user_id(actor_id)
      request_data[:actors].try(:[], actor_id.to_s).try(:[], 'value')
    end


    def stakeholders_info
      return [] unless awaiting_status?
      actor_id = find_actor_id
      resp = []
      actors_hash = asset_form_actors_mapping
      actor_ids = asset_form_actors_ids
      actor_offboarding_data = filled_actor_data(INITIATOR)
      actor_ids = actor_id.blank? ? [INITIATOR] : (actor_ids - [INITIATOR])
      process_actors(actor_ids, actor_offboarding_data, actors_hash, resp)
      resp
    end

    private

    def awaiting_status?
      STATUS_BY_KEY[status] == :awaiting
    end

    def find_actor_id
      request_data[:actors].keys.detect { |actor_id| actor_id != Offboarding::Constants::INITIATOR.to_s } if request_data[:actors].present?
    end

    def asset_form_actors_mapping
      account.offboarding_asset_form.actors.map { |actor| [actor[:id], actor[:name]] }.to_h
    end

    def asset_form_actors_ids
      account.offboarding_asset_form.actors.map { |actor| actor[:id] }
    end

    def process_actors(actor_ids, actor_offboarding_data, actors_hash, resp)
      actor_ids.each do |actor_id|
        approval_status = asset_form_filled?(actor_id)
        next if approval_status.nil? || approval_status
        user_name = actors_hash[actor_id]
        process_actor_data(actor_id, user_name, actor_offboarding_data, resp, actors_hash)
      end
    end

    def process_actor_data(actor_id, user_name, actor_offboarding_data, resp, actors_hash)
      actor_result_hash = fetch_actor_details(actor_id, actor_offboarding_data, user_name)
      resp << {
        id: actor_id.to_i,
        actor_name: actors_hash[actor_id],
        created_at: created_at,
        user_details: actor_result_hash[:user_details],
        delegatee_details: actor_result_hash[:delegatee_details]
      }
    end

    def fetch_actor_details(actor_id, actor_offboarding_data, user_name)
      return { user_details: {id: nil, name: user_name}} if actor_offboarding_data.blank?
      actor_value_hash = actor_offboarding_data.field_data.select { |data| data['name'].eql?("actor_#{actor_id}") }&.first
      if actor_value_hash.blank?
        requester = account.all_users.find_by(id: requester_id)
        return requester.present? ? { user_details: {id: requester_id, name: requester.deactivated_name_with_crown, email: requester.email, is_deleted: requester.deleted}} : nil
      end
      fetch_stakeholder_details(actor_value_hash['value'].to_i, actor_id)
    end

    def fetch_stakeholder_details(actor_value, actor_id)
      actor_result_hash = {}
      options = {}
      options[:stakeholder_id] = actor_value if actor_value.present?
      delegatee_id = request_data[:actors].try(:[], actor_id.to_s).try(:[], 'delegatee_id')
      options[:delegatee_id] = delegatee_id if delegatee_id.present?
      delegatee, stakeholder = user_records(options)
      # usr_info.present? will be false after 30 days of forgotton user and deactivated uses will still be available. ex User_name (Deactivated)
      { user_details: stakeholder, delegatee_details: delegatee }.each do |usr_info_key, usr_info|
        actor_result_hash[usr_info_key] = usr_info.present? ? { id: usr_info.id, name:  usr_info.deactivated_name_with_crown, email: usr_info.email, is_deleted: usr_info.deleted } : nil
      end
      actor_result_hash
    end

    def user_records(options = {})
      usr_hash = account.all_users.where(id: [options[:delegatee_id], options[:stakeholder_id]].compact).index_by(&:id)
      [usr_hash[options[:delegatee_id]], usr_hash[options[:stakeholder_id]]]
    end

    def email_invite
      can_send_initiator_invite? ? initiator_email_invite : second_stakeholder_invite
    end

    def second_stakeholder_invite
      send_email_invite self, [active_actor[:id]] if initiator_form.form_data[:active_stakeholder_id].eql?(ACTORS_BY_TOKEN[:reporting_manager]) && active_actor.present?
    end

    def initiator_email_invite
      send_email_invite(self, [INITIATOR], true)
    end

    def can_send_initiator_invite?
      asset_enabled? && initiator_form.form_data[:active_stakeholder_id].eql?(INITIATOR) && !submission_completed?
    end

    def active_actor
      @active_actor ||= asset_form.active_users.find { |actor| actor[:id] != INITIATOR }
    end

    def asset_form
      account.offboarding_asset_form
    end

    def software_form
      account.offboarding_software_form
    end

    def initiator_form
      @initiator_form ||= account.employee_offboarding_form
    end

    def api_response_status(actor_id) # this dont need to change
      if asset_form_filled?(actor_id)
        I18n.t('general.completed')
      else
        I18n.t('general.pending')
      end
    end

    def create_ticket
      SidekiqWorker.enqueue(Offboarding::TicketWorker, { offboarding_req_id: id }) unless ticket_id
    end

    def check_approval_reminders_eof
      if active_actor.present? && (transaction_include_any_action?([:create]) || (saved_change_to_status? && status == FormService::EmpOnboardingConstants::STATUS[:cancelled]))
        check_approval_reminders({actor_id: active_actor[:id]})
      elsif resp_changed_actor_id.present?
        check_approval_reminders({actor_id: resp_changed_actor_id})
      end
    end

    def convert_date_to_iso(field)
      date_and_time = CustomDateTimeHandler.without_translation(option: field['options'], value: field['value'])
      return '' unless date_and_time.is_a?(Array)
      date = default_date_format(date_and_time[0])
      field_value = field['options'].eql?('date_only') ? date : Time.zone.parse("#{date} #{date_and_time[1]}")
      BaseDrop.new({}).date_in_iso(field_value)
    end

    def set_status_changed_at
      self.status_changed_at = Time.zone.now if status_changed_at.blank? || changes.key?(:status)
    end

    def set_closed_at
      self.closed_at = Time.zone.now if changes.key?(:status) && changes[:status][1] == STATUS[:closed]
    end

    def collect_model_changes_v2
      super()
      status_changes = @central_changes[:status]
      if status_changes.present?
        from_status = STATUS_NAMES[STATUS_BY_KEY[status_changes[0]]]
        to_status = STATUS_NAMES[STATUS_BY_KEY[status_changes[1]]]
        @central_changes[:status] = [from_status, to_status]
      end
      @central_changes.except!(:request_data)
      @central_changes.except!(:actors_resp_status)
    end

    def construct_field_value_hash
      field_value_hash = {}
      construct_field_value_hash_util(initiator_data.field_data, field_value_hash) if initiator_data.present?
      field_value_hash
    end

    def delegate_required?
      account.features_included?(:delegate_approvals) && !account.skip_delegate_eob_eof?
    end

    def set_delegatee_id
      request_data[:actors].each do |actor_id, actor_data|
        next if actor_id.to_i == INITIATOR
        delegatee_id = Itil::Delegation.current_delegation(actor_data['value'])&.delegatee_id
        actor_data['delegatee_id'] = delegatee_id if delegatee_id
      end
    end

    def extract_date_fields(fields, date_fields = [])
      fields&.each do |field|
        field = field.with_indifferent_access
        if custom_date_field_data?(field)
          date_fields << field
        elsif field['options_meta'].present?
          extract_date_fields(field['options_meta'], date_fields)
        end
      end
      date_fields
    end

    def add_iso_fields(date_fields, filled_actor_data, f_hash)
      date_fields.each do |field|
        field = field.with_indifferent_access
        f_hash["#{field['name']}_iso"] = convert_date_to_iso(field)
      end
    end

    def set_created_by
      self.created_by = User.current.id
    end
  end
end
