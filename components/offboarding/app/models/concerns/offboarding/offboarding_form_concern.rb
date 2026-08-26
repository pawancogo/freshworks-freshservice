# frozen_string_literal: true
module Offboarding
  module OffboardingFormConcern
    extend ActiveSupport::Concern
    include Offboarding::Constants

    def validate_visible_fields(input_fields)
      db_initiator_fields = form_data[:fields].keys.select { |f| f.split('.').first.to_i.eql?(INITIATOR) }.collect { |f| f.split('.').last }
      (input_fields - db_initiator_fields).any?
    end

    def after_commit_callbacks(actor_id = nil)
      sync_to_db(actor_id: actor_id)
      update_columns(form_data: form_data)
      clear_actors_cache
      version_update
    end

    def fetch_fields(actor_id = INITIATOR)
      #fetch_fields will be used in controller alone for new and edit action where its called only using offboarding form.
      fields = actor_form(actor_id).active_fields_with_section
      parse_field_data(fields)
    end

    def fetch_placeholders(actor_id = INITIATOR)
      #We are calling fetch_placeholders using all three forms in ib/itil/place_holders_helper.rb. In case of asset and software form,
      #we need to reject the basic fields and only consider common fields, hence we have this function to two. whereas for new and edit action fetch_fields will be used
      actor_form_fields = actor_form(actor_id).active_fields.select { |fld| !fld.name.eql?(ASSET_SELECT_ACTION_FIELD) && !fld.name.eql?(SOFTWARE_SELECT_ACTION_FIELD) }
      final_fields = actor_form(actor_id).construct_input_fields_with_section(actor_form_fields)
      parse_field_data(final_fields)
    end

    def actor_form(actor_id = INITIATOR) # here only section fields can be queried
      fields.detect { |field| field.name.eql?("actor_#{actor_id.to_i}") }
    end

    def email_template(actor_id)
      account.email_notifications.find_by(notification_type: email_const(actor_id.to_i)) unless actor_id.to_i.eql?(INITIATOR)
    end

    def initiator_email_template
      account.email_notifications.find_by(notification_type: ::Itil::EmailNotificationConstants::OFFBOARDING_MAIL_NOTIFICATION_ACTOR_Y)
    end

    def available_email_const
      # to be overridden
    end

    def version_update
      fields
    end

    def active_users
      (actors = form_data[:actors]) ? actors.select { |actor| actor[:active] == true } : []
    end

    def actor_service(actor_id = INITIATOR)
      @actor_service ||= Offboarding::ServiceObjects::Actor.call(form: self, params: {actor_id: actor_id})
    end

    def actor_info(actor_id = INITIATOR)
      actors_from_cache(!actor_id.eql?(INITIATOR)).find { |actor| actor[:id] == actor_id }
    end

    def actors_from_cache(email_template = false)
      actors = actors_with_reliable_fields
      if email_template
        actors.each do |actor|
          unless actor[:id] == INITIATOR
            email_notification = account.email_notifications.find_by(notification_type: actor[:email_type])
            next if email_notification.blank?
            actor_email_subject, actor_email_template = email_notification.get_requester_template
            actor[:email] = { subject: actor_email_subject, message: actor_email_template, options: email_notification.options }
          end
        end
      end
      actors
    end
    alias_method :actors, :actors_from_cache

    def active_actor_ids
      (actors_hash = form_data[:actors]) ? actors_hash.collect { |actor| actor[:id] if actor[:active] }.compact : ACTORS_BY_KEY.keys
    end

    def section_fields?(has_section_field = false)
      active_actor_ids.each { |actor_id| has_section_field = true and break if actor_form(actor_id)&.fields&.any?(&:has_section?) }
      has_section_field
    end

    def sync_to_db(actor_id: INITIATOR) # this method will delete the actor_fields and update when the form is present
      form_data[:fields].delete_if { |f| f[0].split('.').first.to_i == actor_id }
      assign_dynamic_field_data(form_data[:actors], actor_id)
      form_data_will_change!
     end

    private

    def actors_with_reliable_fields
      visible_fields = form_data[:fields].keys.select { |f| f.split('.').first.to_i.eql?(INITIATOR) }.collect { |f| f.split('.').last }
      actors_array = account.offboarding_actors_from_cache(self)
      actors_array.each do |actor|
        next if actor[:id].eql?(INITIATOR)
        actor[:visible_initiator_fields] = visible_fields & actor[:visible_initiator_fields]
      end
      actors_array
    end

    def parse_field_data(fields)
      af = fields.map(&:as_json)
      cus_fields = []
      af.each do |field|
        if WHITELISTED_PLACEHOLDER_FIELD_TYPES.include?(field['type'])
          tmp_hash = {}
          tmp_hash['field'] = (field['name'] == 'doj') ? 'date_of_joining' : field['name']
          tmp_hash['label'] = field['label']
          tmp_hash['type'] = field['type'] # sending field type to handle placeholders in workflow.
          tmp_hash['date_time_field'] = field['type'] == ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time] && !field.dig('field_options', 'date_only') # sending date_time_field value to handle placeholders in workflow.
          cus_fields << tmp_hash
        end
      end
      cus_fields
    end

    def assign_dynamic_field_data(actor_data, actor_id)
      form = actor_form(actor_id)
      return if form.nil?
      form_data[:fields].merge!(form.active_fields_with_section.each_with_object({}) { |field, h| h["#{actor_id}.#{field.id}"] = field.offboarding_form_meta })
      form_data[:actors] = actor_data
    end

    def clear_actors_cache
      account.clear_offboarding_actors_from_cache(self)
    end

    def email_const(actor_id)
      active_users.find { |actor| actor[:id] == actor_id }.try(:[], :email_type)
    end

    def initiator_fields
      all_fields = account.employee_offboarding_form.form_data[:fields]
      all_fields.keys.select { |f| f.split('.').first.to_i.eql?(INITIATOR) }.collect { |f| f.split('.').last }
    end
  end
end
