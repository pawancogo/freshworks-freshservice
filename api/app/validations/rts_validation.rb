# frozen_string_literal: true
class RtsValidation < ApiValidation
  include Itil::ApiRtsConstants

  attr_reader :channel_name, :source

  validates :source, required: true, data_type: { rules: String }
  validates :channel_name, required: true, data_type: { rules: Array }
  validate :validate_source, :validate_channel, if: -> { errors[:source].blank? && errors[:channel_name].blank? }

  def initialize(request_params)
    @source_name = request_params[:source]&.to_sym
    super(request_params)
  end

  private

  def validate_source
    errors.add(:source, 'invalid source') unless CHANNEL_NAMES.key?(@source_name)
  end

  def validate_channel
    # To support RTS creation in new page (ticket, change) for using the same socket after landing in details (ticket, change)
    # To support RTS creation in Solution article new & edit page
    return if (@source_name.in?([TICKET_DETAILS_SOURCE, CHANGE_DETAILS_SOURCE, SOLUTION_ARTICLE_SOURCE, MAINTENANCE_WINDOW_SOURCE, FREDDY_SOURCE, PIR_TEMPLATE_SOURCE, JOURNEY_SOURCE, POST_INCIDENT_REPORT_SOURCE])) && channel_name.length == 1 && channel_name[0] == '*'

    channel_name.each do |d|
      if @source_name.in?([TICKET_DETAILS_SOURCE, SOLUTION_ARTICLE_SOURCE, CHANGE_DETAILS_SOURCE, MAINTENANCE_WINDOW_SOURCE, FREDDY_SOURCE, PIR_TEMPLATE_SOURCE, JOURNEY_SOURCE, POST_INCIDENT_REPORT_SOURCE])
        @error = supported_rts_channels(@source_name, false).include?(d.split(/_\d+/, 2).first.strip) || d.match?(supported_rts_channels(@source_name, true))
      else
        @error = supported_rts_channels(@source_name, false).include?(d.split(/_\d+/, 2).first)
      end
      errors.add(:channel_name, 'invalid channel name') and break unless @error
    end
  end

  def supported_rts_channels(source, pattern = false)
    pattern ? CHANNEL_NAMES[source][:pattern] : CHANNEL_NAMES[source][:list]
  end
end
