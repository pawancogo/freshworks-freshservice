class ContactForm < ApplicationRecord

  self.primary_key = :id

  include Cache::Memcache::ContactField
  include ::ContactFieldsFilterConcern

  serialize :form_options
  belongs_to_account
  has_many :user_field_groups, foreign_key: :form_id, inverse_of: :contact_form, dependent: :destroy
  acts_as_custom_form custom_field_class: 'ContactField',
                      custom_fields_cache_method: :all_custom_contact_fields

  FRESHID_FIELDS = %w( first_name last_name job_title phone mobile time_zone language).freeze
  # In Support Portal Requester profile, we need to show email field as part of the basic information group to keep it aligned with the agent portal profile pages. Hence we are introducing REQUESTER_BASIC_FIELDS with email field added.
  REQUESTER_BASIC_FIELDS = FRESHID_FIELDS + %w(email)
  FILTER_CUSTOM_FIELDS = %i(custom_text custom_phone_number custom_dropdown).freeze

  def contact_fields
    # fetching just once per request, reducing memcache calls
    @contact_fields ||= (!Account.current.old_sandbox?) ? public_contact_fields : fetch_contact_fields
  end

  # deprecate after str to tiny_text migration
  def blob_fields_from_cache
    @blob_fields ||= all_custom_fields_by_type([:custom_text, :custom_phone_number]).map { |f| [f.column_name, f.name] }.to_h
  end

  def default_contact_fields
    contact_fields.select{ |cf| cf.default_field? }
  end

  def ff_aliases
    @cf_aliases ||= super()
  end

  def custom_contact_fields
    contact_fields.select { |cf| cf.custom_field? }
  end

  def custom_string_contact_fields
    contact_fields.select { |cf| cf.field_type == :custom_text || cf.field_type == :custom_phone_number }
  end

  def custom_number_contact_fields
    contact_fields.select { |cf| cf.field_type == :custom_number }
  end

  def custom_checkbox_contact_fields
    contact_fields.select { |cf| cf.field_type == :custom_checkbox }
  end

  def custom_date_contact_fields
    contact_fields.select { |cf| cf.field_type == :custom_date }
  end

  def custom_dropdown_contact_fields
    contact_fields.select{ |cf| cf.field_type == :custom_dropdown }
  end

  def customer_visible_contact_fields(is_assumed_user)
    if !is_assumed_user
      all_contact_fields.select(&:visible_in_portal)
    else
      contact_fields.select(&:visible_in_portal)
    end
  end

  def customer_signup_contact_fields
    all_contact_fields.select(&:editable_in_signup)
  end

  def customer_signup_invisible_contact_fields
    all_contact_fields.reject(&:editable_in_signup)
  end

  def customer_noneditable_contact_fields(is_assumed_user)
    if !is_assumed_user
      all_contact_fields.reject(&:editable_in_portal)
    else
      contact_fields.reject(&:editable_in_portal)
    end
  end

  def customer_editable_custom_fields(is_assumed_user)
    if !is_assumed_user
      all_contact_fields.select { |cf| cf.editable_in_portal && cf.custom_field? }
    else
      contact_fields.select { |cf| cf.editable_in_portal && cf.custom_field? }
    end
  end

  def customer_editable_default_fields(is_assumed_user)
    if !is_assumed_user
      all_contact_fields.select { |cf| cf.editable_in_portal && cf.default_field? }
    else
      contact_fields.select { |cf| cf.editable_in_portal && cf.default_field? }
    end
  end

  def customer_required_contact_fields(is_assumed_user)
    show_all_fields = !is_assumed_user
    if Account.current.freshid_org_v2_enabled?
      show_all_fields ? all_non_freshid_fields : non_freshid_fields
    else
      show_all_fields ? all_contact_fields : contact_fields
    end.select(&:required_in_portal)
  end

  def agent_portal_required_contact_fields
    contact_fields.select{ |cf| cf.required_in_agent_portal }
  end

  def agent_required_contact_fields
    contact_fields.select{ |cf| cf.required_for_agent }
  end

  def admin_required_contact_fields
    contact_fields.select{ |cf| cf.required_for_admin }
  end

  def custom_non_dropdown_fields
    custom_contact_fields.select { |c| c.field_type != :custom_dropdown }
  end

  def custom_drop_down_fields
    custom_fields.select { |c| c.field_type == :custom_dropdown }
  end

  def custom_dropdown_field_choices
    custom_drop_down_fields.map { |x| [x.name.to_sym, x.choices.map { |t| t[:value] }] }.to_h
  end

  def custom_checkbox_fields
    custom_fields.select { |c| c.field_type == :custom_checkbox }
  end

  def custom_filter_fields
    contact_fields.select { |cf| FILTER_CUSTOM_FIELDS.include?(cf.field_type) }
  end

  def freshid_fields
    contact_fields.select { |cf| cf.name.in?(ContactForm::freshid_fields_constant) }
  end

  def support_portal_freshid_fields
    contact_fields.select { |cf| cf.name.in?(ContactForm::REQUESTER_BASIC_FIELDS) }
  end

   def non_freshid_fields
    contact_fields.reject { |cf| cf.name.in?(ContactForm::freshid_fields_constant) }
  end

  def private_contact_fields
    fetch_contact_fields.select { |field| field.user_field_group.specific_admins? }
  end

  def public_contact_fields_from_cache
    (!Account.current.old_sandbox?) ? contact_fields_from_cache.select { |field| field.user_field_group.all_admins? } : contact_fields_from_cache
  end

  def all_contact_fields
    @all_contact_fields ||= fetch_contact_fields
  end

  def all_custom_checkbox_fields
    all_contact_fields.select { |c| c.field_type == :custom_checkbox }
  end

  def all_custom_date_contact_fields
    all_contact_fields.select { |cf| cf.field_type == :custom_date }
  end

  def all_custom_filter_fields
    all_contact_fields.select { |cf| FILTER_CUSTOM_FIELDS.include?(cf.field_type) }
  end

  def all_freshid_fields
    all_contact_fields.select { |cf| cf.name.in?(ContactForm::freshid_fields_constant) }
  end

  def all_non_freshid_fields
    all_contact_fields.reject { |cf| cf.name.in?(ContactForm::freshid_fields_constant) }
  end

  def all_default_contact_fields
    all_contact_fields.select { |cf| cf.default_field? }
  end

  def all_custom_contact_fields
    all_contact_fields.select { |cf| cf.custom_field? }
  end

  def all_custom_non_dropdown_fields
    (!Account.current.old_sandbox?) ? all_custom_contact_fields.select { |c| c.field_type != :custom_dropdown } : custom_non_dropdown_fields
  end

  def all_custom_fields_by_type(types = [:custom_text])
    all_contact_fields.select { |cf| types.include?(cf.field_type) }
  end

  private

    def fetch_contact_fields
      fields = contact_fields_from_cache
      filter_fields fields, contact_field_conditions
    end

    def public_contact_fields
      fetch_contact_fields.select { |field| field.user_field_group.all_admins? }
    end

    def self.freshid_fields_constant
      if Account.current.freshid_org_v2_enabled?
        FRESHID_FIELDS
      else
        (ContactForm::FRESHID_FIELDS - %w(time_zone language)).freeze
      end
    end
end
