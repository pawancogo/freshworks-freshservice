# frozen_string_literal: true
=begin
  This concern is responsible for handling the entity - attachment field - association.
  Example: onboarding data -> [Array<Hash>] Entity field_data containing attachment field - association with itil_attachments.
  @return [void]
=end
module EntityAttachmentHandling
  extend ActiveSupport::Concern
  include Support::OffboardingRequestHelper

  included do
    has_many :field_attachments, class_name: 'Itil::Attachment', as: :attachable, dependent: :destroy
    accepts_nested_attributes_for :field_attachments
  end

=begin
  Associates field_attachments with the entity based on the field data itil_attachments ids.
  The itil_attachments are already saved and need to be updated with the entity attachable id & type,
  handled by nested_attributes update.
  @return [void]
=end
  def associate_attachments(options = {})
    attachment_ids = []
    attachment_ids.concat(collect_attachment_ids(field_data))
    if options[:asset_sw_flag]
      process_2nd_stakeholder_data(asset_data, attachment_ids)
      process_2nd_stakeholder_data(software_data, attachment_ids)
    end
    # rubocop:disable Cop/CopDisableFinder
    # rubocop:disable Style/RedundantSelf
    self.field_attachments << Account.current.itil_attachments.standalone.where(id: attachment_ids)
    # rubocop:enable Style/RedundantSelf
    # rubocop:enable Cop/CopDisableFinder
  end

=begin
  Transforms attachments data based on attachment field value[id] to value[Array<Attachments>] to use in view.
  @param data [Array<Hash>] Entity data containing attachment information.
  @param options [Hash] Transformation options.
  @option options [Boolean] :transform_entity_attachments Flag to indicate whether transformation should be applied.
  @return [Hash] Transformed attachment data.
=end
  def transform_attachments(data, options)
    return unless options[:transform_entity_attachments]

    process_attachment_field(data)
  end

  private

=begin
  Processes attachment fields in the entity field data to replace attachment id with actual json data
  @param data [Array<Hash>] Entity data containing attachment information.
  @param callback [Proc] Callback function to apply to each attachment value.
  @return [void]
=end
  def process_attachment_field(data)
    fetch_field_associated_attachments(data)

    data.each do |field|
      if attachment_field?(field)
        field['value'].map! { |val| @field_associated_attachments[val.to_i] } if field['value'].kind_of?(Array)
      elsif dropdown_field?(field)
        field['options_meta']&.each do |dynamic_field|
          dynamic_field['value'].map! { |val| @field_associated_attachments[val.to_i] } if attachment_field?(dynamic_field)
        end
      end
    end
  end

=begin
  Fetch attachments & set field_associated_attachments map
  attachment_ids: [Array<Integer>] Array of attachment IDs collected from all attachment fields, instead of fetching them using the association. This is because the association won't have data in associated tickets in few cases, as the attachable_id will be different.
  attachments: [Array<Hash>], attachments fetched by attachment_ids
  @param data [Array<Hash>] Entity data containing attachment information.
  @return [void]
=end
  def fetch_field_associated_attachments(data)
    @field_associated_attachments ||= {}
    attachment_ids = collect_attachment_ids(data)
    return if @field_associated_attachments.keys.map(&:to_s).any? { |key| attachment_ids.include?(key) }
    attachments = Account.current.itil_attachments.where(id: attachment_ids)
    rendered_attachments = Helpdesk::AttachmentBlueprint.render_as_json(attachments, view: :private_api).index_by { |obj| obj['id'] }
    @field_associated_attachments.merge!(rendered_attachments)
  end

=begin
  Collects attachment IDs from the entity data.
  @param data [Array<Hash>] Entity data containing attachment information.
  @return [Array<Integer>] Array of attachment IDs.
=end
  def collect_attachment_ids(data)
    data.flat_map do |field|
      if attachment_field?(field)
        field['value']
      elsif dropdown_field?(field)
        field['options_meta']&.flat_map { |dynamic_field| attachment_field?(dynamic_field) ? dynamic_field['value'] : [] }
      else
        []
      end
    end.uniq.compact
  end

=begin
  Checks if a field represents an attachment field.
  @param field [Hash] Entity field.
  @return [Boolean] True if the field represents an attachment field; otherwise, false.
=end
  def attachment_field?(field)
    field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment] && field['value'].present?
  end

=begin
  Checks if a field represents a dropdown field with attachment options.
  @param field [Hash] Entity field.
  @return [Boolean] True if the field represents a dropdown field with attachment options; otherwise, false.
=end
  def dropdown_field?(field)
    field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown] && field['options_meta'].present?
  end
end
