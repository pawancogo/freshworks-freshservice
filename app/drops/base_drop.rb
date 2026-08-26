class BaseDrop < Liquid::Drop
  
  class_attribute :liquid_attributes
  self.liquid_attributes = [:object_id]
  
  attr_reader :source
  delegate :hash, to: :source
  
  def initialize(source)
    @source = source
    @liquid = liquid_attributes.inject({}) do |h, k| 
      h.update k.to_s => @source.send(k) if @source.respond_to?(k)
    end
  end
  
  def context=(current_context)
    #current_context.registers[:controller].send(:cached_references) << @source if @source && current_context.registers[:controller]
    
    # @portal is set for every drop except PortalDrop, or you get into an infinite loop
    @portal = current_context['current_portal'].source.to_liquid if 
      !is_a?(PortalDrop) && @portal.nil? && current_context['current_portal']

    # Pagination variables for when liquid is created with pagination
    @per_page = current_context['per_page'].presence
    @page = current_context['page'].presence

    super
  end

  # itil related method
  def in_user_time_zone(time, format = :short_day_with_time_and_zone)
    return "" unless time
    portal_user_or_account = (portal_user || portal_account)
    time = time.in_time_zone(portal_user_or_account.time_zone) unless portal_user_or_account.blank? || time.is_a?(Date)
    return time.strftime(format) unless format.is_a?(Symbol)
    return time.strftime(portal_account.date_type(format)) if portal_account
    time
  end
  # end of itil related method

  def before_method(method)
    @liquid[method.to_s]
  end

  def eql?(comparison_object)
    self == (comparison_object)
  end
  
  def ==(comparison_object)
    self.source == (comparison_object.is_a?(self.class) ? comparison_object.source : comparison_object)
  end

  # converts an array of records to an array of liquid drops, and assigns the given context to each of them
  def self.liquify(current_context, *records, &block)
    i = -1
    records = 
      records.inject [] do |all, r|
        i+=1
        attrs = (block && block.arity == 1) ? [r] : [r, i]
        all << (block ? block.call(*attrs) : r.to_liquid)
        all.last.context = current_context if all.last.is_a?(Liquid::Drop)
        all
      end
    records.compact!
    records
  end

  def escape_liquid_attribute(value)
    @source.escape_liquid_attributes ? h(value) : value
  end

  def get_portal_host
    ( Portal.current && !Portal.current.main_portal ) ? Portal.current.portal_url : @source.account.host
  end

  def get_portal_protocol
    Portal.current ? Portal.current.url_protocol : @source.url_protocol
  end

  def date_in_iso(field_value)
    if field_value.is_a?(Time)
      portal_user_or_account = (portal_user || portal_account)
      field_value = field_value.in_time_zone(portal_user_or_account.time_zone) if portal_user_or_account.present?
      field_value = field_value.utc unless field_value.utc?
      field_value.iso8601(3)
    elsif field_value.is_a?(Date)
      field_value.iso8601
    else
      field_value
    end
  end

  protected

    # Resolves host and protocol from the Email::PortalResolver when multi-portal
    # ITSM is enabled. Returns fallback values when the feature is off.
    # Checks @context.registers[:resolved_portal] first (set upstream by mailers),
    # then calls Email::PortalResolver.resolve as default.
    def resolved_host_and_protocol(resolution_type: :workspace, workspace: nil, fallback_host: nil, fallback_protocol: nil)
      flag_enabled = Account.current&.multiple_portals_itsm_enabled? || @source&.account&.multiple_portals_itsm_enabled?
      multi_portal = Account.current&.portals&.count.to_i > 1
      return [fallback_host, fallback_protocol] unless flag_enabled && multi_portal

      resolved_portal = @context&.registers&.dig(:resolved_portal)
      unless resolved_portal
        ws = workspace || @source.try(:workspace)
        resolved_portal = Email::PortalResolver.resolve(
          resolution_type: resolution_type,
          workspace: ws
        )
      end

      host = resolved_portal&.host || fallback_host
      protocol = resolved_portal&.url_protocol || fallback_protocol
      [host, protocol]
    end

    # def self.timezone_dates(*attrs)
    #   attrs.each do |attr_name|
    #     module_eval <<-end_eval
    #       def #{attr_name}
    #         class << self; attr_reader :#{attr_name}; end
    #         @#{attr_name} = (@source.#{attr_name} ? @site.timezone.utc_to_local(@source.#{attr_name}) : nil)
    #       end
    #     end_eval
    #   end
    # end
    
    def portal_user
      @portal_user ||= User.current
    end

    def portal_account
      @portal_account ||= Account.current
    end

    def allowed_in_portal? f
      portal_user || portal_account.portal_config?(f)
    end

    def feature? f
      portal_account.features_included? f
    end
    
    def liquify(*records, &block)
      self.class.liquify(@context, *records, &block)
    end

    def namespace
      :support
    end
end
